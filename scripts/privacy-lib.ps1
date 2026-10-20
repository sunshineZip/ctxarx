# privacy-lib.ps1
# Shared by scripts/privacy-check.ps1, scripts/privacy-enrol.ps1 and
# scripts/privacy-check-test.ps1, which dot-source it. Defines variables and
# functions only; running it does nothing.
#
# The hashed term list (.privacy/denylist.csv) works only if enrolment and checking
# turn text into exactly the same strings before hashing, so everything that does
# that lives here, once. Changing any of it changes the hashes: every existing entry
# then silently stops matching and the whole list has to be enrolled again. Treat a
# change to the normalisation or candidate functions as a breaking change, and say
# so in the commit and in projects/system/session-log.md.
#
# ASCII only (Architecture.md section 6, Script portability): non-ASCII letters are
# built from [char] codes.

# --- Term list format. Labels are tracked and printed, so they must be neutral, and
#     are limited to characters that cannot carry much else. ---
$PrivacyDenylistHeader = 'hmac_sha256,label,scope'
$PrivacyLabelPattern = '^[A-Za-z0-9][A-Za-z0-9 _-]{0,39}$'
# Scopes: message (git metadata everywhere), message+files (also file content, where
# a file check runs), template (only in the template repository, where TEMPLATE.md
# exists: for terms such as fork names, which are fine in their own fork's commit
# messages but must never appear in the template).
$PrivacyScopePattern = '^(message|message\+files|template)$'

# --- Danish letters, folded as a second variant: ae, oe, aa. ---
$PrivacyLetterAe = [string][char]0x00E6
$PrivacyLetterOe = [string][char]0x00F8
$PrivacyLetterAa = [string][char]0x00E5

# --- Layer A: shape patterns. Calibrated against a repository's commit history
#     and against invented benign strings.
#     Three kinds of harmless text still match, because they have exactly the shape
#     of the real thing: a 10-digit Unix timestamp whose first four digits form a
#     day and month (CPR), an IP address of two-digit numbers (dotted phone number),
#     and a plain 8-digit number starting 2-9 (phone number). They are reworded,
#     not allowed. ---
$PrivacyEmailPattern = '(?i)(?<![\w.%+-])[a-z0-9._%+-]+@[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,}\b'
$PrivacyEmailAllowPattern = '(?i)(@users\.noreply\.github\.com$|^noreply@github\.com$|@(?:[a-z0-9-]+\.)*example\.(?:com|org|net)$)'

$PrivacyShapes = @(
    [PSCustomObject]@{ Label = 'email address'; Kind = 'email'; Pattern = $PrivacyEmailPattern },
    # Danish CPR number, DDMMYY-NNNN, with or without the dash.
    [PSCustomObject]@{ Label = 'CPR number'; Kind = ''; Pattern = '(?<![\w-])(?:0[1-9]|[12][0-9]|3[01])(?:0[1-9]|1[0-2])[0-9]{2}-?[0-9]{4}(?![\w-])' },
    # Danish phone numbers: +45 or 0045 prefix, then 8 digits in any grouping ...
    [PSCustomObject]@{ Label = 'phone number'; Kind = ''; Pattern = '(?:\+45|(?<![0-9])0045)[ .-]?[0-9]{2}[ .-]?[0-9]{2}[ .-]?[0-9]{2}[ .-]?[0-9]{2}(?![0-9])' },
    # ... or 8 digits without a prefix, first digit 2-9, as 23456789, 23 45 67 89,
    # 2345 6789 or 23-45-67-89. A valid YYYYMMDD date, two years side by side, and a
    # group inside a longer run of numbers are excluded.
    [PSCustomObject]@{ Label = 'phone number'; Kind = 'phone8'; Pattern = '(?<![\w.,:/+-])[2-9][0-9]{7}(?![\w.,:/-])' },
    [PSCustomObject]@{ Label = 'phone number'; Kind = ''; Pattern = '(?<![\w.,:/+-])(?<![0-9][ .-])[2-9][0-9] [0-9]{2} [0-9]{2} [0-9]{2}(?![\w.,:/-])(?![ .-][0-9])' },
    [PSCustomObject]@{ Label = 'phone number'; Kind = ''; Pattern = '(?<![\w.,:/+-])(?<![0-9][ .-])(?!(?:19|20)[0-9]{2} (?:19|20)[0-9]{2})[2-9][0-9]{3} [0-9]{4}(?![\w.,:/-])(?![ .-][0-9])' },
    [PSCustomObject]@{ Label = 'phone number'; Kind = ''; Pattern = '(?<![\w.,:/+-])(?<![0-9][ .-])[2-9][0-9][-.][0-9]{2}[-.][0-9]{2}[-.][0-9]{2}(?![\w.,:/-])(?![ .-][0-9])' },
    # Any other country: + and a country code, then 7 to 13 digits.
    [PSCustomObject]@{ Label = 'phone number'; Kind = ''; Pattern = '(?<![\w+])\+(?!45)[1-9][0-9]{0,2}(?:[ .-]?[0-9]){6,12}(?![0-9])' },
    # IBAN shape, kept only when the mod-97 check digits are valid.
    [PSCustomObject]@{ Label = 'IBAN'; Kind = 'iban'; Pattern = '(?i)\b[a-z]{2}[0-9]{2}(?: ?[a-z0-9]{4}){2,7}(?: ?[a-z0-9]{1,3})?\b' }
)

function Test-PrivacyYmd([string]$Digits) {
    if ($Digits -notmatch '^(19|20)[0-9]{2}(0[1-9]|1[0-2])(0[1-9]|[12][0-9]|3[01])$') { return $false }
    $y = [int]$Digits.Substring(0, 4); $mo = [int]$Digits.Substring(4, 2); $d = [int]$Digits.Substring(6, 2)
    return ($d -le [DateTime]::DaysInMonth($y, $mo))
}

function Test-PrivacyMod97([string]$Iban) {
    if ($Iban.Length -lt 15 -or $Iban.Length -gt 34) { return $false }
    $rotated = $Iban.Substring(4) + $Iban.Substring(0, 4)
    $mod = 0
    foreach ($c in $rotated.ToCharArray()) {
        $code = [int]$c
        if ($code -ge 65 -and $code -le 90) { $mod = ($mod * 100 + ($code - 55)) % 97 }
        elseif ($code -ge 48 -and $code -le 57) { $mod = ($mod * 10 + ($code - 48)) % 97 }
        else { return $false }
    }
    return ($mod -eq 1)
}

# The IBAN pattern can run on into a following 4-letter word, so trailing groups are
# dropped one at a time until the check digits validate or nothing is left.
function Test-PrivacyIbanChecksum([string]$Candidate) {
    $groups = @($Candidate.ToUpperInvariant() -split ' ' | Where-Object { $_ })
    for ($n = $groups.Count; $n -ge 1; $n--) {
        if (Test-PrivacyMod97 ($groups[0..($n - 1)] -join '')) { return $true }
    }
    return $false
}

# Returns the shape labels found in one line, each at most once.
function Get-PrivacyShapeLabels([string]$Line) {
    $labels = New-Object System.Collections.Generic.List[string]
    if (-not $Line) { return ,$labels }
    try { $text = $Line.Normalize([System.Text.NormalizationForm]::FormKC) } catch { $text = $Line }
    foreach ($shape in $PrivacyShapes) {
        if ($labels.Contains($shape.Label)) { continue }
        foreach ($m in [regex]::Matches($text, $shape.Pattern)) {
            if ($shape.Kind -eq 'email' -and $m.Value -match $PrivacyEmailAllowPattern) { continue }
            if ($shape.Kind -eq 'phone8' -and (Test-PrivacyYmd $m.Value)) { continue }
            if ($shape.Kind -eq 'iban' -and -not (Test-PrivacyIbanChecksum $m.Value)) { continue }
            $labels.Add($shape.Label)
            break
        }
    }
    return ,$labels
}

# --- Layer B: normalisation. Identical at enrolment and at check time:
#     Unicode NFKC, lower case, typographic apostrophe made plain, whitespace
#     collapsed. ---
function ConvertTo-PrivacyBase([string]$Text) {
    if (-not $Text) { return '' }
    try { $t = $Text.Normalize([System.Text.NormalizationForm]::FormKC) } catch { $t = $Text }
    $t = $t.ToLowerInvariant().Replace([string][char]0x2019, "'")
    return ($t -replace '\s+', ' ').Trim()
}

function ConvertTo-PrivacyFolded([string]$Text) {
    return $Text.Replace($PrivacyLetterAe, 'ae').Replace($PrivacyLetterOe, 'oe').Replace($PrivacyLetterAa, 'aa')
}

# Words are runs of letters and digits, with an apostrophe allowed inside (o'brien,
# doe's). Everything else separates words -- spaces, punctuation, hyphens,
# underscores, slashes -- so a folder name that contains an enrolled name is caught
# when a message or branch name quotes it.
$PrivacyWordPattern = '[\p{L}\p{N}]+(?:''[\p{L}\p{N}]+)*'

function Get-PrivacyWords([string]$Base) {
    $words = New-Object System.Collections.Generic.List[string]
    foreach ($m in [regex]::Matches($Base, $PrivacyWordPattern)) { $words.Add($m.Value) }
    return ,$words
}

# --- Dates in common formats, converted to ISO YYYY-MM-DD. Two-digit years are left
#     to the digit-run candidates, which is where DDMMYY dates of birth are matched. ---
$PrivacyMonthNumbers = @{
    'jan' = 1; 'januar' = 1; 'january' = 1
    'feb' = 2; 'februar' = 2; 'february' = 2
    'mar' = 3; 'marts' = 3; 'march' = 3
    'apr' = 4; 'april' = 4
    'maj' = 5; 'may' = 5
    'jun' = 6; 'juni' = 6; 'june' = 6
    'jul' = 7; 'juli' = 7; 'july' = 7
    'aug' = 8; 'august' = 8
    'sep' = 9; 'sept' = 9; 'september' = 9
    'okt' = 10; 'oct' = 10; 'oktober' = 10; 'october' = 10
    'nov' = 11; 'november' = 11
    'dec' = 12; 'december' = 12
}
$PrivacyMonthAlternation = (@($PrivacyMonthNumbers.Keys | Sort-Object { $_.Length } -Descending) -join '|')
# Order names are compared with -ceq and kept distinct even ignoring case: plain -eq
# is case-insensitive and would send a month name down the numeric branch.
$PrivacyDatePatterns = @(
    [PSCustomObject]@{ Order = 'year-month-day'; Pattern = '(?<![0-9])([0-9]{4})[-./]([0-9]{1,2})[-./]([0-9]{1,2})(?![0-9])' },
    [PSCustomObject]@{ Order = 'day-month-year'; Pattern = '(?<![0-9])([0-9]{1,2})[-./]([0-9]{1,2})[-./]([0-9]{4})(?![0-9])' },
    [PSCustomObject]@{ Order = 'day-monthname-year'; Pattern = "(?<![0-9])([0-9]{1,2})\.? (?:of )?($PrivacyMonthAlternation)\.?,? ([0-9]{4})(?![0-9])" },
    [PSCustomObject]@{ Order = 'monthname-day-year'; Pattern = "(?<![a-z])($PrivacyMonthAlternation)\.? ([0-9]{1,2})(?:st|nd|rd|th)?,? ([0-9]{4})(?![0-9])" }
)

function Add-PrivacyDates($Set, [string]$Base) {
    foreach ($dp in $PrivacyDatePatterns) {
        foreach ($m in [regex]::Matches($Base, $dp.Pattern)) {
            $g = $m.Groups
            if ($dp.Order -ceq 'year-month-day') { $y = [int]$g[1].Value; $mo = [int]$g[2].Value; $d = [int]$g[3].Value }
            elseif ($dp.Order -ceq 'day-month-year') { $d = [int]$g[1].Value; $mo = [int]$g[2].Value; $y = [int]$g[3].Value }
            elseif ($dp.Order -ceq 'day-monthname-year') { $d = [int]$g[1].Value; $mo = [int]$PrivacyMonthNumbers[$g[2].Value]; $y = [int]$g[3].Value }
            else { $mo = [int]$PrivacyMonthNumbers[$g[1].Value]; $d = [int]$g[2].Value; $y = [int]$g[3].Value }
            if ($y -lt 1 -or $mo -lt 1 -or $mo -gt 12 -or $d -lt 1) { continue }
            if ($d -gt [DateTime]::DaysInMonth($y, $mo)) { continue }
            [void]$Set.Add(('{0:D4}-{1:D2}-{2:D2}' -f $y, $mo, $d))
        }
    }
}

# --- Digit runs: digits joined by single spaces, dots, dashes or slashes, with an
#     optional leading +. Every contiguous stretch of up to eight groups is a
#     candidate with its separators removed, so a number is found inside a longer
#     run; a +45 or 0045 country prefix written without a separator is removed as
#     well. A 10-digit candidate also yields its first six digits, so a CPR number
#     matches an enrolled DDMMYY date of birth. ---
$PrivacyDigitRunPattern = '(?<![0-9])\+?[0-9]+(?:[ .\-/][0-9]+)*'

function Add-PrivacyDigitString($Set, [string]$Digits) {
    if (-not $Digits) { return }
    [void]$Set.Add($Digits)
    if ($Digits.Length -eq 10) { [void]$Set.Add($Digits.Substring(0, 6)) }
}

function Add-PrivacyDigitForms($Set, [string]$Run) {
    $groups = @([regex]::Matches($Run, '[0-9]+') | ForEach-Object { $_.Value })
    for ($i = 0; $i -lt $groups.Count; $i++) {
        $joined = ''
        for ($j = $i; $j -lt [Math]::Min($groups.Count, $i + 8); $j++) {
            $joined += $groups[$j]
            Add-PrivacyDigitString $Set $joined
        }
    }
    $compact = ($groups -join '')
    if ($Run.StartsWith('+45') -and $compact.Length -gt 2) { Add-PrivacyDigitString $Set $compact.Substring(2) }
    if ($compact.StartsWith('0045') -and $compact.Length -gt 4) { Add-PrivacyDigitString $Set $compact.Substring(4) }
}

$PrivacyIbanCore = '[a-z]{2}[0-9]{2}(?: ?[a-z0-9]{4}){2,7}(?: ?[a-z0-9]{1,3})?'

# A word string as written, folded, and with a possessive 's removed.
function Add-PrivacyTextVariants($Set, [string]$Text) {
    [void]$Set.Add($Text)
    [void]$Set.Add((ConvertTo-PrivacyFolded $Text))
    $stripped = $Text -replace "'s\b", ''
    if ($stripped -ne $Text) {
        [void]$Set.Add($stripped)
        [void]$Set.Add((ConvertTo-PrivacyFolded $stripped))
    }
}

# --- Check side: every candidate string in one line of metadata. ---
function Add-PrivacyCandidates($Set, [string]$Text) {
    $base = ConvertTo-PrivacyBase $Text
    if (-not $base) { return }

    # Word n-grams of one to four words, so full names and street addresses match.
    $words = Get-PrivacyWords $base
    for ($i = 0; $i -lt $words.Count; $i++) {
        $gram = $words[$i]
        Add-PrivacyTextVariants $Set $gram
        for ($n = 1; $n -lt 4 -and ($i + $n) -lt $words.Count; $n++) {
            $gram = $gram + ' ' + $words[$i + $n]
            Add-PrivacyTextVariants $Set $gram
        }
    }

    # Email addresses: whole, local part, and domain.
    foreach ($m in [regex]::Matches($base, $PrivacyEmailPattern)) {
        $at = $m.Value.IndexOf('@')
        Add-PrivacyTextVariants $Set $m.Value
        Add-PrivacyTextVariants $Set $m.Value.Substring(0, $at)
        Add-PrivacyTextVariants $Set $m.Value.Substring($at + 1)
    }

    foreach ($m in [regex]::Matches($base, $PrivacyDigitRunPattern)) { Add-PrivacyDigitForms $Set $m.Value }

    foreach ($m in [regex]::Matches($base, ('(?<![a-z0-9])' + $PrivacyIbanCore + '(?![a-z0-9])'))) {
        [void]$Set.Add(($m.Value -replace ' ', ''))
    }

    Add-PrivacyDates $Set $base
}

# --- Enrolment side: the strings to hash for one enrolled value. ---
function Get-PrivacyEnrolForms([string]$Value) {
    $set = New-Object 'System.Collections.Generic.HashSet[string]'
    $base = ConvertTo-PrivacyBase $Value
    if (-not $base) { return ,$set }

    # The value as words, the form the check's n-grams produce.
    $words = Get-PrivacyWords $base
    if ($words.Count -gt 0) {
        $joined = ($words -join ' ')
        [void]$set.Add($joined)
        [void]$set.Add((ConvertTo-PrivacyFolded $joined))
    }
    # A single token as written: an email address, a domain, a username.
    if ($base -notmatch ' ') {
        [void]$set.Add($base)
        [void]$set.Add((ConvertTo-PrivacyFolded $base))
    }
    # A number: separators and a +45 or 0045 prefix removed.
    if ($base -match '^\+?[0-9][0-9 .\-/()]*$') {
        $digits = ($base -replace '[^0-9+]', '')
        if ($digits.StartsWith('+45')) { $digits = $digits.Substring(3) }
        elseif ($digits.StartsWith('0045')) { $digits = $digits.Substring(4) }
        $digits = $digits.TrimStart('+')
        if ($digits) { [void]$set.Add($digits) }
    }
    if ($base -match ('^' + $PrivacyIbanCore + '$')) { [void]$set.Add(($base -replace ' ', '')) }
    # A date: the ISO form the check turns every written date into, plus the forms
    # without separators that the check finds as digit runs, whichever order the
    # value was written in: YYYYMMDD, DDMMYYYY, and DDMMYY with a two-digit year,
    # which is also how a date of birth begins a CPR number.
    $dates = New-Object 'System.Collections.Generic.HashSet[string]'
    Add-PrivacyDates $dates $base
    foreach ($iso in $dates) {
        [void]$set.Add($iso)
        [void]$set.Add($iso.Replace('-', ''))
        [void]$set.Add($iso.Substring(8, 2) + $iso.Substring(5, 2) + $iso.Substring(0, 4))
        [void]$set.Add($iso.Substring(8, 2) + $iso.Substring(5, 2) + $iso.Substring(2, 2))
    }
    return ,$set
}

# --- Key and hashing. The key is 32 random bytes, stored as base64 outside the
#     repo; the bytes used are the decoded value, not the base64 text. ---
function Get-PrivacyKey([string]$GitExe, [string]$RepoRoot) {
    $raw = $env:PRIVACY_HMAC_KEY
    $source = 'environment variable PRIVACY_HMAC_KEY'
    if (-not $raw -and $GitExe) {
        $raw = [string](& $GitExe -C $RepoRoot config --get privacy.hmacKey 2>$null)
        $source = 'git config privacy.hmacKey'
    }
    if (-not $raw -or -not $raw.Trim()) {
        return [PSCustomObject]@{ Bytes = $null; Source = $null; Problem = 'no key found (PRIVACY_HMAC_KEY or git config privacy.hmacKey)' }
    }
    $bytes = $null
    try { $bytes = [Convert]::FromBase64String($raw.Trim()) } catch { $bytes = $null }
    if ($null -eq $bytes -or $bytes.Length -eq 0) {
        return [PSCustomObject]@{ Bytes = $null; Source = $source; Problem = 'the key is not valid base64 (not shown)' }
    }
    return [PSCustomObject]@{ Bytes = $bytes; Source = $source; Problem = $null }
}

function New-PrivacyHmac([byte[]]$KeyBytes) {
    return (New-Object System.Security.Cryptography.HMACSHA256 (, $KeyBytes))
}

function Get-PrivacyHash($Hmac, [string]$Text) {
    $bytes = $Hmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Text))
    return [BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
}

# fingerprint-v1: the first 8 hex characters of HMAC-SHA256(key, "fingerprint-v1").
# Reveals nothing about the key, and lets every place the key lives be compared.
function Get-PrivacyFingerprint([byte[]]$KeyBytes) {
    $hmac = New-PrivacyHmac $KeyBytes
    $bytes = $hmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes('fingerprint-v1'))
    return [BitConverter]::ToString($bytes, 0, 4).Replace('-', '').ToLowerInvariant()
}

# --- The term list. Rows are "hmac_sha256,label,scope". A malformed row is counted,
#     never echoed. ---
function Add-PrivacyDenylistLines($Map, [string[]]$Lines, [bool]$IncludeTemplateScope = $true) {
    $malformed = 0
    foreach ($line in $Lines) {
        $l = ([string]$line).Trim()
        if (-not $l -or $l.StartsWith('#') -or $l -eq $PrivacyDenylistHeader) { continue }
        $f = $l.Split([char[]]@(','), 3)
        if ($f.Count -ne 3 -or $f[0] -cnotmatch '^[0-9a-f]{64}$' -or $f[1] -notmatch $PrivacyLabelPattern -or $f[2] -notmatch $PrivacyScopePattern) {
            $malformed++
            continue
        }
        if ($f[2] -eq 'template' -and -not $IncludeTemplateScope) { continue }
        if (-not $Map.ContainsKey($f[0])) { $Map.Add($f[0], $f[1]) }
    }
    return $malformed
}

# One list file. Returns the hash-to-label map, the malformed-row count, and
# whether the file exists.
function Read-PrivacyDenylist([string]$Path) {
    $map = New-Object 'System.Collections.Generic.Dictionary[string,string]'
    $malformed = 0
    $exists = Test-Path -LiteralPath $Path
    if ($exists) {
        $malformed = Add-PrivacyDenylistLines $map ([System.IO.File]::ReadAllLines($Path, [System.Text.Encoding]::UTF8))
    }
    return [PSCustomObject]@{ Map = $map; Malformed = $malformed; Exists = $exists }
}

# --- Where terms come from. Every source found is combined:
#     1. .privacy/denylist.csv inside the repository: committed with it, so its
#        labels and size are readable by anyone who can read the repository;
#     2. a file outside every repository, named by git config privacy.listPath:
#        the recommended place on a machine, shared by all its repositories;
#     3. the environment variable PRIVACY_TERMS, holding the same rows: a GitHub
#        Actions secret, or a cloud environment's setting. Rows may be separated by
#        newlines or by ';', since a settings field may not take several lines.
#     See Architecture.md section 6. ---
function Get-PrivacyListPath([string]$GitExe, [string]$RepoRoot) {
    if (-not $GitExe) { return $null }
    # Tested before use: when the setting is absent git prints nothing, and Windows
    # PowerShell 5.1 turns that into $null even through a [string] cast.
    $raw = & $GitExe -C $RepoRoot config --type=path --get privacy.listPath 2>$null
    if (-not $raw) { return $null }
    $path = ([string]($raw | Select-Object -First 1)).Trim()
    if (-not $path) { return $null }
    return $path
}

function Read-PrivacyTermSources([string]$GitExe, [string]$RepoRoot) {
    $map = New-Object 'System.Collections.Generic.Dictionary[string,string]'
    $sources = New-Object System.Collections.Generic.List[object]
    # Terms with scope 'template' apply only in the template repository.
    $inTemplate = Test-Path -LiteralPath ([System.IO.Path]::Combine($RepoRoot, 'TEMPLATE.md'))

    $repoFile = [System.IO.Path]::Combine($RepoRoot, '.privacy', 'denylist.csv')
    if (Test-Path -LiteralPath $repoFile) {
        $before = $map.Count
        $bad = Add-PrivacyDenylistLines $map ([System.IO.File]::ReadAllLines($repoFile, [System.Text.Encoding]::UTF8)) $inTemplate
        $sources.Add([PSCustomObject]@{ Name = '.privacy/denylist.csv'; Added = $map.Count - $before; Malformed = $bad; Missing = $false })
    }

    $external = Get-PrivacyListPath $GitExe $RepoRoot
    if ($external) {
        if (Test-Path -LiteralPath $external) {
            $before = $map.Count
            $bad = Add-PrivacyDenylistLines $map ([System.IO.File]::ReadAllLines($external, [System.Text.Encoding]::UTF8)) $inTemplate
            $sources.Add([PSCustomObject]@{ Name = "privacy.listPath ($external)"; Added = $map.Count - $before; Malformed = $bad; Missing = $false })
        } else {
            $sources.Add([PSCustomObject]@{ Name = "privacy.listPath ($external)"; Added = 0; Malformed = 0; Missing = $true })
        }
    }

    if ($env:PRIVACY_TERMS) {
        $before = $map.Count
        $bad = Add-PrivacyDenylistLines $map ($env:PRIVACY_TERMS -split "\r?\n|;") $inTemplate
        $sources.Add([PSCustomObject]@{ Name = 'PRIVACY_TERMS'; Added = $map.Count - $before; Malformed = $bad; Missing = $false })
    }

    return [PSCustomObject]@{ Map = $map; Sources = $sources }
}

# The labels of every enrolled term found in one line of metadata, each once.
function Get-PrivacyTermLabels($Hmac, $Map, [string]$Line) {
    $labels = New-Object System.Collections.Generic.List[string]
    $candidates = New-Object 'System.Collections.Generic.HashSet[string]'
    Add-PrivacyCandidates $candidates $Line
    foreach ($c in $candidates) {
        $h = Get-PrivacyHash $Hmac $c
        if ($Map.ContainsKey($h) -and -not $labels.Contains($Map[$h])) { $labels.Add($Map[$h]) }
    }
    return ,$labels
}

# --- Enrolment helpers, used by scripts/privacy-enrol.ps1 and tested by
#     scripts/privacy-check-test.ps1. None of them writes or returns plain text. ---

# Returns $null for a usable label, or the reason it is not. A label is tracked and
# printed, so besides the character rule it may not contain any word of three or
# more characters from the value it labels.
function Test-PrivacyLabel([string]$Label, [string]$Value) {
    if ($Label -notmatch $PrivacyLabelPattern) {
        return 'use 1-40 characters: letters, digits, spaces, hyphens, underscores; start with a letter or digit'
    }
    $labelBase = ConvertTo-PrivacyFolded (ConvertTo-PrivacyBase $Label)
    foreach ($w in (Get-PrivacyWords (ConvertTo-PrivacyBase $Value))) {
        if ($w.Length -ge 3 -and $labelBase.Contains((ConvertTo-PrivacyFolded $w))) {
            return 'the label contains part of the value; use a neutral label such as person-1'
        }
    }
    return $null
}

# The list rows for one value, skipping hashes already in $KnownHashes (which it
# updates). Returns the rows and how many forms were already on the list.
function Get-PrivacyNewRows($Hmac, [string]$Value, [string]$Label, [string]$Scope, $KnownHashes) {
    $rows = New-Object System.Collections.Generic.List[string]
    $present = 0
    foreach ($form in (Get-PrivacyEnrolForms $Value)) {
        $h = Get-PrivacyHash $Hmac $form
        if ($KnownHashes.Add($h)) { $rows.Add("$h,$Label,$Scope") } else { $present++ }
    }
    return [PSCustomObject]@{ Rows = $rows; AlreadyPresent = $present }
}

# Appends rows, creating the file with its header if needed and keeping the line
# endings it already uses.
function Add-PrivacyDenylistRows([string]$Path, [string[]]$Rows) {
    if (-not $Rows -or $Rows.Count -eq 0) { return }
    $dir = Split-Path $Path -Parent
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $existing = ''
    if (Test-Path -LiteralPath $Path) { $existing = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8) }
    $nl = "`n"
    if ($existing.Contains("`r`n")) { $nl = "`r`n" }
    if (-not $existing.Trim()) { $existing = $PrivacyDenylistHeader + $nl }
    elseif (-not $existing.EndsWith("`n")) { $existing += $nl }
    [System.IO.File]::WriteAllText($Path, $existing + ($Rows -join $nl) + $nl, (New-Object System.Text.UTF8Encoding($false)))
}

# --- Bulk import, for scripts/privacy-enrol.ps1 -FromClipboard. One entry per line,
#     "value - label - scope", separated by an em dash, an en dash or "--" with
#     spaces around it; anything else is skipped and reported by line number only.
#     The labels in such a list are descriptions written for a person, so each is
#     made short and neutral: bracketed and parenthesised notes are dropped, so is
#     any word that occurs in the entry's own value, and the rest becomes lower-case
#     ASCII words joined by hyphens, at most 40 characters. A line whose value
#     starts with [ADD] is a placeholder; a label containing [VERIFY] is reported. ---
$PrivacyImportSeparator = '\s+(?:' + [string][char]0x2014 + '|' + [string][char]0x2013 + '|--)\s+'

function ConvertTo-PrivacyImportLabel([string]$RawLabel, [string]$Value) {
    $t = ($RawLabel -replace '\[[^\]]*\]', ' ') -replace '\([^)]*\)', ' '
    $t = ConvertTo-PrivacyFolded (ConvertTo-PrivacyBase $t)
    try { $t = $t.Normalize([System.Text.NormalizationForm]::FormD) } catch { }
    $t = ($t -replace '\p{Mn}', '') -replace "'", ''
    # foreach, not a pipeline: Get-PrivacyWords returns its list as one object, which
    # a pipeline would pass on whole, as a single string.
    $valueWords = New-Object System.Collections.Generic.List[string]
    foreach ($vw in (Get-PrivacyWords (ConvertTo-PrivacyBase $Value))) {
        $folded = ConvertTo-PrivacyFolded $vw
        if ($folded.Length -ge 3) { $valueWords.Add($folded) }
    }
    $label = ''
    foreach ($w in ($t -split '[^a-z0-9]+')) {
        if (-not $w) { continue }
        $fromValue = $false
        foreach ($v in $valueWords) { if ($w.Contains($v)) { $fromValue = $true; break } }
        if ($fromValue) { continue }
        if ($label) { $next = "$label-$w" } else { $next = $w }
        if ($next.Length -gt 40) { break }
        $label = $next
    }
    if (-not $label -or $null -ne (Test-PrivacyLabel $label $Value)) { return 'term' }
    return $label
}

# Parses the import text. Returns the entries (each with its line number, value,
# neutral label, scope and warnings) and the line numbers of placeholders and of
# skipped lines. The values stay in memory only; nothing here prints or writes.
function ConvertFrom-PrivacyImportText([string]$Text) {
    $entries = New-Object System.Collections.Generic.List[object]
    $placeholders = New-Object System.Collections.Generic.List[int]
    $ignored = New-Object System.Collections.Generic.List[int]
    $lines = ([string]$Text) -split "`r?`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i].Trim()
        if (-not $line) { continue }
        $parts = [regex]::Split($line, $PrivacyImportSeparator)
        if ($parts.Count -ne 3) { $ignored.Add($i + 1); continue }
        $value = $parts[0].Trim()
        $rawLabel = $parts[1].Trim()
        $scope = $parts[2].Trim().ToLowerInvariant()
        if ($value -match '^\[ADD\]') { $placeholders.Add($i + 1); continue }
        if (-not $value -or $scope -notmatch $PrivacyScopePattern) { $ignored.Add($i + 1); continue }
        $base = ConvertTo-PrivacyBase $value
        $dates = New-Object 'System.Collections.Generic.HashSet[string]'
        Add-PrivacyDates $dates $base
        $entries.Add([PSCustomObject]@{
            Line     = $i + 1
            Value    = $value
            Label    = (ConvertTo-PrivacyImportLabel $rawLabel $value)
            Scope    = $scope
            Verify   = ($rawLabel -match '(?i)\[verify')
            TooShort = (($base -replace '[^\p{L}\p{N}]', '').Length -lt 3)
            # A single token (an email address, a domain) is also enrolled whole, so
            # only a value with spaces can be too long to match.
            Long     = ($base -match ' ' -and (Get-PrivacyWords $base).Count -gt 4 -and $base -notmatch '^\+?[0-9][0-9 .\-/()]*$' -and $dates.Count -eq 0)
        })
    }
    return [PSCustomObject]@{ Entries = $entries; Placeholders = $placeholders; Ignored = $ignored }
}

# The import's summary, built before anything is written: the entries that will be
# enrolled, and the lines to show the owner -- labels with counts, and the line
# numbers of everything flagged or skipped. Never a value. Lives here rather than in
# privacy-enrol.ps1 so the self-test covers it; only the clipboard and the prompt
# stay untested there.
function Get-PrivacyImportPlan($Parsed) {
    # ToArray(), not @(): Windows PowerShell 5.1 throws "Argument types do not
    # match" on @() around a List[object].
    $all = $Parsed.Entries.ToArray()
    $usable = @($all | Where-Object { -not $_.TooShort })
    $lines = New-Object System.Collections.Generic.List[object]
    $lines.Add([PSCustomObject]@{ Text = "$($usable.Count) entries under these labels (count):"; Warn = $false })
    foreach ($group in ($usable | Group-Object -Property Label)) {
        $lines.Add([PSCustomObject]@{ Text = ('  ' + $group.Name.PadRight(42) + $group.Count); Warn = $false })
    }
    $verify = @($all | Where-Object { $_.Verify } | ForEach-Object { $_.Line })
    if ($verify.Count -gt 0) {
        $lines.Add([PSCustomObject]@{ Text = "Still marked [VERIFY] in the note, included unless you stop now: lines $(Format-PrivacyLineRanges $verify)"; Warn = $true })
    }
    $long = @($usable | Where-Object { $_.Long } | ForEach-Object { $_.Line })
    if ($long.Count -gt 0) {
        $lines.Add([PSCustomObject]@{ Text = "More than four words, so caught only in part: lines $(Format-PrivacyLineRanges $long)"; Warn = $true })
    }
    $short = @($all | Where-Object { $_.TooShort } | ForEach-Object { $_.Line })
    if ($short.Count -gt 0) {
        $lines.Add([PSCustomObject]@{ Text = "Too short to enrol, skipped: lines $(Format-PrivacyLineRanges $short)"; Warn = $true })
    }
    if ($Parsed.Placeholders.Count -gt 0) {
        $lines.Add([PSCustomObject]@{ Text = "[ADD] placeholders, skipped: lines $(Format-PrivacyLineRanges $Parsed.Placeholders)"; Warn = $false })
    }
    if ($Parsed.Ignored.Count -gt 0) {
        $lines.Add([PSCustomObject]@{ Text = "Not an entry (headings, notes, anything else), skipped: lines $(Format-PrivacyLineRanges $Parsed.Ignored)"; Warn = $false })
    }
    return [PSCustomObject]@{ Usable = $usable; Lines = $lines.ToArray(); EntryCount = $all.Count }
}

# "3, 5-9, 12" from a list of line numbers.
function Format-PrivacyLineRanges($Numbers) {
    $n = @($Numbers | Sort-Object -Unique)
    if ($n.Count -eq 0) { return '' }
    $out = New-Object System.Collections.Generic.List[string]
    $start = $n[0]; $prev = $n[0]
    for ($k = 1; $k -le $n.Count; $k++) {
        if ($k -lt $n.Count -and $n[$k] -eq $prev + 1) { $prev = $n[$k]; continue }
        if ($start -eq $prev) { $out.Add("$start") } else { $out.Add("$start-$prev") }
        if ($k -lt $n.Count) { $start = $n[$k]; $prev = $n[$k] }
    }
    return ($out -join ', ')
}

# Removes every row with this exact label. Returns how many were removed.
function Remove-PrivacyDenylistLabel([string]$Path, [string]$Label) {
    if (-not (Test-Path -LiteralPath $Path)) { return 0 }
    $existing = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    $nl = "`n"
    if ($existing.Contains("`r`n")) { $nl = "`r`n" }
    $kept = New-Object System.Collections.Generic.List[string]
    $removed = 0
    foreach ($line in ($existing -split "`r?`n")) {
        $f = $line.Trim().Split([char[]]@(','), 3)
        if ($f.Count -eq 3 -and $f[0] -cmatch '^[0-9a-f]{64}$' -and $f[1] -ceq $Label) { $removed++; continue }
        $kept.Add($line)
    }
    if ($removed -gt 0) {
        $text = ($kept -join $nl).TrimEnd("`r", "`n") + $nl
        [System.IO.File]::WriteAllText($Path, $text, (New-Object System.Text.UTF8Encoding($false)))
    }
    return $removed
}
