[CmdletBinding()]
param(
    [string]$MessageFile,
    [string]$Message,
    [switch]$Identity,
    [string[]]$Commits = @(),
    [string[]]$RefNames = @(),
    [switch]$AllowMention,
    [switch]$Report
)

# Checks git metadata -- commit messages, author and committer identities, branch
# and tag names -- against two of ROUTING.md's Hard Constraints:
#
#   1. Git metadata names no AI tool. Two tiers, because the two cases are different
#      in kind, not degree:
#      - ATTRIBUTION is always blocked, with no override: an AI tool named in a
#        trailer (Co-authored-by, Claude-Session, Assisted-by, ...), a footer line
#        like "Generated with <tool>", or an AI tool as author or committer. Tools
#        add these on their own, and no legitimate commit needs one.
#      - A MENTION of a blocked term anywhere else is blocked by default, but can be
#        allowed for one command with ALLOW_AI_MENTION=1 in the environment, or
#        commit-push.ps1 -AllowAiMention. Content sometimes genuinely needs the name
#        (a commit about the session-start hook's own settings file, say). A session
#        uses the override only when the human asked for that mention.
#   2. Commits carry no personal identity. Author and committer must be a GitHub
#      username and that account's noreply address, ID+username@users.noreply.github.com
#      (or the older username@users.noreply.github.com). No override: a personal name
#      or email in a pushed commit cannot be taken back. One exception, for commits
#      being pushed only: GitHub's own identity, GitHub <noreply@github.com>, is
#      accepted as committer, because GitHub sets it on every commit made in its web
#      interface. Never as author, and never as the identity this machine would
#      commit with -- a local config claiming to be GitHub is still refused.
#
# Called from four places. The first three are deliberately redundant, the same way
# the branch checks are (ROUTING.md Hard Constraints):
#   .githooks/commit-msg        -MessageFile <path> -Identity   every commit, if hooks are active
#   scripts/pre-push-check.ps1  -Commits <sha...> -RefNames <name...>
#                               backstop for commits made while the hooks were inactive
#   scripts/commit-push.ps1     -Message <text> -Identity       runs whether or not hooks are active
#   scripts/sync-check.ps1      -Identity -Report               session start; prints only
#
# Exit 0 = clean, or mentions only with the override set. Exit 1 = blocked. -Report
# always exits 0.
#
# Deliberately not checked: file contents. This repo's files describe AI tools by
# design (session logs, routing instructions), and the rule is about metadata.
#
# Identities are never echoed when they fail the privacy rule -- this output lands in
# terminals and session transcripts, and repeating a personal email there is the
# leak the rule exists to prevent. An AI identity is echoed, since it is not personal.

$ErrorActionPreference = 'Continue'

# --- Blocked terms. Case-insensitive .NET regexes, ASCII only (Architecture.md
#     section 6, Script portability). Left out on purpose, each because it would block
#     ordinary commits far more often than it caught anything:
#     - first names that are also product names (Devin, Cody, Jules), so only Devin's
#       domain forms are listed;
#     - plain "cursor" (databases, editors) -- only Cursor's tool-specific forms;
#     - bare "GPT", which is also the GUID partition table -- only GPT-with-a-version
#       and ChatGPT;
#     - this repo's own vocabulary: session, turn, prompt, model, agent.
#     "AI" matches in capitals only. A fork working in another language should extend
#     this list rather than replace it. ---
$aiTerms = @(
    'claude',
    'anthropic',
    'copilot',
    'chatgpt',
    'openai',
    '\bgpt-?[0-9]',
    '\bcodex\b',
    'gemini',
    '\bbard\b',
    'cursoragent',
    'cursor\.com',
    '\bcursor[ -](agent|ai|ide|editor)\b',
    'windsurf',
    'codeium',
    'tabnine',
    '\baider\b',
    'devin\.ai',
    'devin-ai',
    '\bllama\b',
    'mistral',
    'perplexity',
    'codewhisperer',
    '\bamazon q\b',
    'sourcegraph',
    '(?-i:\bAI\b)',
    '\bA\.I\.',
    '\bLLMs?\b',
    'language model'
)
$aiPattern = '(?i)(?:' + ($aiTerms -join ')|(?:') + ')'

# --- Attribution shapes. A line is attribution, not a mention, when it names an AI
#     tool AND has one of these shapes:
#     - a "<Something>-by:" line anywhere in the message (Co-authored-by, Assisted-by,
#       Generated-by), not only in git's trailer block, because a reader of the
#       commit cannot tell the difference;
#     - a "<Hyphenated-Key>:" line whose key itself names the tool (Claude-Session);
#     - a footer line that opens with "Generated with", "Written by" and the like.
#       Only at the start of a line: the same words mid-sentence are prose, and stay
#       a mention.
#     Plus anything git itself parses as a trailer -- checked separately below. ---
$byLinePattern = '(?i)^\s*[A-Za-z][A-Za-z0-9-]*-by\s*:'
$hyphenKeyPattern = '^\s*([A-Za-z][A-Za-z0-9]*-[A-Za-z0-9-]+)\s*:'
$footerPattern = '(?i)^\W*(generated|written|authored|co-authored|assisted|produced|created|made)\s+(with|by|using|via|in)\b'

$noreplyPattern = '(?i)^(?:[0-9]+\+)?([A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)@users\.noreply\.github\.com$'

# --- Locate git rather than assuming it is on PATH -- same order as the other
#     scripts; see scripts/validate.ps1 for the full rationale. ---
$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $gitExe) {
    $gitExe = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -ExpandProperty FullName -First 1
}
if (-not $gitExe -and (Test-Path "C:\Program Files\Git\cmd\git.exe")) {
    $gitExe = "C:\Program Files\Git\cmd\git.exe"
}
if (-not $gitExe) {
    Write-Host "commit-metadata-check: no git executable found -- the commit metadata check did NOT run." -ForegroundColor Yellow
    exit 0
}

# This script lives in scripts/, so the repo root is one level up -- independent of
# the caller's working directory, which commit-push.ps1 does not control.
$repoRoot = Split-Path $PSScriptRoot -Parent
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$allowed = $AllowMention -or ($env:ALLOW_AI_MENTION -eq '1')
$findings = New-Object System.Collections.Generic.List[object]

function Add-Finding([string]$Tier, [string]$Where, [string]$Detail) {
    $findings.Add([PSCustomObject]@{ Tier = $Tier; Where = $Where; Detail = $Detail })
}

function Format-Excerpt([string]$Text) {
    $t = $Text.Trim()
    if ($t.Length -gt 90) { $t = $t.Substring(0, 87) + '...' }
    return $t
}

# Scans one message. $TrailerFile holds the same text, for git's own trailer parser.
function Test-MessageText([string]$Text, [string]$TrailerFile, [string]$Where) {
    $trailers = @(& $gitExe -C $repoRoot interpret-trailers --parse $TrailerFile 2>$null |
        Where-Object { $_ -and $_.Trim() })
    foreach ($trailer in $trailers) {
        if ($trailer -match $aiPattern) {
            Add-Finding 'attribution' $Where ("trailer: " + (Format-Excerpt $trailer))
        }
    }
    $trailerSet = @($trailers | ForEach-Object { $_.Trim() })

    $lines = $Text -split "`r?`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line -notmatch $aiPattern) { continue }
        if ($trailerSet -contains $line.Trim()) { continue }

        $isAttribution = $false
        if ($line -match $byLinePattern) { $isAttribution = $true }
        elseif ($line -match $footerPattern) { $isAttribution = $true }
        else {
            $keyMatch = [regex]::Match($line, $hyphenKeyPattern)
            if ($keyMatch.Success -and $keyMatch.Groups[1].Value -match $aiPattern) { $isAttribution = $true }
        }

        if ($isAttribution) {
            Add-Finding 'attribution' $Where ("line " + ($i + 1) + ": " + (Format-Excerpt $line))
        } else {
            Add-Finding 'mention' $Where ("line " + ($i + 1) + ": " + (Format-Excerpt $line))
        }
    }
}

function Test-Identity([string]$Role, [string]$Name, [string]$Email, [string]$Where) {
    if (("$Name <$Email>") -match $aiPattern) {
        Add-Finding 'identity' $Where ("$Role is an AI tool: $Name <$Email>")
        return
    }
    $noreply = [regex]::Match($Email, $noreplyPattern)
    if (-not $noreply.Success) {
        Add-Finding 'identity' $Where "$Role email is not a GitHub noreply address (not shown here)"
        return
    }
    $username = $noreply.Groups[1].Value
    if ($Name -ne $username) {
        Add-Finding 'identity' $Where "$Role name is not the GitHub username '$username' (name not shown here)"
    }
}

function Test-IdentityPair([string]$AuthorName, [string]$AuthorEmail, [string]$CommitterName, [string]$CommitterEmail, [string]$Where, [switch]$AllowGitHubCommitter) {
    if ($AuthorName -eq $CommitterName -and $AuthorEmail -eq $CommitterEmail) {
        Test-Identity 'author and committer' $AuthorName $AuthorEmail $Where
    } else {
        Test-Identity 'author' $AuthorName $AuthorEmail $Where
        # GitHub's web-interface committer: exact name and address, committer only.
        if ($AllowGitHubCommitter -and $CommitterName -ceq 'GitHub' -and $CommitterEmail -ceq 'noreply@github.com') { return }
        Test-Identity 'committer' $CommitterName $CommitterEmail $Where
    }
}

$tmp = [System.IO.Path]::GetTempFileName()
try {
    # --- The message about to be committed (commit-msg hook). Comment lines and
    #     anything below a scissors line are removed first: git strips them before
    #     storing an edited message, and they include the list of changed files,
    #     which would otherwise flag every commit touching a path like the
    #     session-start hook's directory. A -m message keeps '#' lines, but anything
    #     that survives into a commit is caught by the pre-push backstop. ---
    if ($MessageFile) {
        $resolved = (Resolve-Path -LiteralPath $MessageFile -ErrorAction SilentlyContinue)
        if (-not $resolved) {
            Write-Host "commit-metadata-check: message file '$MessageFile' not found -- check did NOT run." -ForegroundColor Yellow
            exit 0
        }
        $raw = [System.IO.File]::ReadAllText($resolved.ProviderPath, [System.Text.Encoding]::UTF8)
        $commentChar = (& $gitExe -C $repoRoot config --get core.commentChar 2>$null)
        if (-not $commentChar -or $commentChar -eq 'auto') { $commentChar = '#' }
        $scissors = '^' + [regex]::Escape($commentChar) + ' -+ >8 -+\s*$'
        $kept = New-Object System.Collections.Generic.List[string]
        foreach ($line in ($raw -split "`r?`n")) {
            if ($line -match $scissors) { break }
            if ($line.StartsWith($commentChar)) { continue }
            $kept.Add($line)
        }
        $text = ($kept -join "`n")
        [System.IO.File]::WriteAllText($tmp, $text, $utf8NoBom)
        Test-MessageText $text $tmp 'message'
    }

    # --- A message passed directly (commit-push.ps1, before it commits). ---
    if ($Message) {
        [System.IO.File]::WriteAllText($tmp, $Message, $utf8NoBom)
        Test-MessageText $Message $tmp 'message'
    }

    # --- The identity the next commit would use. git var resolves it exactly as
    #     git commit will: environment variables first, then config. ---
    if ($Identity) {
        $identityPattern = '^(.*) <([^>]*)> [0-9]+ [-+][0-9]{4}$'
        $authorIdent = (& $gitExe -C $repoRoot var GIT_AUTHOR_IDENT 2>$null)
        $committerIdent = (& $gitExe -C $repoRoot var GIT_COMMITTER_IDENT 2>$null)
        $authorMatch = [regex]::Match([string]$authorIdent, $identityPattern)
        $committerMatch = [regex]::Match([string]$committerIdent, $identityPattern)
        if (-not $authorMatch.Success -or -not $committerMatch.Success) {
            Add-Finding 'identity' 'git config' 'no git identity is configured'
        } else {
            Test-IdentityPair $authorMatch.Groups[1].Value $authorMatch.Groups[2].Value `
                $committerMatch.Groups[1].Value $committerMatch.Groups[2].Value 'git config'
        }
    }

    # --- Commits about to be pushed (pre-push backstop). The stored message is
    #     written to a file by git itself so it arrives as UTF-8 regardless of the
    #     console's code page. ---
    foreach ($sha in $Commits) {
        if (-not $sha) { continue }
        $short = (& $gitExe -C $repoRoot rev-parse --short $sha 2>$null)
        $where = "commit $short"
        & $gitExe -C $repoRoot log -1 --format=%B "--output=$tmp" $sha 2>$null
        $text = [System.IO.File]::ReadAllText($tmp, [System.Text.Encoding]::UTF8)
        Test-MessageText $text $tmp $where
        $fields = ([string](& $gitExe -C $repoRoot log -1 "--format=%an%x1f%ae%x1f%cn%x1f%ce" $sha 2>$null)) -split [char]0x1f
        if ($fields.Count -ge 4) {
            Test-IdentityPair $fields[0] $fields[1] $fields[2] $fields[3] $where -AllowGitHubCommitter
        }
    }

    # --- Branch and tag names being pushed. A name is never attribution, so only
    #     ever a mention. ---
    foreach ($ref in $RefNames) {
        if ($ref -and $ref -match $aiPattern) {
            Add-Finding 'mention' 'ref name' $ref
        }
    }
} finally {
    Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
}

if ($findings.Count -eq 0) {
    exit 0
}

$hardFindings = @($findings | Where-Object { $_.Tier -ne 'mention' })
$mentionFindings = @($findings | Where-Object { $_.Tier -eq 'mention' })
$identityFindings = @($findings | Where-Object { $_.Tier -eq 'identity' })

$identityHelp = @(
    "Ask the human for their GitHub username and noreply address -- do not guess",
    "them, and never use a personal name or email. Then, for this clone:",
    "  git config user.name `"<username>`"",
    "  git config user.email `"<ID>+<username>@users.noreply.github.com`"",
    "Cloud sessions can instead get GIT_AUTHOR_NAME, GIT_AUTHOR_EMAIL,",
    "GIT_COMMITTER_NAME and GIT_COMMITTER_EMAIL from the environment's own",
    "settings -- see Architecture.md section 6."
)

if ($Report) {
    Write-Host ""
    Write-Host "======================================================================" -ForegroundColor Red
    Write-Host " COMMITS FROM THIS CLONE WILL BE REFUSED -- git identity" -ForegroundColor Red
    Write-Host "======================================================================" -ForegroundColor Red
    foreach ($f in $findings) { Write-Host "  - $($f.Detail)" -ForegroundColor Red }
    Write-Host ""
    foreach ($h in $identityHelp) { Write-Host $h -ForegroundColor Yellow }
    Write-Host ""
    exit 0
}

if ($hardFindings.Count -eq 0 -and $allowed) {
    Write-Host ("commit-metadata-check: " + $mentionFindings.Count + " mention(s) of a blocked term allowed by the override:") -ForegroundColor Yellow
    foreach ($f in $mentionFindings) { Write-Host "  - [$($f.Where)] $($f.Detail)" -ForegroundColor Yellow }
    exit 0
}

Write-Host ""
Write-Host "BLOCKED: git metadata names an AI tool or carries a personal identity" -ForegroundColor Red
Write-Host ""
foreach ($f in $findings) {
    $label = ("[" + $f.Tier + "]").PadRight(14)
    Write-Host "  $label $($f.Where) -- $($f.Detail)" -ForegroundColor Red
}
Write-Host ""
Write-Host "ROUTING.md Hard Constraints: commits, identities, and branch and tag names" -ForegroundColor Yellow
Write-Host "name no AI tool, and commits carry only a GitHub username and noreply email." -ForegroundColor Yellow
if ($hardFindings.Count -gt 0) {
    Write-Host ""
    Write-Host "[attribution] and [identity] have no override. Remove the line, or fix the" -ForegroundColor Yellow
    Write-Host "identity (git commit --amend --reset-author after fixing it, for a commit" -ForegroundColor Yellow
    Write-Host "that already exists)." -ForegroundColor Yellow
}
if ($identityFindings.Count -gt 0) {
    Write-Host ""
    foreach ($h in $identityHelp) { Write-Host $h -ForegroundColor Yellow }
}
if ($mentionFindings.Count -gt 0) {
    Write-Host ""
    Write-Host "[mention] is blocked by default. Reword it -- e.g. 'the session-start hook'" -ForegroundColor Yellow
    Write-Host "rather than its path. If the human asked for the name in this commit, allow" -ForegroundColor Yellow
    Write-Host "it for one command: ALLOW_AI_MENTION=1 in that command's environment, or" -ForegroundColor Yellow
    Write-Host "scripts/commit-push.ps1 -AllowAiMention. That never lifts the other two." -ForegroundColor Yellow
}
Write-Host ""
exit 1
