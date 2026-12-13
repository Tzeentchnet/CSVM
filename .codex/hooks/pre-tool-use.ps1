#!/usr/bin/env pwsh
# Ordered PreToolUse safeguards for Codex, matching .claude/settings.json.
#
# The content checks themselves are NOT duplicated here. They live in CheckCommitContent.ps1 at
# the repo root, which every harness calls, because three hand-maintained copies of the same
# checks drifted: this file and .pi/extensions/hooks.ts were each missing checks the Claude copy
# had. A check added to the repo script now reaches all three harnesses at once.
#
# Pure ASCII on purpose (PROJECT_CONTEXT.md).

$ErrorActionPreference = 'Stop'
$raw = [Console]::In.ReadToEnd()
if (-not $raw) { exit 0 }
try { $j = $raw | ConvertFrom-Json } catch { exit 0 }
$command = [string]$j.tool_input.command
if (-not $command) { exit 0 }

# Codex has one canonical shell matcher (Bash), including Windows shell commands.
# The Claude Bash-vs-PowerShell guard is not copied because Codex does not expose that distinction.

# Only to LOCATE the gates; each derives the tree(s) it acts on for itself.
$here = git rev-parse --show-toplevel 2>$null
if (-not $here) { exit 0 }

# No direct scripted Godot launch from an agent command; CheckGodotCommand.ps1 allows explicit
# interactive editor launches.
$godot = Join-Path $here 'scripts/CheckGodotCommand.ps1'
if (Test-Path -LiteralPath $godot -PathType Leaf) {
    & $godot -Command $command
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

# No in-place sed on Windows, which rewrites a CRLF file LF; the decision is CheckShellEdit.ps1's.
$sedGuard = Join-Path $here 'scripts/CheckShellEdit.ps1'
if (Test-Path -LiteralPath $sedGuard -PathType Leaf) {
    & $sedGuard -Command $command
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

# No trigger of its own. Whether a command is a commit is the gate's decision, made once in
# CheckCommitContent.ps1 and covered by its self-test. The three harnesses each used to test for
# 'git\s+commit' here, which required the two words to be adjacent and so skipped the gate
# entirely for 'git -C <tree> commit', the form CLAUDE.md prescribes for naming a tree.
$gate = Join-Path $here 'scripts/CheckCommitContent.ps1'
if (-not (Test-Path -LiteralPath $gate -PathType Leaf)) { exit 0 }
& $gate -Command $command
exit $LASTEXITCODE
