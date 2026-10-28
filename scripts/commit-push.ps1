# commit-push.ps1
# Stages all workspace changes (temp/ is .gitignored), commits with the provided
# message, safely integrates any remote changes, and pushes to origin. Run from
# anywhere in the workspace.
#
# Usage:
#   .\scripts\commit-push.ps1 "describe what changed"
#   .\scripts\commit-push.ps1 "describe what changed" -AllowBranch   # deliberate, non-main only
#   .\scripts\commit-push.ps1 "describe what changed" -AllowAiMention   # only when the human asked
#
# Note on commit metadata: before staging anything, the message and the git
# identity are checked by scripts/commit-metadata-check.ps1 -- no AI tool named
# in the message, and only a GitHub username and noreply email as the identity
# (ROUTING.md Hard Constraints). Same deliberate redundancy as the branch check:
# the commit-msg and pre-push hooks run the same check, but only where
# core.hooksPath is set. -AllowAiMention allows a plain mention of a blocked term
# for this one run, for content that genuinely needs the name; it never allows
# attribution trailers or an AI or personal identity.
#
# The message is also checked by scripts/privacy-check.ps1 for personal and
# sensitive information, which has no override. Both checks run before anything
# is staged, and both always run, so every problem is reported at once. In the
# template repository, scripts/template-content-check.ps1 then checks the lines
# the staged changes add to files, before committing.
#
# Note: git need not be on PATH -- this script locates it itself, falling back to
# GitHub Desktop's bundled copy or a standard Git for Windows install.
#
# Note on the branch check: refuses to run at all if the current branch
# isn't ROUTING.md's default (main) unless -AllowBranch is passed -- see
# ROUTING.md's branch-default Hard Constraint. Deliberately redundant with
# the pre-push git hook (scripts/pre-push-check.ps1): that hook only runs
# if core.hooksPath is configured in this clone; this check doesn't depend
# on that at all.
#
# Note on stderr handling: git writes normal progress/status output (e.g. the
# "To <url> ... branch -> branch" push summary) to stderr by design, even on
# full success. Merging that via `2>&1` into a pipeline while
# $ErrorActionPreference = "Stop" is in effect turns it into a terminating
# PowerShell error regardless of git's actual exit code. Every native git call
# below runs under Continue and is judged solely on $LASTEXITCODE -- the
# authoritative, preference-independent signal of real success/failure -- so a
# genuine failure (rejected push, auth error, network issue, etc.) is never
# masked and a benign stderr line never produces a false alarm.
#
# Note on remote integration: if more than one person may push to this repo,
# a clean local commit isn't enough on its own -- see
# knowledge/flow/git-collaboration.md. This script fetches and rebases onto
# origin before every push, and re-validates even after a clean rebase,
# because two edits to different files (or non-adjacent sections of the same
# file) can merge with no git conflict at all and still leave something
# structurally inconsistent -- that's validate.ps1's job to catch, not git's.
# (Two sessions colliding on the exact same append point, like a session-log
# turn, is more likely to surface as a real rebase conflict than to merge
# silently -- verified directly, not assumed.) On any real conflict this script
# stops without pushing rather than guessing at a resolution. After a clean
# rebase it refuses the validation errors the push itself adds; errors already
# on origin are reported but do not block (the validation block below says why).
# It never force-pushes under any circumstance -- that always requires a human
# running the command by hand.
#
# Note on running it again: a refused push leaves its commit local. A run with
# nothing new to commit does not report success while commits are waiting; it
# validates them and pushes them, or refuses again.
#
# scripts/commit-sync-test.ps1 runs this script end to end against a throwaway
# remote, under each PowerShell it must support. Run it after any change here.
# A fork runs it the same way, from its own checkout: it builds a small fixture
# from the system-layer files and copies none of the fork's own record.

param(
    [Parameter(Mandatory = $true)]
    [string]$Message,
    [switch]$AllowBranch,
    [switch]$AllowAiMention
)

$ErrorActionPreference = "Stop"

# Locate git. PATH first, so the script runs on Linux (such as cloud containers) and
# on a Windows machine with a normal Git for Windows install. GitHub Desktop's
# bundled git is the fallback, because on some Windows machines it is the only git
# present.
$git = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)

if (-not $git) {
    $git = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" `
        -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending |
        Select-Object -ExpandProperty FullName -First 1
}

if (-not $git) {
    # Fallback: standard Git install
    $git = "C:\Program Files\Git\cmd\git.exe"
    if (-not (Test-Path $git)) {
        Write-Error "git.exe not found. Install Git for Windows or GitHub Desktop, then retry."
        exit 1
    }
}

# Repo root is one level above this script's directory
$repo = Split-Path $PSScriptRoot -Parent

Write-Host "Repository: $repo"
Write-Host "Git:        $git"
Write-Host ""

# --- Independent branch check, deliberately redundant with the pre-push
#     git hook (.githooks/pre-push / scripts/pre-push-check.ps1). That
#     hook only runs if core.hooksPath is actually configured in this
#     clone; this check doesn't depend on that at all -- it fires for
#     anyone who runs this script, hooksPath set or not. The
#     hook alone is not sufficient. -AllowBranch is the deliberate,
#     visible override -- same philosophy as the hooks' --no-verify,
#     never a silent bypass. ---
$defaultBranch = "main"
# symbolic-ref names the branch even before its first commit, where rev-parse
# --abbrev-ref HEAD fails; a detached HEAD has no symbolic ref and reads as "HEAD".
$ErrorActionPreference = "Continue"
$currentBranch = [string](& $git -C $repo symbolic-ref --quiet --short HEAD 2>$null)
$ErrorActionPreference = "Stop"
$currentBranch = $currentBranch.Trim()
if (-not $currentBranch) { $currentBranch = "HEAD" }
if ($currentBranch -ne $defaultBranch -and -not $AllowBranch) {
    Write-Host ""
    Write-Host "BLOCKED: currently on '$currentBranch', not '$defaultBranch'." -ForegroundColor Red
    Write-Host ""
    Write-Host "ROUTING.md Hard Constraints: this repo defaults to '$defaultBranch'. If a" -ForegroundColor Yellow
    Write-Host "human explicitly asked for a branch, or there's a specific stated reason for" -ForegroundColor Yellow
    Write-Host "isolation, re-run with -AllowBranch to proceed deliberately. Otherwise:" -ForegroundColor Yellow
    Write-Host "  git checkout $defaultBranch" -ForegroundColor Yellow
    Write-Host "  git merge --ff-only $currentBranch   # or rebase/merge as appropriate" -ForegroundColor Yellow
    Write-Host "then re-run this script from $defaultBranch." -ForegroundColor Yellow
    Write-Host ""
    exit 1
} elseif ($currentBranch -ne $defaultBranch) {
    Write-Host "Proceeding on '$currentBranch' -- -AllowBranch was passed deliberately." -ForegroundColor Yellow
    Write-Host ""
}

# --- Commit metadata check, before anything is staged -- see the note at the
#     top. The hooks read the override from ALLOW_AI_MENTION, so it is set only
#     around the commit and push below, and only for -AllowAiMention. An
#     inherited value is cleared first: this script's switch is the one way to
#     allow a mention here, and a variable left over in the calling shell is not
#     a decision made for this commit. ---
Remove-Item Env:ALLOW_AI_MENTION -ErrorAction SilentlyContinue
& (Join-Path $PSScriptRoot "commit-metadata-check.ps1") -Message $Message -Identity -AllowMention:$AllowAiMention
$metadataBlocked = ($LASTEXITCODE -ne 0)
& (Join-Path $PSScriptRoot "privacy-check.ps1") -Message $Message
$privacyBlocked = ($LASTEXITCODE -ne 0)
if ($metadataBlocked -or $privacyBlocked) {
    Write-Host "Nothing staged or committed." -ForegroundColor Red
    exit 1
}

# From here on, native git stderr output must never escalate into a
# terminating PowerShell error -- see note above. $LASTEXITCODE is checked
# explicitly after every call instead.
$ErrorActionPreference = "Continue"

Write-Host "Staging all changes..."
& $git -C $repo add -A 2>&1 | ForEach-Object { Write-Host "  $_" }
$addExit = $LASTEXITCODE
if ($addExit -ne 0) {
    $ErrorActionPreference = "Stop"
    Write-Error ("git add failed (exit " + $addExit + ").")
    exit 1
}

# --- Template content check, on what was just staged, whether or not hooks are
#     active. In the template repository only; see scripts/template-content-check.ps1.
#     The changes stay staged, so nothing is lost: edit the file and run again. ---
& (Join-Path $PSScriptRoot "template-content-check.ps1") -Staged
if ($LASTEXITCODE -ne 0) {
    Write-Host "Nothing committed. Your changes are still staged; fix the file and run this again." -ForegroundColor Red
    exit 1
}

Write-Host "Committing: $Message"
if ($AllowAiMention) { $env:ALLOW_AI_MENTION = "1" }
$commitOut = & $git -C $repo commit -m $Message 2>&1
$commitExit = $LASTEXITCODE
Remove-Item Env:ALLOW_AI_MENTION -ErrorAction SilentlyContinue

# --- Nothing new to commit. A refused push leaves its commit local, so a run that
#     finds nothing to commit may still have commits waiting. It exits 0 only
#     when nothing is waiting either, since anything else would report success
#     with work unpushed, and otherwise validates and pushes what is waiting. ---
$committedNothing = $false
if ($commitOut -match "nothing to commit") {
    $waiting = -1
    & $git -C $repo rev-parse --verify --quiet "refs/remotes/origin/$currentBranch" 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        $waitingText = (& $git -C $repo rev-list --count "origin/$currentBranch..HEAD" 2>$null | Select-Object -First 1)
        if ("$waitingText" -match '^\d+$') { $waiting = [int]"$waitingText" }
    }
    if ($waiting -eq 0) {
        Write-Host "Nothing to commit - workspace is already clean, and no commit is waiting to be pushed."
        exit 0
    }
    $committedNothing = $true
    if ($waiting -gt 0) {
        Write-Host "Nothing new to commit, but $waiting local commit(s) are waiting to be pushed -- validating and pushing them." -ForegroundColor Yellow
    } else {
        Write-Host "Nothing new to commit. Checking origin for commits waiting to be pushed..." -ForegroundColor Yellow
    }
} else {
    $commitOut | ForEach-Object { Write-Host "  $_" }

    if ($commitExit -ne 0) {
        $ErrorActionPreference = "Stop"
        Write-Error ("Commit failed (exit " + $commitExit + ").")
        exit 1
    }
}

# --- Validation before a push, used below.
#
#     validate.ps1 runs in this PowerShell process, not through an interpreter
#     named on PATH: "powershell" does not exist where only PowerShell 7 is
#     installed, as on Linux, and a call that fails to start leaves a stale exit
#     code that would let the push through. A run that does not reach the
#     validator's summary line counts as a failure. The output is captured
#     (Write-Host is stream 6) so that its ERROR lines can be compared between
#     two checkouts. ---
$validateScript = Join-Path $PSScriptRoot "validate.ps1"

function Get-ValidationResult([string]$Root) {
    $lines = @()
    try {
        $lines = @(& $validateScript -RepoRoot $Root 6>&1 2>&1 | ForEach-Object { "$_" })
    } catch {
        $lines += ("validate.ps1 stopped with an error: " + $_.Exception.Message)
    }
    $errors = @($lines | Where-Object { $_ -like "ERROR: *" })
    # The same error reads the same from any checkout: the checkout's own path is
    # left out, and so are line numbers, which move when text above them changes.
    $rootForward = $Root.Replace('\', '/')
    $keys = @($errors | ForEach-Object {
        ($_.Replace($Root, '<repo>').Replace($rootForward, '<repo>')) -replace '(?i)\b(lines?) \d+(-\d+)?', '$1 #'
    })
    return [PSCustomObject]@{
        Lines     = $lines
        Errors    = $errors
        ErrorKeys = $keys
        Ran       = (@($lines | Where-Object { $_ -match "^Validation (passed|failed)" }).Count -gt 0)
    }
}

# The errors in $After that $Before does not have, counting repeats.
function Get-AddedErrors($Before, $After) {
    $pool = New-Object System.Collections.Generic.List[string]
    foreach ($key in $Before.ErrorKeys) { $pool.Add($key) }
    for ($i = 0; $i -lt $After.Errors.Count; $i++) {
        if ($pool.Contains($After.ErrorKeys[$i])) {
            [void]$pool.Remove($After.ErrorKeys[$i])
        } else {
            $After.Errors[$i]
        }
    }
}

$branch = $currentBranch

Write-Host "Fetching origin..."
& $git -C $repo fetch origin 2>&1 | ForEach-Object { Write-Host "  $_" }
$fetchExit = $LASTEXITCODE
if ($fetchExit -ne 0) {
    $ErrorActionPreference = "Stop"
    Write-Error ("git fetch failed (exit " + $fetchExit + "). Not pushing.")
    exit 1
}

& $git -C $repo rev-parse --verify "origin/$branch" 2>&1 | Out-Null
$remoteBranchExists = ($LASTEXITCODE -eq 0)

$validateBeforePush = $false
if ($remoteBranchExists) {
    if ($committedNothing) {
        $aheadCount = (& $git -C $repo rev-list "origin/$branch..HEAD" --count 2>&1).Trim()
        if ($aheadCount -eq "0") {
            Write-Host "Nothing is waiting to be pushed after all."
            exit 0
        }
        $validateBeforePush = $true
    }

    $behindCount = (& $git -C $repo rev-list "HEAD..origin/$branch" --count 2>&1).Trim()

    if ($behindCount -and $behindCount -ne "0") {
        Write-Host "origin/$branch has $behindCount commit(s) not yet in this branch -- rebasing..."
        & $git -C $repo rebase "origin/$branch" 2>&1 | ForEach-Object { Write-Host "  $_" }
        $rebaseExit = $LASTEXITCODE

        if ($rebaseExit -ne 0) {
            $conflicted = @(& $git -C $repo diff --name-only --diff-filter=U 2>&1)
            & $git -C $repo rebase --abort 2>&1 | Out-Null
            $ErrorActionPreference = "Stop"
            Write-Host ""
            if ($conflicted.Count -gt 0) {
                Write-Host "REBASE CONFLICT -- aborted, nothing pushed. Working tree is back to a clean state." -ForegroundColor Red
                Write-Host "Conflicted file(s):" -ForegroundColor Red
                $conflicted | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
                Write-Host ""
                Write-Host "See knowledge/flow/git-collaboration.md section 5 (Resolution by File Type) for how to resolve this." -ForegroundColor Yellow
            } else {
                Write-Host "REBASE FAILED for a reason other than a content conflict (no unmerged files" -ForegroundColor Red
                Write-Host "found) -- aborted, nothing pushed. Working tree is back to a clean state." -ForegroundColor Red
                Write-Host "Inspect manually (e.g. a hook rejected a replayed commit) before retrying." -ForegroundColor Red
            }
            exit 1
        }

        Write-Host "Rebase completed cleanly. Re-validating before push -- a clean rebase across" -ForegroundColor Yellow
        Write-Host "different files can still leave something structurally inconsistent that git's" -ForegroundColor Yellow
        Write-Host "own diff won't flag." -ForegroundColor Yellow
        $validateBeforePush = $true
    }
}

# --- Validate before pushing, and refuse only what this push adds.
#
#     Runs after a clean rebase, and before pushing commits left waiting by an
#     earlier run. If this checkout has errors, validate.ps1 also runs on
#     origin/<branch> as it is, in a temporary worktree outside the repository,
#     and the push is refused only for errors that origin does not have. Errors
#     already there are reported but do not block: append-only rules can make an
#     error permanent (turn-protocol.md section 1), and a gate that refuses every
#     push while one exists teaches sessions to push around it. If the comparison
#     cannot be made, every error counts. ---
if ($validateBeforePush) {
    $after = Get-ValidationResult $repo
    foreach ($line in $after.Lines) { Write-Host "  $line" }

    $before = $null
    if ($after.Ran -and $after.Errors.Count -gt 0) {
        $baseTree = Join-Path ([System.IO.Path]::GetTempPath()) ("commit-push-base-" + [guid]::NewGuid().ToString("N"))
        & $git -C $repo worktree add --detach $baseTree "origin/$branch" 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) {
            $before = Get-ValidationResult $baseTree
        }
        & $git -C $repo worktree remove --force $baseTree 2>&1 | Out-Null
        if (Test-Path $baseTree) { Remove-Item -Recurse -Force $baseTree -ErrorAction SilentlyContinue }
        & $git -C $repo worktree prune 2>&1 | Out-Null
    }

    $refusal = @()
    if (-not $after.Ran) {
        $refusal = @("validate.ps1 did not run to the end, so this push cannot be checked.")
    } elseif ($after.Errors.Count -gt 0) {
        if (-not $before -or -not $before.Ran) {
            $refusal = @("validate.ps1 could not be run on origin/$branch for comparison, so every error counts:") + @($after.Errors | ForEach-Object { "  + $_" })
        } else {
            $added = @(Get-AddedErrors $before $after)
            if ($added.Count -gt 0) {
                $refusal = @("This push adds $($added.Count) error(s) that origin/$branch does not have:") + @($added | ForEach-Object { "  + $_" })
            } else {
                Write-Host "$($after.Errors.Count) error(s) above were already on origin/$branch before this push, and it adds none -- pushing. They are reported here, not fixed." -ForegroundColor Yellow
            }
        }
    }

    if ($refusal.Count -gt 0) {
        $ErrorActionPreference = "Stop"
        Write-Host ""
        Write-Host "VALIDATION FAILED -- not pushing." -ForegroundColor Red
        foreach ($line in $refusal) { Write-Host $line -ForegroundColor Red }
        Write-Host ""
        Write-Host "The commit(s) are still here, not pushed. Fix what is listed, then run this" -ForegroundColor Yellow
        Write-Host "script again: a run with nothing new to commit still validates and pushes the" -ForegroundColor Yellow
        Write-Host "commits waiting. For session logs and Version History tables, see" -ForegroundColor Yellow
        Write-Host "knowledge/flow/git-collaboration.md section 5 (Resolution by File Type)." -ForegroundColor Yellow
        exit 1
    }
}

Write-Host "Pushing to origin..."
if ($AllowAiMention) { $env:ALLOW_AI_MENTION = "1" }
& $git -C $repo push origin $branch 2>&1 | ForEach-Object { Write-Host "  $_" }
$pushExit = $LASTEXITCODE
Remove-Item Env:ALLOW_AI_MENTION -ErrorAction SilentlyContinue

$ErrorActionPreference = "Stop"

if ($pushExit -ne 0) {
    Write-Error ("Push failed (exit " + $pushExit + "). This should be rare right after a successful fetch+rebase above -- if it recurs, someone pushed again in the meantime; re-run this script rather than forcing.")
    exit 1
}

Write-Host ""
Write-Host "Done."
