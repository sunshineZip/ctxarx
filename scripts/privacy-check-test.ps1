# privacy-check-test.ps1
# Self-test for scripts/privacy-check.ps1 and scripts/privacy-lib.ps1, and for the
# scripts built on them (privacy-enrol.ps1, template-content-check.ps1,
# privacy-repo-setup.ps1). Run it after any change to one of them, under each
# PowerShell the scripts must support:
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/privacy-check-test.ps1
#   pwsh -NoProfile -File scripts/privacy-check-test.ps1
# Every check runs in a child process of the PowerShell running this file.
#
# Invented values and a made-up key only, in a disposable repository under the
# system temp folder, deleted afterwards. The real key is never read: each child
# gets the test key or none, and git's global and system config are switched off
# for the whole run, so a key in git config is not picked up either. Every blocked
# run is also checked for leaks: none of the invented values, and not the key, may
# appear in the output.
#
# Exit 0 = all passed. Exit 1 = at least one failure, printed with the output.

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'privacy-lib.ps1')

$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $gitExe) {
    $gitExe = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -ExpandProperty FullName -First 1
}
if (-not $gitExe -and (Test-Path "C:\Program Files\Git\cmd\git.exe")) {
    $gitExe = "C:\Program Files\Git\cmd\git.exe"
}
if (-not $gitExe) {
    Write-Host "privacy-check-test: no git executable found -- the self-test did NOT run." -ForegroundColor Yellow
    exit 1
}

$psExe = (Get-Process -Id $PID).Path
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# --- Made-up key: the bytes 0 to 31. ---
$testKey = 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8='
$keyBytes = [Convert]::FromBase64String($testKey)

# --- Invented terms. The Danish letters are built from codes (ASCII-only rule). ---
$oeLow = [string][char]0x00F8; $oeUp = [string][char]0x00D8; $aaLow = [string][char]0x00E5; $aaUp = [string][char]0x00C5
$danishName = "S${oeLow}ren ${oeUp}sterg${aaLow}rd"
$terms = @(
    @('Jane Doe', 'person-a'),
    @($danishName, 'person-b'),
    @('private-domain.test', 'domain-a'),
    @('+45 23 45 67 89', 'phone-a'),
    @('1990-01-31', 'dob-a'),
    @('12 Example Street', 'address-a'),
    @('jane.marie.doe@private-mail.test', 'email-a')
)

# Text that must never appear in any output.
$forbidden = @(
    '(?i)\bjane\b', '(?i)\bdoe\b', "(?i)s${oeLow}ren", '(?i)soeren', "(?i)${oeLow}sterg", '(?i)oestergaard',
    '(?i)private-domain', '(?i)private-mail', '23456789', '23 45 67 89', '(?i)example street',
    '310190', '1990', [regex]::Escape($testKey), '(?i)gb82', '34567890', 'not-base64',
    '(?i)testa', '(?i)eksempelsen', '(?i)sample.fork'
)

# --- Disposable repository with copies of the scripts under test. ---
$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('privacy-check-test-' + [guid]::NewGuid().ToString('N'))
$savedEnv = @{}
foreach ($name in @('PRIVACY_HMAC_KEY', 'PRIVACY_TERMS', 'GITHUB_ACTIONS', 'GIT_CONFIG_GLOBAL', 'GIT_CONFIG_NOSYSTEM', 'FAKE_GH_DIR', 'FAKE_GH_FAIL')) {
    $savedEnv[$name] = [Environment]::GetEnvironmentVariable($name)
}

$passes = 0
$failures = 0

function Write-Utf8([string]$Path, [string]$Text) {
    [System.IO.File]::WriteAllText($Path, $Text, $utf8NoBom)
}

function Set-TestEnv([string]$Name, [string]$Value) {
    [Environment]::SetEnvironmentVariable($Name, $Value)
}

# Runs the check in a child process. -Arguments go through -File; -Command is used
# instead when an argument is a list, which -File cannot pass.
function Invoke-Check([string[]]$Arguments = @(), [string]$Command, [string]$Key, [switch]$Actions, [string]$GitConfig, [string]$Terms, [string]$Script) {
    Set-TestEnv 'PRIVACY_HMAC_KEY' $Key
    Set-TestEnv 'PRIVACY_TERMS' $Terms
    if ($Actions) { Set-TestEnv 'GITHUB_ACTIONS' 'true' } else { Set-TestEnv 'GITHUB_ACTIONS' $null }
    if ($GitConfig) { Set-TestEnv 'GIT_CONFIG_GLOBAL' $GitConfig } else { Set-TestEnv 'GIT_CONFIG_GLOBAL' $emptyConfig }
    $target = $checkPath
    if ($Script) { $target = $Script }
    if ($Command) {
        $out = & $psExe -NoProfile -ExecutionPolicy Bypass -Command ("& '$target' $Command; exit `$LASTEXITCODE") | Out-String
    } else {
        $out = & $psExe -NoProfile -ExecutionPolicy Bypass -File $target @Arguments | Out-String
    }
    return [PSCustomObject]@{ Code = $LASTEXITCODE; Out = $out }
}

function Invoke-MessageCheck([string]$Text, [string]$Key = $testKey, [string[]]$Extra = @(), [switch]$Actions, [string]$GitConfig, [string]$Terms) {
    Write-Utf8 $msgFile $Text
    return (Invoke-Check -Arguments (@('-MessageFile', $msgFile) + $Extra) -Key $Key -Actions:$Actions -GitConfig $GitConfig -Terms $Terms)
}

function Assert-Result([string]$Name, $Result, [int]$ExpectCode, [string[]]$MustMatch = @(), [string[]]$MustNotMatch = @()) {
    $problems = New-Object System.Collections.Generic.List[string]
    if ($Result.Code -ne $ExpectCode) { $problems.Add("exit code $($Result.Code), expected $ExpectCode") }
    foreach ($p in $MustMatch) { if ($Result.Out -notmatch $p) { $problems.Add("expected in output: $p") } }
    foreach ($p in $MustNotMatch) { if ($Result.Out -match $p) { $problems.Add("unexpected in output: $p") } }
    foreach ($p in $forbidden) { if ($Result.Out -match $p) { $problems.Add("LEAK -- output contains: $p") } }
    if ($Result.Out -match 'FullyQualifiedErrorId|CategoryInfo') { $problems.Add('a PowerShell error was printed') }
    if ($problems.Count -eq 0) {
        $script:passes++
        Write-Host "PASS  $Name" -ForegroundColor Green
    } else {
        $script:failures++
        Write-Host "FAIL  $Name" -ForegroundColor Red
        foreach ($p in $problems) { Write-Host "      $p" -ForegroundColor Red }
        foreach ($l in ($Result.Out -split "`r?`n")) { if ($l.Trim()) { Write-Host "      | $l" } }
    }
}

function Assert-True([string]$Name, [bool]$Condition, [string]$Detail) {
    if ($Condition) { $script:passes++; Write-Host "PASS  $Name" -ForegroundColor Green }
    else { $script:failures++; Write-Host "FAIL  $Name -- $Detail" -ForegroundColor Red }
}

# Expected output line for a finding: "<where> line <n> -- <label>".
function Get-LinePattern([string]$Where, [int]$Line, [string]$Label) {
    return ([regex]::Escape("$Where line $Line -- $Label"))
}

try {
    New-Item -ItemType Directory -Path (Join-Path $tmpRoot 'scripts') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $tmpRoot '.privacy') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'privacy-check.ps1') -Destination (Join-Path $tmpRoot 'scripts')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'privacy-lib.ps1') -Destination (Join-Path $tmpRoot 'scripts')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'privacy-enrol.ps1') -Destination (Join-Path $tmpRoot 'scripts')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'template-content-check.ps1') -Destination (Join-Path $tmpRoot 'scripts')
    $contentPath = [System.IO.Path]::Combine($tmpRoot, 'scripts', 'template-content-check.ps1')
    $checkPath = [System.IO.Path]::Combine($tmpRoot, 'scripts', 'privacy-check.ps1')
    $listPath = [System.IO.Path]::Combine($tmpRoot, '.privacy', 'denylist.csv')
    $msgFile = Join-Path $tmpRoot 'message.txt'
    $emptyConfig = Join-Path $tmpRoot 'empty.gitconfig'
    $keyConfig = Join-Path $tmpRoot 'key.gitconfig'
    Write-Utf8 $emptyConfig ''
    Write-Utf8 $keyConfig ("[privacy]`n`thmacKey = $testKey`n")

    # Switch off the real global and system git config for this whole run.
    Set-TestEnv 'GIT_CONFIG_GLOBAL' $emptyConfig
    Set-TestEnv 'GIT_CONFIG_NOSYSTEM' '1'
    & $gitExe -C $tmpRoot init -q 2>$null

    # Enrol the invented terms with the test key, the way privacy-enrol.ps1 will.
    $hmac = New-PrivacyHmac $keyBytes
    $rows = New-Object System.Collections.Generic.List[string]
    $rows.Add($PrivacyDenylistHeader)
    $hashes = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($t in $terms) {
        foreach ($form in (Get-PrivacyEnrolForms $t[0])) {
            $h = Get-PrivacyHash $hmac $form
            if ($hashes.Add($h)) { $rows.Add("$h,$($t[1]),message") }
        }
    }
    $fullList = ($rows -join "`n") + "`n"
    Write-Utf8 $listPath $fullList

    Write-Host ""
    Write-Host "privacy-check self-test -- $($PSVersionTable.PSEdition) $($PSVersionTable.PSVersion)"
    Write-Host ""

    # --- This repository's own list, if it has one, is readable. A repository that
    #     has enrolled nothing may have no list at all. ---
    $ownList = [System.IO.Path]::Combine((Split-Path $PSScriptRoot -Parent), '.privacy', 'denylist.csv')
    $ownRead = Read-PrivacyDenylist $ownList
    $firstLine = $PrivacyDenylistHeader
    if ($ownRead.Exists) { $firstLine = ([System.IO.File]::ReadAllLines($ownList) + @(''))[0] }
    Assert-True "this repository's term list, if any, has the header and no malformed rows" `
        ($firstLine -eq $PrivacyDenylistHeader -and $ownRead.Malformed -eq 0) `
        'expected .privacy/denylist.csv to start with the header line, with every row well-formed'

    # --- Layer A: harmless text passes. ---
    $benign = @(
        'Release 2026-10-13', 'Meeting on 13-10-2026', 'Dated 13.10.2026', 'Dated 13/10/2026', 'Build 20261013',
        'Set at 2026-10-13T10:23:35Z', 'Took 00:12:34', 'ROUTING.md 1.41 -> 1.42', 'Upgrade to v2.45.1',
        'Tested under PowerShell 5.1 and 7.4.6', 'Version 1.2.3.4', 'Revert 4f2a9c1', 'Land 0b7e3d5..9c4a1f8',
        'Short hash 1234567', 'Abbrev hash 12345678', 'Full sha 4f2a9c1e8b7d6a5f40312e9d8c7b6a5f4e3d2c1b',
        'Timestamp 1760351015', 'Serve on 192.168.1.10', 'Route 10.20.30.40',
        'Session 1b4e28ba-2fa1-41d2-883f-0016d3cca427', 'See lines L42-L51', 'Fixes #1234', 'PR 45 and issue 678',
        '64 commits, 12 trailers, 5 refs', '1,234,567 rows', 'Size 12345678 bytes', 'Size 23,456,789 bytes',
        'Port 8080 to 8443', 'Turn 58 to Turn 59', 'Queue items C-01 to C-09 and F-01 to F-12',
        'review-2026-01-09.md', 'Range 2024 2025 2026 2027', 'Years 2025 2026', 'Sections 10 11 12 13',
        'Scores 12 34 56 78 90', 'Scores 23 34 56 78 90', 'Codes 1234 5678 and more', 'ISO 8601 and RFC 2606',
        'UTF-8 and CP1252', 'Fingerprint 0a1b2c3d', 'Matrix 3x4 4x2', 'Phase 3a of 3c', 'Base64 key length 44',
        'Python 3.12.7', 'node@20.11.1', 'react@18.3.1', 'Copy 2 of 12 files', 'Width 1024 768',
        'GB82 is a prefix', 'DK50 alone', 'Table 2026 10 13 99', 'Jane reviewed the report; Doe was not involved'
    )
    Assert-Result 'harmless text passes' (Invoke-MessageCheck ($benign -join "`n")) 0 @() @('BLOCKED')

    # --- Layer A: allowlisted addresses pass; the AI tool's address is not allowlisted. ---
    $allowed = @('Mail noreply@github.com', 'Author 1234567+example-user@users.noreply.github.com',
        'Use someone@example.com in docs', 'Or x@sub.example.org and y@example.net')
    Assert-Result 'allowlisted addresses pass' (Invoke-MessageCheck ($allowed -join "`n")) 0 @() @('BLOCKED')
    Assert-Result 'the AI tool noreply address is not allowlisted' `
        (Invoke-MessageCheck 'Co-authored-by: Tool <noreply@anthropic.com>') 1 @((Get-LinePattern 'message' 1 'email address'))

    # --- Layer A: every invented shape is caught, on the right line. ---
    $shapes = @(
        @('Mail jane.doe@mail.test', 'email address'),
        @('Contact a.b+c@sub.domain.dk', 'email address'),
        @('Number +45 23 45 67 89', 'phone number'),
        @('Number 0045 23456789', 'phone number'),
        @('Number +4523456789', 'phone number'),
        @('Call 23 45 67 89', 'phone number'),
        @('Call 23456789', 'phone number'),
        @('Call 2345 6789', 'phone number'),
        @('Call 23-45-67-89', 'phone number'),
        @('Call 23.45.67.89', 'phone number'),
        @('US +1 555 0100', 'phone number'),
        @('UK +44 20 7946 0000', 'phone number'),
        @('ID 310290-1234', 'CPR number'),
        @('ID 3102901234', 'CPR number'),
        @('IBAN GB82 WEST 1234 5698 7654 32', 'IBAN'),
        @('IBAN GB82WEST12345698765432', 'IBAN'),
        @('IBAN BE68 5390 0754 7034 rent', 'IBAN')
    )
    $r = Invoke-MessageCheck (($shapes | ForEach-Object { $_[0] }) -join "`n")
    $expected = @(); for ($i = 0; $i -lt $shapes.Count; $i++) { $expected += (Get-LinePattern 'message' ($i + 1) $shapes[$i][1]) }
    Assert-Result 'every invented shape is caught' $r 1 $expected

    # --- Layer A: the known harmless matches still fire, by design. If one stops
    #     firing, the patterns changed: update the documentation in privacy-lib.ps1. ---
    $residual = @(
        @('Timestamp 1310261234', 'CPR number'),
        @('Timestamp 1810000000', 'CPR number'),
        @('Route 20.30.40.50', 'phone number'),
        @('Size 34567890 bytes', 'phone number')
    )
    $r = Invoke-MessageCheck (($residual | ForEach-Object { $_[0] }) -join "`n")
    $expected = @(); for ($i = 0; $i -lt $residual.Count; $i++) { $expected += (Get-LinePattern 'message' ($i + 1) $residual[$i][1]) }
    Assert-Result 'documented harmless matches still fire' $r 1 $expected

    # --- Layer B: enrolled terms, in the forms the normalisation promises to catch. ---
    $upperDanish = "S${oeUp}REN ${oeUp}STERG${aaUp}RD"
    $termLines = @(
        @('Update notes for Jane Doe', 'person-a'),
        @('Move jane_doe-estate files', 'person-a'),
        @('JANE     DOE', 'person-a'),
        @("Jane Doe's lease", 'person-a'),
        @("Jane Doe$([char]0x2019)s lease", 'person-a'),
        @("Notes on $danishName", 'person-b'),
        @('Notes on Soeren Oestergaard', 'person-b'),
        @("Notes on $upperDanish", 'person-b'),
        @('Mirror private-domain.test docs', 'domain-a'),
        @('Born 31. januar 1990', 'dob-a'),
        @('Born January 31, 1990', 'dob-a'),
        @('Born 31/01/1990', 'dob-a'),
        @('Ref 31011990', 'dob-a'),
        @('Scan 19900131', 'dob-a'),
        @('Ref 310190', 'dob-a'),
        @('House at 12 Example Street', 'address-a'),
        @('Call +45 23 45 67 89', 'phone-a'),
        @('Call 23-45-67-89 or later', 'phone-a'),
        @('ID 310190-1234', 'dob-a'),
        @('Mail jane.marie.doe@private-mail.test', 'email-a')
    )
    $r = Invoke-MessageCheck (($termLines | ForEach-Object { $_[0] }) -join "`n")
    $expected = @(); for ($i = 0; $i -lt $termLines.Count; $i++) { $expected += (Get-LinePattern 'message' ($i + 1) $termLines[$i][1]) }
    Assert-Result 'enrolled terms are caught in every promised form' $r 1 $expected

    # --- Comment lines and the scissors section are not part of the message. ---
    $commented = "Add a lease to the housing domain`n# Jane Doe`n# ------------------------ >8 ------------------------`nJane Doe in the diff`n"
    Assert-Result 'comment lines and scissors section are ignored' (Invoke-MessageCheck $commented) 0 @() @('BLOCKED')

    # --- A message passed directly, as commit-push.ps1 does. ---
    Assert-Result '-Message is checked' (Invoke-Check -Arguments @('-Message', 'Fix Jane Doe notes') -Key $testKey) 1 `
        @([regex]::Escape('message line 1 -- person-a'))

    # --- Branch and tag names: the name is never printed. ---
    Assert-Result 'branch names are checked' (Invoke-Check -Command "-RefNames 'main','notes/jane-doe'" -Key $testKey) 1 `
        @([regex]::Escape('branch or tag name -- person-a'))
    Assert-Result 'a clean branch name passes' (Invoke-Check -Arguments @('-RefNames', 'main') -Key $testKey) 0 @() @('BLOCKED')

    # --- Commits about to be pushed: only the bad one is reported. ---
    $ident = @('-c', 'user.name=example-user', '-c', 'user.email=1234567+example-user@users.noreply.github.com', '-c', 'commit.gpgsign=false')
    Write-Utf8 $msgFile "Add the lease for Jane Doe`n`nThe property is 12 Example Street.`n"
    & $gitExe -C $tmpRoot @ident commit -q --allow-empty -F $msgFile 2>$null
    $badSha = (& $gitExe -C $tmpRoot rev-parse HEAD)
    Write-Utf8 $msgFile "Add a lease to the housing domain`n"
    & $gitExe -C $tmpRoot @ident commit -q --allow-empty -F $msgFile 2>$null
    $cleanSha = (& $gitExe -C $tmpRoot rev-parse HEAD)
    $badShort = (& $gitExe -C $tmpRoot rev-parse --short $badSha)
    $cleanShort = (& $gitExe -C $tmpRoot rev-parse --short $cleanSha)
    Assert-Result 'outgoing commits are checked, and only the bad one reported' `
        (Invoke-Check -Command "-Commits '$badSha','$cleanSha'" -Key $testKey) 1 `
        @((Get-LinePattern "commit $badShort" 1 'person-a'), (Get-LinePattern "commit $badShort" 3 'address-a')) `
        @([regex]::Escape("commit $cleanShort"))

    # --- The key: found in git config when the environment has none. ---
    Assert-Result 'the key is read from git config privacy.hmacKey' `
        (Invoke-Check -Arguments @('-Message', 'Fix Jane Doe notes') -GitConfig $keyConfig) 1 `
        @([regex]::Escape('message line 1 -- person-a'))

    # --- Missing or unusable key: warn locally, fail where a key is required. ---
    Assert-Result 'missing key, local: warns, still passes clean text' `
        (Invoke-MessageCheck 'Add a lease to the housing domain' -Key '') 0 @('NOT checked') @('BLOCKED')
    Assert-Result 'missing key, local: shapes are still checked' `
        (Invoke-MessageCheck 'Mail someone@mail.test' -Key '') 1 @('NOT checked', (Get-LinePattern 'message' 1 'email address'))
    Assert-Result 'missing key with -RequireKey: fails' `
        (Invoke-MessageCheck 'Add a lease to the housing domain' -Key '' -Extra @('-RequireKey')) 1 @('cannot be checked')
    Assert-Result 'missing key under GitHub Actions: fails' `
        (Invoke-MessageCheck 'Add a lease to the housing domain' -Key '' -Actions) 1 @('cannot be checked')
    Assert-Result 'invalid key: warns without showing it' `
        (Invoke-MessageCheck 'Add a lease to the housing domain' -Key 'not-base64!!') 0 @('not valid base64', 'NOT checked')

    # --- An empty list needs no key locally; a malformed row is skipped, not shown. ---
    Write-Utf8 $listPath ($PrivacyDenylistHeader + "`n")
    Assert-Result 'empty list, no key: passes without a warning' `
        (Invoke-MessageCheck 'Add a lease to the housing domain' -Key '') 0 @() @('NOT checked', 'BLOCKED')
    Assert-Result 'empty list, no key, under GitHub Actions: passes, since there is nothing to check' `
        (Invoke-MessageCheck 'Add a lease to the housing domain' -Key '' -Actions) 0 @() @('BLOCKED')
    Remove-Item -LiteralPath $listPath
    Assert-Result 'no list at all, no key, under GitHub Actions: passes' `
        (Invoke-MessageCheck 'Add a lease to the housing domain' -Key '' -Actions) 0 @() @('BLOCKED')
    Write-Utf8 $listPath ($fullList + "nothex,label,message`n")
    Assert-Result 'malformed row: counted, skipped, the rest still works' `
        (Invoke-MessageCheck 'Fix Jane Doe notes') 1 @('1 malformed row', (Get-LinePattern 'message' 1 'person-a')) @('nothex')

    # --- Terms kept outside the repository: a file named by git config
    #     privacy.listPath, and the environment variable PRIVACY_TERMS. The
    #     repository's own list is empty for these. ---
    Write-Utf8 $listPath ($PrivacyDenylistHeader + "`n")
    $externalDir = [System.IO.Path]::Combine($tmpRoot, 'outside')
    New-Item -ItemType Directory -Path $externalDir -Force | Out-Null
    $externalFile = [System.IO.Path]::Combine($externalDir, 'terms.csv')
    Write-Utf8 $externalFile $fullList
    $listConfig = [System.IO.Path]::Combine($tmpRoot, 'list.gitconfig')
    Write-Utf8 $listConfig ("[privacy]`n`tlistPath = " + $externalFile.Replace('\', '/') + "`n")
    Assert-Result 'terms in a file named by git config privacy.listPath are checked' `
        (Invoke-MessageCheck 'Fix Jane Doe notes' -GitConfig $listConfig) 1 @((Get-LinePattern 'message' 1 'person-a'))
    $missingConfig = [System.IO.Path]::Combine($tmpRoot, 'missing.gitconfig')
    Write-Utf8 $missingConfig ("[privacy]`n`tlistPath = " + ($externalDir.Replace('\', '/') + '/no-such-file.csv') + "`n")
    Assert-Result 'a privacy.listPath that names no file is reported, and shapes are still checked' `
        (Invoke-MessageCheck 'Mail someone@mail.test' -GitConfig $missingConfig) 1 @('does not exist', (Get-LinePattern 'message' 1 'email address'))
    Assert-Result 'terms in PRIVACY_TERMS are checked' `
        (Invoke-MessageCheck 'Fix Jane Doe notes' -Terms $fullList) 1 @((Get-LinePattern 'message' 1 'person-a'))
    $oneLine = (($fullList -split "`n") | Where-Object { $_ }) -join ';'
    Assert-Result "PRIVACY_TERMS on one line, rows separated by ';', works too" `
        (Invoke-MessageCheck 'Fix Jane Doe notes' -Terms $oneLine) 1 @((Get-LinePattern 'message' 1 'person-a'))
    $otherRows = (Get-PrivacyNewRows $hmac 'Testa Eksempelsen' 'person-c' 'message' (New-Object 'System.Collections.Generic.HashSet[string]')).Rows
    Write-Utf8 $listPath ($PrivacyDenylistHeader + "`n" + ($otherRows -join "`n") + "`n")
    Assert-Result 'all sources are combined' `
        (Invoke-MessageCheck "Fix Jane Doe notes`nNotes for Testa Eksempelsen" -Terms $fullList) 1 `
        @((Get-LinePattern 'message' 1 'person-a'), (Get-LinePattern 'message' 2 'person-c'))
    Write-Utf8 $listPath ($PrivacyDenylistHeader + "`n")
    Assert-Result '-HideLabels reports a listed term without its label' `
        (Invoke-MessageCheck 'Fix Jane Doe notes' -Terms $fullList -Extra @('-HideLabels')) 1 `
        @((Get-LinePattern 'message' 1 'a listed term')) @('person-a')
    Assert-Result 'terms only in PRIVACY_TERMS, no key, under GitHub Actions: fails' `
        (Invoke-MessageCheck 'Add a lease to the housing domain' -Key '' -Terms $fullList -Actions) 1 @('cannot be checked')
    Assert-Result 'a malformed row in PRIVACY_TERMS is counted by source, not shown' `
        (Invoke-MessageCheck 'Fix Jane Doe notes' -Terms ($fullList + "nothex,label,message`n")) 1 `
        @('1 malformed row\(s\) in PRIVACY_TERMS', (Get-LinePattern 'message' 1 'person-a')) @('nothex')
    Write-Utf8 $listPath $fullList

    # --- Enrolment helpers (scripts/privacy-enrol.ps1 is a thin interactive layer
    #     over these). ---
    Assert-True 'a neutral label is accepted' ($null -eq (Test-PrivacyLabel 'person-1' 'Jane Doe')) 'person-1 was refused'
    Assert-True 'a label holding part of the value is refused' ($null -ne (Test-PrivacyLabel 'jane-1' 'Jane Doe')) 'jane-1 was accepted'
    Assert-True 'a label holding part of the value is refused, Danish letters folded' `
        ($null -ne (Test-PrivacyLabel 'soeren-1' $danishName)) 'soeren-1 was accepted'
    Assert-True 'a label holding a number from the value is refused' ($null -ne (Test-PrivacyLabel 'dob-1990' '1990-01-31')) 'dob-1990 was accepted'
    Assert-True 'a phone label is accepted' ($null -eq (Test-PrivacyLabel 'phone-1' '+45 23 45 67 89')) 'phone-1 was refused'
    $isoForms = Get-PrivacyEnrolForms '1990-01-31'
    $dayFirstForms = Get-PrivacyEnrolForms '31.01.1990'
    Assert-True 'a date yields its digit forms, whichever order it is written in' `
        ($isoForms.Contains('19900131') -and $isoForms.Contains('31011990') -and $isoForms.Contains('310190') -and $isoForms.Contains('1990-01-31') -and
         $dayFirstForms.Contains('19900131') -and $dayFirstForms.Contains('31011990') -and $dayFirstForms.Contains('310190') -and $dayFirstForms.Contains('1990-01-31')) `
        'a date form is missing'
    Assert-True 'a label with a comma or nothing in it is refused' `
        (($null -ne (Test-PrivacyLabel 'a,b' 'x y z')) -and ($null -ne (Test-PrivacyLabel '' 'x y z'))) 'a bad label was accepted'

    $scratchList = [System.IO.Path]::Combine($tmpRoot, 'scratch', 'list.csv')
    $known = New-Object 'System.Collections.Generic.HashSet[string]'
    $first = Get-PrivacyNewRows $hmac $danishName 'person-1' 'message' $known
    Add-PrivacyDenylistRows $scratchList $first.Rows
    $scratchText = [System.IO.File]::ReadAllText($scratchList)
    $scratchRead = Read-PrivacyDenylist $scratchList
    $leaked = @($forbidden | Where-Object { $scratchText -match $_ })
    Assert-True 'enrolment creates the list with its header, hashes and labels only' `
        ($scratchText.StartsWith($PrivacyDenylistHeader) -and $first.Rows.Count -eq 2 -and $scratchRead.Map.Count -eq 2 -and $scratchRead.Malformed -eq 0 -and $leaked.Count -eq 0) `
        "rows=$($first.Rows.Count) read=$($scratchRead.Map.Count) malformed=$($scratchRead.Malformed) leaks=$($leaked.Count)"

    $knownAgain = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($h in $scratchRead.Map.Keys) { [void]$knownAgain.Add($h) }
    $again = Get-PrivacyNewRows $hmac $danishName 'person-1' 'message' $knownAgain
    Assert-True 'enrolling the same value again adds nothing' ($again.Rows.Count -eq 0 -and $again.AlreadyPresent -eq 2) `
        "rows=$($again.Rows.Count) present=$($again.AlreadyPresent)"

    Write-Utf8 $scratchList ($PrivacyDenylistHeader + "`r`n")
    Add-PrivacyDenylistRows $scratchList $first.Rows
    $other = Get-PrivacyNewRows $hmac 'Testa Eksempelsen' 'person-2' 'message' (New-Object 'System.Collections.Generic.HashSet[string]')
    Add-PrivacyDenylistRows $scratchList $other.Rows
    $crlfText = [System.IO.File]::ReadAllText($scratchList)
    Assert-True 'appending keeps the line endings the list already uses' `
        (($crlfText -split "`r`n").Count -eq 5 -and ($crlfText -replace "`r`n", '') -notmatch "`n") 'a lone LF or a missing row'

    $removedCount = Remove-PrivacyDenylistLabel $scratchList 'person-1'
    $afterRemove = Read-PrivacyDenylist $scratchList
    Assert-True 'removing a label removes exactly its rows' `
        ($removedCount -eq 2 -and $afterRemove.Map.Count -eq 1 -and @($afterRemove.Map.Values)[0] -ceq 'person-2' -and
         ([System.IO.File]::ReadAllLines($scratchList))[0] -eq $PrivacyDenylistHeader) "removed=$removedCount left=$($afterRemove.Map.Count)"

    $e2e = Get-PrivacyNewRows $hmac 'Testa Eksempelsen' 'person-c' 'message' (New-Object 'System.Collections.Generic.HashSet[string]')
    Add-PrivacyDenylistRows $listPath $e2e.Rows
    Assert-Result 'a value enrolled with the helpers is caught by the check' `
        (Invoke-MessageCheck 'Notes for Testa Eksempelsen') 1 @((Get-LinePattern 'message' 1 'person-c'))
    Write-Utf8 $listPath $fullList

    # --- Bulk import (privacy-enrol.ps1 -FromClipboard): the parser, on an invented
    #     note laid out like a real one. Line numbers below are this text's. ---
    $em = [string][char]0x2014; $en = [string][char]0x2013
    $note = @(
        "TEST TERMS $em invented for the self-test",                                        # 1  ignored: two parts
        "Format:  value $em label $em scope",                                               # 2  ignored: bad scope
        '',                                                                                 # 3
        '== PEOPLE ==',                                                                     # 4  ignored
        "Testa Eksempelsen $em person name $em message",                                    # 5
        "testa.private@private-domain.test $em person email alias, private $em message",    # 6  'private' is in the value
        "$danishName $em friend name [VERIFY: spelling] $em message",                       # 7  verify
        "+45 23 45 67 89 $em person phone (mobile) $em message+files",                      # 8
        "1990-01-31 $em person date of birth (DDMMYY below) $em message",                   # 9
        "310190 $en person date of birth $en message",                                      # 10 en dash
        '12 Example Street -- previous home address -- message',                            # 11 double hyphen
        "John Roe $em relative 1 name (person's father) $em message",                       # 12
        "Maplewood Test $em children's former daycare $em message",                         # 13
        "[ADD] another alias $em person email alias $em message",                           # 14 placeholder
        "Al $em too short $em message",                                                     # 15 too short
        "Main Street 1 Apartment 2 Left $em long address $em message",                      # 16 long
        'NOTES',                                                                            # 17 ignored
        'A. A note that names Testa and the friend, with no separators.'                    # 18 ignored
    ) -join "`r`n"
    $parsedNote = ConvertFrom-PrivacyImportText $note
    $labelsByLine = @{}
    foreach ($e in $parsedNote.Entries) { $labelsByLine[$e.Line] = $e.Label }
    $expectedLabels = @{ 5 = 'person-name'; 6 = 'person-email-alias'; 7 = 'friend-name'; 8 = 'person-phone'; 9 = 'person-date-of-birth'
        10 = 'person-date-of-birth'; 11 = 'previous-home-address'; 12 = 'relative-1-name'; 13 = 'childrens-former-daycare'; 15 = 'too-short'; 16 = 'long-address' }
    $wrong = @($expectedLabels.Keys | Where-Object { $labelsByLine[$_] -cne $expectedLabels[$_] } | Sort-Object)
    Assert-True 'import: every entry is found, with a short neutral label' `
        ($parsedNote.Entries.Count -eq 11 -and $wrong.Count -eq 0) "entries=$($parsedNote.Entries.Count); wrong label on lines: $($wrong -join ', ')"
    $flags = @($parsedNote.Entries | Where-Object { $_.Verify } | ForEach-Object { $_.Line })
    $short = @($parsedNote.Entries | Where-Object { $_.TooShort } | ForEach-Object { $_.Line })
    $longOnes = @($parsedNote.Entries | Where-Object { $_.Long } | ForEach-Object { $_.Line })
    Assert-True 'import: [VERIFY], too-short and long entries are flagged' `
        (($flags -join ',') -eq '7' -and ($short -join ',') -eq '15' -and ($longOnes -join ',') -eq '16') "verify=$($flags -join ',') short=$($short -join ',') long=$($longOnes -join ',')"
    Assert-True 'import: placeholders and non-entries are skipped, by line number' `
        ((Format-PrivacyLineRanges $parsedNote.Placeholders) -eq '14' -and (Format-PrivacyLineRanges $parsedNote.Ignored) -eq '1-2, 4, 17-18') `
        "placeholders=$(Format-PrivacyLineRanges $parsedNote.Placeholders) ignored=$(Format-PrivacyLineRanges $parsedNote.Ignored)"
    Assert-True 'import: scope is kept per entry' `
        ((@($parsedNote.Entries | Where-Object { $_.Line -eq 8 })[0].Scope -eq 'message+files') -and (@($parsedNote.Entries | Where-Object { $_.Line -eq 5 })[0].Scope -eq 'message')) 'scope lost'
    Assert-True 'import: no label contains anything from its value' `
        (@($parsedNote.Entries | Where-Object { $null -ne (Test-PrivacyLabel $_.Label $_.Value) }).Count -eq 0) 'a label failed Test-PrivacyLabel'

    # The summary privacy-enrol.ps1 -FromClipboard shows before writing. Built in the
    # library so it is tested here; the script's own clipboard code is not.
    $plan = Get-PrivacyImportPlan $parsedNote
    $planText = (($plan.Lines | ForEach-Object { $_.Text }) -join "`n")
    $planLeaks = @($forbidden | Where-Object { $planText -match $_ })
    Assert-True 'import summary: labels with counts, flagged and skipped lines by number, never a value' `
        ($plan.EntryCount -eq 11 -and $plan.Usable.Count -eq 10 -and $planText -match 'person-date-of-birth\s+2' -and
         $planText -match 'VERIFY.*lines 7' -and $planText -match 'caught only in part: lines 16' -and $planText -match 'Too short.*lines 15' -and
         $planText -match 'placeholders, skipped: lines 14' -and $planText -match 'skipped: lines 1-2, 4, 17-18' -and $planLeaks.Count -eq 0) `
        "summary was: $planText | leaks: $($planLeaks -join ', ')"
    $emptyPlan = Get-PrivacyImportPlan (ConvertFrom-PrivacyImportText '')
    Assert-True 'import summary: an empty clipboard gives no entries and no error' `
        ($emptyPlan.EntryCount -eq 0 -and $emptyPlan.Usable.Count -eq 0) "entries=$($emptyPlan.EntryCount)"

    $importRows = New-Object System.Collections.Generic.List[string]
    $importKnown = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($e in @($parsedNote.Entries | Where-Object { -not $_.TooShort })) {
        foreach ($row in (Get-PrivacyNewRows $hmac $e.Value $e.Label $e.Scope $importKnown).Rows) { $importRows.Add($row) }
    }
    Write-Utf8 $listPath ($PrivacyDenylistHeader + "`n")
    Add-PrivacyDenylistRows $listPath $importRows.ToArray()
    Assert-Result 'import: imported entries are caught by the check, by their new labels' `
        (Invoke-MessageCheck "Notes for Testa Eksempelsen`nMail testa.private@private-domain.test`nThe old place at 12 Example Street") 1 `
        @((Get-LinePattern 'message' 1 'person-name'), (Get-LinePattern 'message' 2 'person-email-alias'), (Get-LinePattern 'message' 3 'previous-home-address'))
    Write-Utf8 $listPath $fullList

    $enrolPath = [System.IO.Path]::Combine($tmpRoot, 'scripts', 'privacy-enrol.ps1')
    Set-TestEnv 'PRIVACY_HMAC_KEY' $testKey
    $enrolOut = ('Jane Doe' | & $psExe -NoProfile -ExecutionPolicy Bypass -File $enrolPath | Out-String)
    Assert-Result 'the enrolment script refuses piped input' ([PSCustomObject]@{ Code = $LASTEXITCODE; Out = $enrolOut }) 1 `
        @('input is redirected')
    Set-TestEnv 'PRIVACY_HMAC_KEY' $null

    # --- Fail closed: an internal error blocks its line without showing the error
    #     text, and later lines are still checked. The fault is injected by
    #     redefining a function at the end of the copied library. ---
    $libCopy = [System.IO.Path]::Combine($tmpRoot, 'scripts', 'privacy-lib.ps1')
    $libOriginal = [System.IO.File]::ReadAllText($libCopy)
    Write-Utf8 $libCopy ($libOriginal + "`nfunction Add-PrivacyCandidates(`$Set, [string]`$Text) { if (`$Text -match 'fault') { throw 'injected-secret-text' } }`n")
    Assert-Result 'an internal error blocks its line, hides the error text, and checking continues' `
        (Invoke-MessageCheck "A clean line`nA fault here`nMail someone@mail.test") 1 `
        @((Get-LinePattern 'message' 2 'the check failed here'), (Get-LinePattern 'message' 3 'email address')) `
        @('injected-secret-text', 'message line 1')
    Write-Utf8 $libCopy $libOriginal

    # --- Template content check (template-content-check.ps1): the lines a commit
    #     adds to files, and only while TEMPLATE.md exists. ---
    $templateMarker = [System.IO.Path]::Combine($tmpRoot, 'TEMPLATE.md')
    Write-Utf8 ([System.IO.Path]::Combine($tmpRoot, 'notes.md')) "First line`nNotes about Jane Doe`n"
    & $gitExe -C $tmpRoot add notes.md 2>$null
    Assert-Result 'content: in a fork (no TEMPLATE.md), nothing is checked' `
        (Invoke-Check -Arguments @('-Staged') -Key $testKey -Script $contentPath) 0 @() @('BLOCKED')
    Write-Utf8 $templateMarker "# Template`n"
    Assert-Result 'content: in the template, a listed term in a staged file is refused by file and line' `
        (Invoke-Check -Arguments @('-Staged') -Key $testKey -Script $contentPath) 1 @([regex]::Escape('notes.md:2 -- person-a'))
    Write-Utf8 ([System.IO.Path]::Combine($tmpRoot, 'danish.md')) "One`nTwo`nVisited $danishName`n"
    [System.IO.File]::WriteAllBytes([System.IO.Path]::Combine($tmpRoot, 'blob.bin'), [byte[]](@(0, 1, 2) + [System.Text.Encoding]::ASCII.GetBytes('Jane Doe')))
    & $gitExe -C $tmpRoot add danish.md blob.bin 2>$null
    Assert-Result 'content: Danish letters are read as UTF-8, and a binary file is skipped' `
        (Invoke-Check -Arguments @('-Staged') -Key $testKey -Script $contentPath) 1 `
        @([regex]::Escape('notes.md:2 -- person-a'), [regex]::Escape('danish.md:3 -- person-b')) @('blob\.bin')
    Assert-Result 'content: -HideLabels reports a listed term without its label' `
        (Invoke-Check -Arguments @('-Staged', '-HideLabels') -Key $testKey -Script $contentPath) 1 `
        @([regex]::Escape('notes.md:2 -- a listed term')) @('person-a')
    Assert-Result 'content: no key, local: warns that file content was not checked' `
        (Invoke-Check -Arguments @('-Staged') -Key '' -Script $contentPath) 0 @('NOT checked') @('BLOCKED')
    Assert-Result 'content: no key, under GitHub Actions: fails' `
        (Invoke-Check -Arguments @('-Staged') -Key '' -Actions -Script $contentPath) 1 @('file content cannot be')
    Write-Utf8 $listPath ($PrivacyDenylistHeader + "`n")
    Assert-Result 'content: no terms anywhere: nothing to check, no key needed' `
        (Invoke-Check -Arguments @('-Staged') -Key '' -Actions -Script $contentPath) 0 @() @('BLOCKED', 'NOT checked')
    Write-Utf8 $listPath $fullList
    & $gitExe -C $tmpRoot @ident commit -q --no-verify -m 'Add notes' 2>$null
    $contentShort = (& $gitExe -C $tmpRoot rev-parse --short HEAD)
    $contentSha = (& $gitExe -C $tmpRoot rev-parse HEAD)
    Assert-Result 'content: the lines a commit adds are checked (pre-push, Action)' `
        (Invoke-Check -Arguments @('-Commits', $contentSha) -Key $testKey -Script $contentPath) 1 `
        @([regex]::Escape("commit $contentShort notes.md:2 -- person-a"), [regex]::Escape("commit $contentShort danish.md:3 -- person-b"))
    Assert-Result 'content: -All scans every tracked file' `
        (Invoke-Check -Arguments @('-All') -Key $testKey -Script $contentPath) 1 `
        @([regex]::Escape('notes.md:2 -- person-a'), [regex]::Escape('danish.md:3 -- person-b')) @('blob\.bin')
    # A name starting with a dot is a hidden file on Linux and macOS, which Get-Item
    # returns only with -Force; without it, -All printed an error for every such file.
    # The error goes to the error stream, so this run captures that stream as well.
    Write-Utf8 ([System.IO.Path]::Combine($tmpRoot, '.hidden-notes.md')) "Hidden note on Jane Doe`n"
    & $gitExe -C $tmpRoot add .hidden-notes.md 2>$null
    Set-TestEnv 'PRIVACY_HMAC_KEY' $testKey
    Set-TestEnv 'PRIVACY_TERMS' $null
    Set-TestEnv 'GITHUB_ACTIONS' $null
    Set-TestEnv 'GIT_CONFIG_GLOBAL' $emptyConfig
    $hiddenOut = (& $psExe -NoProfile -ExecutionPolicy Bypass -File $contentPath -All 2>&1 | Out-String)
    Assert-Result 'content: -All scans a hidden file without an error' ([PSCustomObject]@{ Code = $LASTEXITCODE; Out = $hiddenOut }) 1 `
        @([regex]::Escape('.hidden-notes.md:1 -- person-a')) @('Get-Item', 'Could not find')
    & $gitExe -C $tmpRoot rm -q -f .hidden-notes.md 2>$null

    # --- The owner's credit lines: a listed name is allowed only on a line starting
    #     "Copyright (c) " in LICENSE, or "Copyright (c) " or "ctxarx by " in README.md. ---
    Write-Utf8 ([System.IO.Path]::Combine($tmpRoot, 'LICENSE')) "Copyright (c) 2026 Jane Doe`n`nLicensed by Jane Doe`nctxarx by Jane Doe`n"
    Write-Utf8 ([System.IO.Path]::Combine($tmpRoot, 'README.md')) "Copyright (c) 2026 Jane Doe`nctxarx by Jane Doe, licensed as stated`nWritten by Jane Doe`n"
    Write-Utf8 ([System.IO.Path]::Combine($tmpRoot, 'other.md')) "Copyright (c) 2026 Jane Doe`n"
    & $gitExe -C $tmpRoot add LICENSE README.md other.md 2>$null
    Assert-Result 'content: the owner''s credit lines are exempt, in those two files only' `
        (Invoke-Check -Arguments @('-Staged') -Key $testKey -Script $contentPath) 1 `
        @([regex]::Escape('LICENSE:3 -- person-a'), [regex]::Escape('LICENSE:4 -- person-a'),
          [regex]::Escape('README.md:3 -- person-a'), [regex]::Escape('other.md:1 -- person-a')) `
        @([regex]::Escape('LICENSE:1 --'), [regex]::Escape('README.md:1 --'), [regex]::Escape('README.md:2 --'))
    & $gitExe -C $tmpRoot rm -q -f LICENSE README.md other.md 2>$null

    # --- Scope 'template': a term such as a fork's name, fine in that fork but never
    #     in the template. ---
    $forkRows = (Get-PrivacyNewRows $hmac 'sample-fork' 'fork-1' 'template' (New-Object 'System.Collections.Generic.HashSet[string]')).Rows
    Write-Utf8 $listPath ($fullList + ($forkRows -join "`n") + "`n")
    Assert-Result "scope 'template', in the template: refused in a commit message" `
        (Invoke-MessageCheck 'Sync the sample-fork notes') 1 @((Get-LinePattern 'message' 1 'fork-1'))
    Write-Utf8 ([System.IO.Path]::Combine($tmpRoot, 'fork.md')) "Copied from sample-fork`n"
    & $gitExe -C $tmpRoot add fork.md 2>$null
    Assert-Result "scope 'template', in the template: refused in file content" `
        (Invoke-Check -Arguments @('-Staged') -Key $testKey -Script $contentPath) 1 @([regex]::Escape('fork.md:1 -- fork-1'))
    Remove-Item -LiteralPath $templateMarker
    Assert-Result "scope 'template', in a fork: ignored" `
        (Invoke-MessageCheck 'Sync the sample-fork notes') 0 @() @('BLOCKED')
    Write-Utf8 $listPath $fullList

    # --- privacy-repo-setup.ps1, run against a stand-in for the GitHub CLI that
    #     records each call's arguments and keeps what arrives on standard input,
    #     so the test can show the key and the list travel only there. ---
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'privacy-repo-setup.ps1') -Destination (Join-Path $tmpRoot 'scripts')
    $setupPath = [System.IO.Path]::Combine($tmpRoot, 'scripts', 'privacy-repo-setup.ps1')
    $ghDir = Join-Path $tmpRoot 'fake-gh'
    New-Item -ItemType Directory -Path $ghDir -Force | Out-Null
    $fakeGh = Join-Path $ghDir 'gh.ps1'
    Write-Utf8 $fakeGh (@(
        '$dir = $env:FAKE_GH_DIR',
        '$stdin = @($input) -join "`n"',
        '$call = ($args -join '' '')',
        'Add-Content -LiteralPath (Join-Path $dir ''calls.log'') -Value $call',
        'if ($args.Count -ge 5 -and $args[0] -eq ''secret'' -and $args[1] -eq ''set'') {',
        '    [System.IO.File]::WriteAllText((Join-Path $dir ($args[2] + ''.'' + ($args[4] -replace ''/'', ''_'') + ''.stdin'')), $stdin)',
        '}',
        'if ($env:FAKE_GH_FAIL -and $call.Contains($env:FAKE_GH_FAIL)) { Write-Output ''HTTP 403: Resource not accessible''; exit 1 }',
        'if ($args[0] -eq ''repo'' -and $args[1] -eq ''list'') { Write-Output ''test-owner/repo-one''; Write-Output ''test-owner/repo-two'' }',
        'exit 0'
    ) -join "`n")
    $setupConfig = Join-Path $tmpRoot 'setup.gitconfig'
    Write-Utf8 $setupConfig ("[privacy]`n`thmacKey = $testKey`n`tlistPath = " + $listPath.Replace('\', '/') + "`n")
    Set-TestEnv 'FAKE_GH_DIR' $ghDir
    $callsLog = Join-Path $ghDir 'calls.log'
    function Reset-FakeGh {
        Get-ChildItem -LiteralPath $ghDir -Filter '*.stdin' | Remove-Item
        Remove-Item -LiteralPath $callsLog -ErrorAction SilentlyContinue
        Set-TestEnv 'FAKE_GH_FAIL' $null
    }
    function Get-FakeGhCalls {
        if (Test-Path -LiteralPath $callsLog) { return @(Get-Content -LiteralPath $callsLog) }
        return @()
    }

    Reset-FakeGh
    Assert-Result 'repo setup: -All sets both secrets and auto-delete in every repository' `
        (Invoke-Check -Arguments @('-All', '-GhExe', $fakeGh) -Key '' -GitConfig $setupConfig -Script $setupPath) 0 `
        @([regex]::Escape('test-owner/repo-one -- key, term list, auto-delete'), [regex]::Escape('test-owner/repo-two -- key, term list, auto-delete'))
    $calls = Get-FakeGhCalls
    $expected = @(
        'repo list --limit 1000 --no-archived --json nameWithOwner --jq .[].nameWithOwner',
        'secret set PRIVACY_HMAC_KEY --repo test-owner/repo-one',
        'secret set PRIVACY_TERMS --repo test-owner/repo-one',
        'api -X PATCH repos/test-owner/repo-one -F delete_branch_on_merge=true --silent',
        'secret set PRIVACY_HMAC_KEY --repo test-owner/repo-two',
        'secret set PRIVACY_TERMS --repo test-owner/repo-two',
        'api -X PATCH repos/test-owner/repo-two -F delete_branch_on_merge=true --silent'
    )
    Assert-True 'repo setup: the GitHub CLI gets exactly the expected calls' `
        (($calls -join '|') -eq ($expected -join '|')) ("calls were: " + ($calls -join ' / '))
    $sentKey = [System.IO.File]::ReadAllText((Join-Path $ghDir 'PRIVACY_HMAC_KEY.test-owner_repo-one.stdin')).Trim()
    $sentList = [System.IO.File]::ReadAllText((Join-Path $ghDir 'PRIVACY_TERMS.test-owner_repo-one.stdin')).Trim()
    $firstHash = $rows[1].Split(',')[0]
    Assert-True 'repo setup: the key and the list travel only on standard input' `
        ($sentKey -eq $testKey -and $sentList -eq $fullList.Trim() -and -not (($calls -join "`n").Contains($testKey)) -and -not (($calls -join "`n").Contains($firstHash))) `
        'expected the key and the list on standard input, and neither in any call''s arguments'

    # --- The same through a native program, as the real GitHub CLI is. A script
    #     stand-in receives piped text as objects and cannot show the bytes; a native
    #     one can. The child's console input encoding is set to UTF-8 with a
    #     byte-order mark where the platform allows it, since that is where Windows
    #     PowerShell 5.1 puts the mark in front of text piped to a program, and the
    #     mark then becomes part of the secret. ---
    if ($env:OS -eq 'Windows_NT') {
        $nativeGh = Join-Path $ghDir 'gh-native.cmd'
        Write-Utf8 $nativeGh ((@(
            '@echo off',
            ('"' + $psExe + '" -NoProfile -NonInteractive -Command "$i = [Console]::OpenStandardInput(); $o = [IO.File]::Create((Join-Path $env:FAKE_GH_DIR (''%3'' + ''.native.stdin''))); $i.CopyTo($o); $o.Close()"'),
            'exit /b 0'
        ) -join "`r`n") + "`r`n")
    } else {
        $nativeGh = Join-Path $ghDir 'gh-native'
        Write-Utf8 $nativeGh "#!/bin/sh`ncat > `"`$FAKE_GH_DIR/`$3.native.stdin`"`nexit 0`n"
        & chmod +x $nativeGh
    }
    Get-ChildItem -LiteralPath $ghDir -Filter '*.native.stdin' | Remove-Item
    Set-TestEnv 'PRIVACY_HMAC_KEY' $null
    Set-TestEnv 'PRIVACY_TERMS' $null
    Set-TestEnv 'GITHUB_ACTIONS' $null
    Set-TestEnv 'GIT_CONFIG_GLOBAL' $setupConfig
    $nativeCommand = "`$saved = `$null; try { `$saved = [Console]::InputEncoding; [Console]::InputEncoding = New-Object System.Text.UTF8Encoding(`$true) } catch { }; " +
        "try { & '$setupPath' -Repo test-owner/repo-one -NoAutoDelete -GhExe '$nativeGh'; `$code = `$LASTEXITCODE } " +
        "finally { if (`$saved) { try { [Console]::InputEncoding = `$saved } catch { } } }; exit `$code"
    $nativeOut = & $psExe -NoProfile -ExecutionPolicy Bypass -Command $nativeCommand | Out-String
    Assert-Result 'repo setup: a native GitHub CLI is called the same way' ([PSCustomObject]@{ Code = $LASTEXITCODE; Out = $nativeOut }) 0 `
        @([regex]::Escape('test-owner/repo-one -- key, term list'))
    $nativeProblems = @()
    foreach ($sent in @(@('PRIVACY_HMAC_KEY', $testKey), @('PRIVACY_TERMS', $fullList))) {
        $file = Join-Path $ghDir ($sent[0] + '.native.stdin')
        if (-not (Test-Path -LiteralPath $file)) { $nativeProblems += "$($sent[0]): nothing arrived"; continue }
        $bytes = [System.IO.File]::ReadAllBytes($file)
        if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
            $nativeProblems += "$($sent[0]): starts with a byte-order mark"
        }
        # Compared ordinally: culture-aware comparison, as -ceq uses, ignores an
        # invisible character such as the mark itself.
        $received = $utf8NoBom.GetString($bytes).Replace("`r`n", "`n").TrimEnd("`n")
        if (-not [string]::Equals($received, $sent[1].TrimEnd("`n"), [System.StringComparison]::Ordinal)) {
            $nativeProblems += "$($sent[0]): the value arrived changed"
        }
    }
    Assert-True 'repo setup: a native GitHub CLI gets the key and the list exactly, with no byte-order mark' `
        ($nativeProblems.Count -eq 0) ($nativeProblems -join '; ')

    Reset-FakeGh
    $r = Invoke-Check -Arguments @('-Repo', 'test-owner/repo-one', '-DryRun', '-GhExe', $fakeGh) -Key '' -GitConfig $setupConfig -Script $setupPath
    Assert-Result 'repo setup: -DryRun lists what it would do' $r 0 @([regex]::Escape('test-owner/repo-one -- would set: PRIVACY_HMAC_KEY, PRIVACY_TERMS'), 'nothing was changed')
    Assert-True 'repo setup: -DryRun makes no call' ((Get-FakeGhCalls).Count -eq 0) ('calls were: ' + ((Get-FakeGhCalls) -join ' / '))

    Reset-FakeGh
    Set-TestEnv 'FAKE_GH_FAIL' 'repo-one'
    Assert-Result 'repo setup: a failing repository is reported, and the others are still set' `
        (Invoke-Check -Arguments @('-All', '-GhExe', $fakeGh) -Key '' -GitConfig $setupConfig -Script $setupPath) 1 `
        @([regex]::Escape('test-owner/repo-one -- FAILED at PRIVACY_HMAC_KEY: HTTP 403'), [regex]::Escape('test-owner/repo-two -- key, term list, auto-delete'), '1 of 2 repositories failed')

    Reset-FakeGh
    $listOnlyConfig = Join-Path $tmpRoot 'list-only.gitconfig'
    Write-Utf8 $listOnlyConfig ("[privacy]`n`tlistPath = " + $listPath.Replace('\', '/') + "`n")
    Assert-Result 'repo setup: a term list without a key is refused before anything changes' `
        (Invoke-Check -Arguments @('-All', '-GhExe', $fakeGh) -Key '' -GitConfig $listOnlyConfig -Script $setupPath) 1 @('no key', 'nothing was changed')
    Assert-True 'repo setup: a refusal makes no call' ((Get-FakeGhCalls).Count -eq 0) ('calls were: ' + ((Get-FakeGhCalls) -join ' / '))

    $badList = Join-Path $tmpRoot 'bad-list.csv'
    Write-Utf8 $badList ($fullList + "nothex,label,message`n")
    $badListConfig = Join-Path $tmpRoot 'bad-list.gitconfig'
    Write-Utf8 $badListConfig ("[privacy]`n`thmacKey = $testKey`n`tlistPath = " + $badList.Replace('\', '/') + "`n")
    Assert-Result 'repo setup: a malformed term list is refused' `
        (Invoke-Check -Arguments @('-All', '-GhExe', $fakeGh) -Key '' -GitConfig $badListConfig -Script $setupPath) 1 @('malformed', 'nothing was changed')
    Assert-Result 'repo setup: a name that is not owner/name is refused' `
        (Invoke-Check -Arguments @('-Repo', 'not a repository', '-GhExe', $fakeGh) -Key '' -GitConfig $setupConfig -Script $setupPath) 1 @('not a repository name', 'nothing was changed')
    Assert-Result 'repo setup: a missing GitHub CLI is reported' `
        (Invoke-Check -Arguments @('-All', '-GhExe', (Join-Path $ghDir 'missing.ps1')) -Key '' -GitConfig $setupConfig -Script $setupPath) 1 @('was not found', 'nothing was changed')
    Assert-True 'repo setup: nothing was called during the refusals' ((Get-FakeGhCalls).Count -eq 0) ('calls were: ' + ((Get-FakeGhCalls) -join ' / '))

    # --- Fingerprint, against an independent implementation of fingerprint-v1. ---
    $refHmac = New-Object System.Security.Cryptography.HMACSHA256 (, [Convert]::FromBase64String($testKey))
    $refFingerprint = -join ($refHmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes('fingerprint-v1'))[0..3] | ForEach-Object { $_.ToString('x2') })
    Assert-Result '-Fingerprint matches the reference implementation' `
        (Invoke-Check -Arguments @('-Fingerprint') -Key $testKey) 0 @([regex]::Escape("fingerprint-v1: $refFingerprint"))
    Assert-Result '-Fingerprint without a key fails' (Invoke-Check -Arguments @('-Fingerprint') -Key '') 1 @('no key found')
} finally {
    foreach ($name in $savedEnv.Keys) { [Environment]::SetEnvironmentVariable($name, $savedEnv[$name]) }
    Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ""
if ($failures -eq 0) {
    Write-Host "privacy-check self-test: all $passes passed." -ForegroundColor Green
    exit 0
}
Write-Host "privacy-check self-test: $failures failed, $passes passed." -ForegroundColor Red
exit 1
