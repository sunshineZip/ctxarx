[CmdletBinding()]
param()

# Invoked by .githooks/pre-commit (requires `git config core.hooksPath
# .githooks` -- see Architecture.md section 6). Blocks a commit that stages a
# system-layer file without also staging projects/system/session-log.md
# in the same commit -- operationalizes the ROUTING.md Hard Constraint
# "do not make structural system changes without logging them" instead
# of relying on the model to remember it.
#
# If you're testing this hook's block/pass behaviour (e.g. while porting
# it to a fork): a blocked `git commit` creates no new commit. An
# unconditional `git reset --soft HEAD~1` after a blocked attempt therefore
# undoes the commit before it, which may already be pushed. Before running
# any reset, verify whether the commit actually happened (check the exit
# code, or compare `git rev-parse HEAD` before and after) -- never assume.
# If a reset has gone one commit too far, compare against origin/<branch>
# rather than trusting local state; `git reset --soft origin/<branch>`
# restores the pushed position.

# Locate git rather than assuming it is on PATH: PATH first (Linux, and any normal Git
# for Windows install), then GitHub Desktop's bundled copy, which on some Windows
# machines is the only git present. See scripts/validate.ps1 for the full rationale.
$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $gitExe) {
    $gitExe = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -ExpandProperty FullName -First 1
}
if (-not $gitExe -and (Test-Path "C:\Program Files\Git\cmd\git.exe")) {
    $gitExe = "C:\Program Files\Git\cmd\git.exe"
}
if (-not $gitExe) {
    Write-Host "pre-commit: no git executable found, skipping check" -ForegroundColor Yellow
    exit 0
}

$repoRoot = (& $gitExe rev-parse --show-toplevel 2>$null)
if (-not $repoRoot) {
    Write-Host "pre-commit: could not determine repo root, skipping check" -ForegroundColor Yellow
    exit 0
}

$stagedFiles = @(& $gitExe -C $repoRoot diff --cached --name-only)
if ($stagedFiles.Count -eq 0) {
    exit 0
}

# --- Secret-pattern scan (staged additions only). Deliberately narrow: ---
#     matches recognizable token/key SHAPES (a stable prefix or delimiter),
#     not free-form heuristics like a bare "password=" or entropy scoring --
#     narrow keeps false positives low enough that this can safely block
#     rather than warn. This is a mechanical backstop for the ROUTING.md
#     Hard Constraint requiring a pause-and-ask before writing a secret or
#     confidential detail into any tracked file -- it catches what slips
#     past that judgment call, it does not replace it.
$secretPatterns = @(
    @{ Name = 'AWS Access Key ID';      Regex = 'AKIA[0-9A-Z]{16}' }
    @{ Name = 'GitHub token';           Regex = 'gh[pousr]_[A-Za-z0-9]{36,}' }
    @{ Name = 'Slack token';            Regex = 'xox[baprs]-[A-Za-z0-9-]{10,}' }
    @{ Name = 'Stripe live secret key'; Regex = 'sk_live_[A-Za-z0-9]{24,}' }
    @{ Name = 'Private key block';      Regex = '-----BEGIN (RSA |EC |OPENSSH |DSA |PGP )?PRIVATE KEY-----' }
    @{ Name = 'Generic bearer token';   Regex = '(?i)bearer\s+[A-Za-z0-9\-_\.=]{20,}' }
)

$secretHits = @()
foreach ($file in $stagedFiles) {
    $diff = @(& $gitExe -C $repoRoot diff --cached -U0 -- $file 2>$null)
    if ($diff.Count -eq 0) { continue }
    if ($diff -match 'Binary files .* differ') { continue }
    foreach ($line in $diff) {
        if ($line -match '^\+\+\+') { continue }
        if ($line -notmatch '^\+') { continue }
        $content = $line.Substring(1)
        if ($content -match 'pragma:\s*allowlist secret') { continue }
        foreach ($pattern in $secretPatterns) {
            if ($content -match $pattern.Regex) {
                $secretHits += [PSCustomObject]@{ File = $file; Pattern = $pattern.Name }
            }
        }
    }
}

if ($secretHits.Count -gt 0) {
    Write-Host ""
    Write-Host "COMMIT BLOCKED: possible secret detected in staged changes" -ForegroundColor Red
    Write-Host ""
    foreach ($hit in $secretHits) {
        Write-Host "  - $($hit.File)  [$($hit.Pattern)]" -ForegroundColor Red
    }
    Write-Host ""
    Write-Host "If real: rotate/revoke the credential first, then remove it from the staged" -ForegroundColor Yellow
    Write-Host "change entirely (and from history too, if it was ever committed before)." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "If this is a false positive (a placeholder, an already-revoked example key)," -ForegroundColor Yellow
    Write-Host "add 'pragma: allowlist secret' on the same line, or use 'git commit --no-verify'" -ForegroundColor Yellow
    Write-Host "deliberately -- that bypass is visible in the commit process, not silent." -ForegroundColor Yellow
    Write-Host ""
    exit 1
}

# --- Template content check. In the template repository only (TEMPLATE.md at
#     the root), the lines this commit adds to files are checked against the
#     owner's term list; see scripts/template-content-check.ps1. In a fork it does
#     nothing. It prints its own explanation when it blocks. ---
& (Join-Path $PSScriptRoot "template-content-check.ps1") -Staged
if ($LASTEXITCODE -ne 0) {
    exit 1
}

# --- System-layer tracked paths. Mirrors knowledge/flow/upstream-sync.md
#     section 3's Tracked Paths list -- if that list changes, update this too.
#     A Version History archive (<basename>-history.md) is tracked with its file;
#     those under the folders listed here are covered by the folder's pattern. ---
$systemLayerPatterns = @(
    '^ROUTING\.md$',
    '^AGENTS\.md$',
    '^CLAUDE\.md$',
    '^Architecture\.md$',
    '^MarkdownConventions\.md$',
    '^README\.md$',
    '^\.github/copilot-instructions\.md$',
    '^\.github/workflows/privacy-check\.yml$',
    '^knowledge/domains/authoring-guidelines\.md$',
    '^knowledge/domains/_template/',
    '^projects/_template/',
    '^knowledge/flow/',
    '^scripts/',
    '^\.claude/',
    '^\.githooks/',
    '^\.gitignore$',
    '^\.gitattributes$',
    '^(ROUTING|CLAUDE|Architecture|MarkdownConventions|README)-history\.md$',
    '^\.github/copilot-instructions-history\.md$',
    '^knowledge/domains/authoring-guidelines-history\.md$'
)

$sessionLogPath = "projects/system/session-log.md"
$touchedSystemFiles = @($stagedFiles | Where-Object {
    $file = $_
    $systemLayerPatterns | Where-Object { $file -match $_ } | Select-Object -First 1
})

if ($touchedSystemFiles.Count -eq 0) {
    exit 0
}

if ($stagedFiles -contains $sessionLogPath) {
    exit 0
}

Write-Host ""
Write-Host "COMMIT BLOCKED: system-layer file(s) staged without a matching entry in $sessionLogPath" -ForegroundColor Red
Write-Host ""
Write-Host "Files:" -ForegroundColor Red
foreach ($f in $touchedSystemFiles) { Write-Host "  - $f" -ForegroundColor Red }
Write-Host ""
Write-Host "ROUTING.md Hard Constraints: structural changes route through projects/system/" -ForegroundColor Yellow
Write-Host "and get recorded in session-log.md before committing. Stage a turn describing" -ForegroundColor Yellow
Write-Host "this change in $sessionLogPath and include it in this commit." -ForegroundColor Yellow
Write-Host ""
Write-Host "If this genuinely shouldn't require a log entry, use 'git commit --no-verify'" -ForegroundColor Yellow
Write-Host "deliberately -- that bypass is visible in the commit process, not silent." -ForegroundColor Yellow
Write-Host ""
exit 1
