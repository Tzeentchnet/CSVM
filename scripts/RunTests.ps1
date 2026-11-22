<#
.SYNOPSIS
    The one verification entry point: build -> unit tests -> in-engine suites -> goldens,
    with a single summary block and a single exit code.

.DESCRIPTION
    Stages, run in order, each reported PASS / FAIL / SKIP / TODO (goldens also REGEN / FLAKE):

      build    dotnet build CSVM/CSVM.sln. A failure stops the run: nothing downstream can
               say anything useful about a tree that does not compile.
      units    dotnet test CSVM/CSVM.sln -- the xUnit project. Built already by the build
               stage, so it runs --no-build; counts are read from a TRX log rather than
               scraped out of console text. A FAILED units stage does NOT stop the run (only
               a failed build does, above): engine, goldens and hitch all still launch, each
               scored from its own report so a red units row can never read as green in the
               summary block (BL-417).
      engine   Godot with --run-tests, the in-engine assertion suites, with --log-file, which is
               what lets the harness screen native engine ERROR lines. --run-tests implies --det
               by itself. The full catalog runs in concurrent processes of three kinds
               (render: terms, analysis/headless-limits.json): windowed for the suites that need
               a renderer or compile shaders no other suite does, since --headless compiles no
               shader; headless shards (-Shards) for the rest, at about a third of the memory;
               and one headless process for the ci tier on synthetic data (-RealData also runs
               that tier on the real data). Each has its own log, report and scratch
               subdirectory; the stage's verdict is the merge of their reports. The complete run
               is the landing gate: it leaves out SuiteCatalog.ReleaseTier and runs headless the
               suites that are windowed for their shader texts alone. -Release runs every suite,
               and fails on a shader text a headless shard made and no windowed one compiled.
      goldens  The golden-image tripwire: one Godot per shot in analysis/goldens/manifest.json,
               each a pinned --det capture, compared as md5 of the RAW pixel buffer (the engine
               prints it; a PNG's encoded bytes are not the picture). Runs as its own scripted
               pass rather than as an in-engine suite because the --run-tests harness completes
               inside one _Ready call and never yields a frame, so it cannot photograph anything.
               Up to -GoldenWorkers shots launch at once (default 4, measured bit-identical against
               serial), each still with its own process, log, .out/.err and PNG; the silent-death
               retry runs after the whole batch, serially. A mismatch names the shot and leaves the
               actual PNG and that shot's engine log in the configured goldens/ folder. A moved Enhanced shot
               (--graphics=enhanced in its manifest args) is re-rendered once, serially, after the
               batch: back on its pin it is a FLAKE, which keeps the stage out of the red and keeps
               both frames, their diff and a machine census in goldens-failures/<stamp>/;
               off its pin it is MOVED. Every run and every move (re-rendered or not) is appended
               to the main checkout's git-ignored goldens-ledger.jsonl (GoldenLedger.ps1 prints
               it). Each shot is
               launched under a per-shot timeout ($GoldenTimeoutSec); a shot that exceeds it is
               killed, reported as FAIL, and has its evidence preserved -- it never silently hangs
               the suite (BL-320). A shot marked "release": true runs only under -Release.
      perf     -Perf only. Every scenario in analysis/perf/scenarios.json, run under
               --det --perf --no-vsync for a fixed number of SIM frames (never wall seconds --
               the fixed clock advances one sim step per rendered frame, so a frame count is an
               exact amount of simulation). Each scenario is launched several times and the first
               launches are thrown away: a cold file cache reshapes a startup profile rather than
               scaling it. Medians of the kept windows land as one JSON line per scenario in the
               git-ignored perf-history.jsonl at the repo root. The stage records; it does not
               judge. A verdict needs -PerfCompare, which pairs this run against an earlier
               labelled one and prints the ratios.
      hitch    -Hitch only. Two scripted Godot launches -- a clean one and one carrying
               --hitch-inject=50@300 -- that report whether the frame-hitch detector
               (HitchMonitor/HitchSidecar) still fires on a known stall and stays silent without
               one. Awareness-only for the same reason goldens is one: the detector only trips on
               a REAL rendered frame over wall time, which --run-tests's single, frame-free _Ready
               call cannot produce. Reads the printed "[perf] hitch ..." line and the
               .hitches.jsonl sidecar it names, and checks the record's C8 attribution closes over
               its own frame cost. Off by default, even in a full run: it is not part of the
               retained landing gate (build, units, engine, goldens), since it never changes the
               exit code and its own subject changes rarely. Run it with -Hitch when landing a
               change that touches HitchMonitor.cs, HitchSidecar.cs, or the hitch tick in
               Launcher.cs, or periodically otherwise; a run without -Hitch prints it unchecked
               with that same cadence. Always the LAST stage, after perf, so its wall-time
               evidence is never taken beside engine, golden, or perf load.

    Exit code: 1 if any stage FAILED, 0 otherwise. A stage that skipped -- no game data, no
    Godot, -SkipUnits / -SkipEngine -- is NOT a failure, but it is printed as a skip and the
    summary names what went unchecked: "the data was not there" must never read as "the
    check held".

    Memory: every Godot launch (each shard, each golden shot) is admitted on its own against the
    machine-wide ledger of MemoryLedgerCore.ps1 and waits while it does not fit; its watchdog starts
    at admission. A launch that waits past the ledger's maximum wait, or that the engine refuses
    below the memory floor, ends the run DEFERRED with exit 3, neither PASS nor FAIL. See
    docs/tooling.md.

    Rebuild: when CSVM.dll changes after the build stage (another build on this tree), or a
    running launch logs "Cannot instantiate C# script", the run's launches are killed within about
    a second and the run ends "DEFERRED: rebuild, ...", exit 3: nothing after that point measured
    the built binary. A red summary points at docs/verification.md's known environmental reds.

    Green stamp: a PASS of the complete run (no selection, no skipped stage) writes a stamp keyed on
    the content of CSVM/, CSVM.Tests/ and analysis/goldens/ as the working tree holds it, shared by
    every worktree (TreeStampCore.ps1). The plain complete run on content that carries one prints
    "already green" and exits 0 without running; any other argument runs, and -Force is the one
    that changes nothing else. CheckPushGreen.ps1 asks for the stamp before a push to main.

    Gaming mode (GamingMode.ps1 on|off|status): read at every stage boundary. While it is on, a run
    that holds the whole engine catalog or the goldens ends "DEFERRED: gaming mode, ...", exit 3,
    before it builds (or at that stage, when the mode came on mid-run), and "status" lists it as
    owed. A smaller run takes a machine-wide lock before its next heavy stage (waiting runs print
    who holds it), holds it to the summary, and runs on the marker's dotnet -m, priority, CPU
    threads and watchdog factor; past its maxWaitSec it ends DEFERRED too. Budgets are not compared,
    -Perf and -Hitch report DEFERRED (gaming mode) without changing the exit code, and the summary
    prints a "gaming mode:" line. Off, the run's processes sit at below-normal priority, so they
    yield the CPU to anything else on the machine. See docs/tooling.md.

    Wall-time budgets: each stage row prints the measured budget for the lane the run
    is in (the complete gate, or -Quick), from analysis\verification-budgets.json -- which is where
    the numbers and the rule that set them live, so this help names the file rather than figures
    that would drift out of it. A stage over its budget prints "over budget" and is listed after
    the summary. These are AWARENESS thresholds and NEVER change the exit code: this is a
    workstation, and load the script cannot see must not turn a correct tree red. A skipped stage
    is compared against nothing. Build carries no budget. The landing gate's total is held to the
    lane's totalLimit, a stated limit: past it, work moves to the release tier. The engine budget
    is capped at 80 percent of a shard's ceiling, so no budget sits at the kill line.

    Extracted game data is found through CSVM_DATA_ROOT by the engine and the unit tests
    alike, so this runs from a git worktree -- which has no extracted/, no tools/ and no
    CrimsonSkiesGame/ -- with that one variable pointed at the primary tree. Godot is
    resolved the same way RunGame.ps1 resolves it: this tree first, then CSVM_DATA_ROOT.

.PARAMETER Filter
    Substring filter on the in-engine suite names (-Filter weapons runs weapons-defs and
    weapons-fire). Engine stage only; the unit tests are unaffected -- use -UnitFilter.

.PARAMETER Suite
    Exact in-engine suite name(s), comma separated: -Suite weapons-fire runs that one suite and
    nothing else, where -Filter weapons-fire would still run anything else carrying the substring.
    A name no suite carries selects nothing and FAILS the stage; it is never an empty pass.
    Composable with -Filter, whose substring terms are unioned with these exact ones.

.PARAMETER UnitFilter
    Passed to dotnet test --filter, so the whole VSTest grammar is available: a
    FullyQualifiedName~Name for one test or class, or Tier=Quick for the checked-in quick unit
    tier. A filter matching no test FAILS the units stage rather than reporting a green zero.

.PARAMETER Shards
    How many Godot processes the engine stage divides the catalog over. 0 (the default) means the
    default (6) for a full run and 1 for an explicit -Suite/-Filter/-Quick selection, which
    is faster started once than started N times. A full run adds one process per suite the weights
    file runs alone, so 6 is six shared shards and the alone shard, and 1 is one shared shard and the
    alone shard; a selection keeps its count. Six is what the memory ledger admits at once with the
    development machine's own programs open; pass 7 on a machine with about 30 GB free or more.
    Membership comes from analysis/engine-suite-weights.json through the harness's own
    shard:<index>/<count> term, so it is deterministic: the same tree divides the same way every
    run. Each shard gets its own engine log, report, scratch subdirectory and watchdog, which
    kills it once its log has not grown for $EngineStallSec or at $EngineCeilingSec; the stage's
    verdict is the merge of every shard's report, and a shard exiting 0 without one FAILS the stage.
    Each shard also gets its own --net-port-base, from a slot this run holds for the stage, so no two
    shards of this or a concurrent run open one port; at most 10 processes (docs/tooling.md).

.PARAMETER Quick
    The broad partial confidence gate: build, the quick unit tier (Tier=Quick&Tier!=Release), the quick engine
    tier (--run-tests=tier:quick), and nothing else. Goldens and hitch are skipped and every
    omitted surface is named in the summary's "not checked:" lines. Membership of both tiers is
    checked in -- SuiteCatalog.QuickTier and the [Trait("Tier", "Quick")] classes -- and chosen by
    what each representative can catch, never inferred from a diff. An explicit -Suite/-Filter is
    added to the engine tier (quick plus the suite under edit); an explicit -UnitFilter replaces the
    unit tier, since the VSTest grammar can express the union itself. It is partial by construction
    and never satisfies the landing gate, which is the complete run.

.PARAMETER SkipUnits
    Skip the dotnet test stage.

.PARAMETER SkipEngine
    Skip the Godot --run-tests stage.

.PARAMETER SkipGoldens
    Skip the golden-image stage (it is the slow one -- one Godot launch per shot).

.PARAMETER RegenGoldens
    Re-render every shot and rewrite analysis/goldens/manifest.json with the hashes measured.
    Deliberately a separate switch and never automatic: the rewritten file is the review artifact,
    so a moved hash has to be explained in the commit that moves it. Without -Release, the
    release-only shots keep the pins they have.

.PARAMETER Release
    Also run what every other complete run leaves out: the golden shots marked "release": true in
    the manifest, the unit tests marked [Trait("Tier", "Release")], the in-engine suites of
    SuiteCatalog.ReleaseTier, and the suites of
    headless-limits.json's headlessShaders in the windowed shard, with the check that a windowed
    process compiled every shader text. The battery before a release passes it.

.PARAMETER GoldenWorkers
    How many golden shots launch at once. Default 4: an A/B of 1/2/3/4 workers, three repeats each,
    found the complete 16-shot manifest bit-identical (raw-pixel hash, captured frame, size, adapter) at
    every count with no GPU/driver contention observed on the machine measured, and 4 was the
    fastest of them (~29s against ~87s serial). Shots run in registry-order batches of this size;
    a shot's own process, log, .out/.err and PNG stay exactly as unique as the serial path, and the
    silent-death --verbose retry still happens, serially, after the whole batch has reported. Pass
    1 for the serial reference path. This was measured on one machine only, so a hash that moves
    under N>1 elsewhere is a disproof for THAT machine, not a tuning problem to chase
    (PLAN-fast-verification C21).

.PARAMETER Hitch
    Run the hitch-detector check (two scripted Godot launches probing HitchMonitor/HitchSidecar).
    Off by default, even in a full run: the check is awareness-only, never changes the exit code,
    and its own subject changes rarely, so it is not part of the retained landing gate (build,
    units, engine, goldens). Run it explicitly when landing a change that touches
    HitchMonitor.cs, HitchSidecar.cs, or the hitch tick in Launch/FrameInstruments.cs, or periodically otherwise;
    a run without -Hitch names it in the summary's "not checked:" lines with that same cadence.
    Ignored under -Quick, which never runs it. Always the last stage to launch Godot, so its
    wall-time evidence is never taken beside engine, golden, or perf load (LOG-13, PERF-12/13/14).

.PARAMETER SkipHitch
    Force the hitch-detector check off even if -Hitch is also given. The check is opt-in by
    default (see -Hitch), so this exists for a caller that always passes -Hitch and still needs to
    suppress it for one run.

.PARAMETER Perf
    Also run the perf stage: every scenario in analysis/perf/scenarios.json under
    --det --perf --no-vsync for a fixed number of SIM frames, one JSON record per scenario
    appended to the git-ignored perf-history.jsonl at the repo root. It measures and records;
    it never judges. A regression verdict comes from a paired A/B (-PerfCompare), never from a
    threshold: machine drift makes a committed number lie (verification METHOD-3, PERF-5).

.PARAMETER PerfLabel
    Tags this run's history records (default "run"). The A/B protocol is: label the baseline,
    flip the one line under test, rebuild, run again with -PerfCompare pointed at that label.

.PARAMETER PerfCompare
    After measuring, pair each scenario against the most recent record carrying this label and
    print the ratios, with the reason each awareness metric is not a verdict. The two builds'
    CSVM.dll hashes are compared too: identical hashes mean the run measured the same binary
    twice, which is a noise floor, not an A/B (METHOD-6).

.PARAMETER PerfFilter
    Substring filter on the perf scenario names.

.PARAMETER PerfIterations
    Launches per scenario, overriding the manifest. The first (manifest "warmups") are discarded:
    a cold OS file cache reshapes a startup profile instead of scaling it (PERF-7).

.PARAMETER PerfFrames
    Sim frames per launch, overriding the manifest.

.PARAMETER Graphics
    "original" (default) or "enhanced" -- appends --graphics=enhanced to the perf and hitch
    launches ONLY, never to goldens or the engine suites. The goldens' enhanced shots name the
    flag in their own manifest args, so the set is the same whichever value this takes. Printed
    in the perf/hitch stage headers. "original" appends nothing, so the
    default launch argument lists are byte-identical to a run that omits this parameter.

.PARAMETER GoldenOutputRoot
    An existing absolute directory outside the checkout for golden PNGs, logs and retained failure
    evidence. The stage creates goldens/ and goldens-failures/ below it. When omitted, the existing
    .scratch locations are used.

.PARAMETER WaitQuiet
    Before the build, wait until no scripted CSVM Godot runs on this machine (any tree; one with a
    ledger reservation or a scripted flag such as --det or --run-tests), printing the pid, ledger
    kind and worktree of each one waited on. The user's own play (without a scripted flag such as --det) and an editor are never waited on. The memory ledger
    already queues each launch on memory; this waits out the CPU and GPU contention that runs a
    golden shot past its watchdog or flips an enhanced golden. Past -QuietTimeoutSec the run ends
    DEFERRED, exit 3, without building.

.PARAMETER QuietTimeoutSec
    The longest -WaitQuiet waits, in seconds (default 1800, the memory ledger's own cap).

.PARAMETER Force
    Run the complete battery although this tree's content already carries a green stamp.

.PARAMETER SelfTest
    Check the rebuild stop's trigger (Get-RebuildCause) against a scratch DLL and log, the stall
    watchdog, the shard plan, and the goldens' moved-shot verdict and frame diff, then exit
    without building or launching Godot.

.EXAMPLE
    .\scripts\RunTests.ps1
    Build, the unit tests, the in-engine suites, one summary block, one exit code.

.EXAMPLE
    .\scripts\RunTests.ps1 -Filter weapons -SkipUnits
    Build, then only the in-engine suites whose name contains "weapons".

.EXAMPLE
    .\scripts\RunTests.ps1 -Suite weapons-fire -SkipUnits -SkipGoldens
    Build, then that one suite exactly -- the targeted engine loop. Hitch is already off by
    default, so nothing extra is needed to keep it out of this loop.

.EXAMPLE
    .\scripts\RunTests.ps1 -Hitch -SkipUnits -SkipEngine -SkipGoldens
    Build, then only the hitch-detector check -- the isolated loop for a change to
    HitchMonitor.cs, HitchSidecar.cs, or the hitch tick in Launch/FrameInstruments.cs.

.EXAMPLE
    .\scripts\RunTests.ps1 -Shards 1
    The same run with the catalog in one shared shard beside the alone shard -- the reference path
    an A/B compares against.

.EXAMPLE
    .\scripts\RunTests.ps1 -Quick
    The broad partial gate: build, the quick unit tier, the quick engine tier, and a summary
    naming every surface it did not check.

.EXAMPLE
    .\scripts\RunTests.ps1 -Perf -PerfLabel base -SkipUnits -SkipEngine -SkipGoldens
    Measure the perf scenario set and file it under the label "base". Flip the one line under
    test, then repeat with -PerfLabel change -PerfCompare base for the paired verdict.

.EXAMPLE
    $env:CSVM_DATA_ROOT = 'Z:\Crimson Skies'; .\scripts\RunTests.ps1
    The same run from a git worktree, reading the primary tree's data and Godot.

.EXAMPLE
    .\scripts\RunTests.ps1 -GoldenOutputRoot 'D:\CSVM-golden-output'
    The complete gate with every generated golden image kept outside the checkout.

.EXAMPLE
    .\scripts\RunTests.ps1 -GoldenWorkers 1 -SkipUnits -SkipEngine
    The golden stage serial -- the reference path an A/B compares against.
#>

[CmdletBinding()]
param(
    [string]$Filter = "",
    [string]$Suite = "",
    [string]$UnitFilter = "",
    [int]$Shards = 0,
    [switch]$Quick,
    [switch]$SkipUnits,
    [switch]$SkipEngine,
    [switch]$SkipGoldens,
    [switch]$RegenGoldens,
    [switch]$Release,
    [int]$GoldenWorkers = 4,
    [switch]$Hitch,
    [switch]$SkipHitch,
    [switch]$Perf,
    [string]$PerfLabel = "run",
    [string]$PerfCompare = "",
    [string]$PerfFilter = "",
    [int]$PerfIterations = 0,
    [int]$PerfFrames = 0,
    [ValidateSet("original", "enhanced")]
    [string]$Graphics = "original",
    [string]$GoldenOutputRoot = "",
    [switch]$WaitQuiet,
    [int]$QuietTimeoutSec = 1800,
    [switch]$RealData,
    [switch]$Force,
    [switch]$SelfTest
)

$ErrorActionPreference = "Stop"

# The engine stage's selector, in the harness's own comma-separated term grammar (suite:<name>
# exact, tier:<name> a checked-in tier, anything else a substring). Terms union, so -Suite and
# -Filter compose, and -Quick's tier joins the union rather than being replaced by an explicit
# selection: that is what makes "quick plus this one suite I am editing" expressible. Every term
# must match something or the stage fails.
$SelectorTerms = @()
foreach ($exact in ($Suite -split ',')) {
    if ($exact.Trim()) {
        $SelectorTerms += "suite:$($exact.Trim())"
    }
}
if ($Filter.Trim()) {
    $SelectorTerms += $Filter.Trim()
}
if ($Quick) {
    $SelectorTerms += "tier:quick"
}
$EngineSelector = ($SelectorTerms -join ",")
if ($Quick -and -not $UnitFilter) {
    # A class's Quick trait reaches its release sweeps too (xUnit merges class and method traits).
    $UnitFilter = "Tier=Quick&Tier!=Release"
}
$SkipGoldensNow = ($SkipGoldens -or $Quick)
# Perf/hitch only: "original" appends nothing, so the default arg lists are byte-identical
# to a run that omits -Graphics. Goldens and the engine suites never see this array.
$GraphicsArgs = if ($Graphics -eq "enhanced") { @("--graphics=enhanced") } else { @() }
# The hitch stage's own opt-in gate ($RunHitchNow) is computed where the stage runs, after perf --
# it is the one stage whose default is off rather than on, so it is not part of this shared block.

$RepoRoot   = Split-Path $PSScriptRoot -Parent
$ProjectDir = Join-Path $RepoRoot "CSVM"
$Sln        = Join-Path $ProjectDir "CSVM.sln"
$ScratchDir = Join-Path $RepoRoot ".scratch"
$GoldenRoot = $ScratchDir
if ($GoldenOutputRoot) {
    $fullyQualified = if ($env:OS -eq "Windows_NT") {
        $GoldenOutputRoot -match '^(?:[A-Za-z]:[\\/]|\\\\[^\\/]+[\\/][^\\/]+(?:[\\/]|$))'
    } else {
        $GoldenOutputRoot.StartsWith("/")
    }
    if (-not $fullyQualified) {
        throw "-GoldenOutputRoot must be an absolute path."
    }
    $GoldenRoot = [System.IO.Path]::GetFullPath($GoldenOutputRoot)
    if (-not (Test-Path -LiteralPath $GoldenRoot -PathType Container)) {
        throw "-GoldenOutputRoot must name an existing directory: $GoldenRoot"
    }
    $comparison = if ($env:OS -eq "Windows_NT") {
        [System.StringComparison]::OrdinalIgnoreCase
    } else {
        [System.StringComparison]::Ordinal
    }
    $separator = [System.IO.Path]::DirectorySeparatorChar
    $trimChars = [char[]]@(
        [System.IO.Path]::DirectorySeparatorChar,
        [System.IO.Path]::AltDirectorySeparatorChar)
    $repoPrefix = $RepoRoot.TrimEnd($trimChars) + $separator
    if ($GoldenRoot.Equals($RepoRoot, $comparison) -or $GoldenRoot.StartsWith($repoPrefix, $comparison)) {
        throw "-GoldenOutputRoot must be outside the checkout: $GoldenRoot"
    }
    for ($directory = Get-Item -LiteralPath $GoldenRoot; $directory; $directory = $directory.Parent) {
        if (($directory.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "-GoldenOutputRoot and its ancestors must not be links or junctions: $GoldenRoot"
        }
    }
}
# The assembly Godot actually loads. Hashing it is the only honest answer to "did the new build
# run" (METHOD-6): a dirty tree gives A and B the same commit, and Copy-Item keeps mtimes, so
# nothing else distinguishes two builds of one revision.
$PerfDll    = Join-Path $ProjectDir ".godot\mono\temp\bin\Debug\CSVM.dll"
$Inv        = [System.Globalization.CultureInfo]::InvariantCulture
# A golden shot's watchdog is wall time from admission: a shot logs nothing while it renders.
$GoldenWatchdogSec = 300
# An engine shard is killed when its log has not grown for the stall time, or at the ceiling: under
# another run's load a shard slows down but keeps logging, and a hung one stops (docs/tooling.md).
$EngineStallSec = 120
$EngineCeilingSec = 1200
# The watchdogs in force, each scaled by gaming mode's watchdog factor at every stage boundary.
$GoldenTimeoutSec = $GoldenWatchdogSec
$EngineStallTimeoutSec = $EngineStallSec
$EngineCeilingTimeoutSec = $EngineCeilingSec
# No engine budget written into the budgets file may reach the ceiling: one there would go red
# without ever printing "over budget" first.
$EngineBudgetCapSec = [math]::Floor(0.8 * $EngineCeilingSec)
# Shared shards for the FULL catalog when -Shards is not given; each alone suite adds a process on
# top (Get-EngineShardPlan). Six is what the memory ledger admits at once beside the windowed shard
# and the synthetic process on the development machine with the user's own programs open (about
# 27 GB free): a seventh waited out a whole shard as a second wave there. -Shards 7, the most the
# run's ten net port blocks allow ($NetPortSlotShards), suits a machine with about 30 GB free or
# more. The shard watchdogs above judge each launch's progress, so they are not a budget the shard
# count may be tuned against.
$DefaultEngineShards = 6

# tools/ is git-ignored, so a git worktree checkout has no Godot. Fall back to the primary
# tree named by CSVM_DATA_ROOT -- the same env var the engine and the unit tests read for
# extracted/, so one `$env:CSVM_DATA_ROOT = 'Z:\Crimson Skies'` makes a worktree runnable.
# The NON-console binary on purpose. Its console twin opens a "Godot Engine (Console)" window that
# takes the foreground, and a full run launches Godot ~19 times, so a test run repeatedly steals the
# desktop from whoever is using it. Measured over a 45-frame run: the console build held the
# foreground in 25 of 58 samples (the console window, the game window, and an untitled one between
# them); this build, 0 of 52. Nothing is lost by the swap because every stage already reads its
# results from --log-file and the JSON reports, never from stdout; anything that needs to be seen on
# the console is echoed from the log below. Launching it needs Invoke-Godot -- a GUI-subsystem
# binary neither blocks PowerShell nor keeps its output inside the caller's pipes.
. (Join-Path $PSScriptRoot "GodotPath.ps1")
$GodotExe = Get-GodotExe -RepoRoot $RepoRoot

# Every launch goes on a separate, never-displayed Windows desktop, so nothing this script starts can
# appear on screen at all. The engine hides its own window too, but only once _Ready knows the flags
# -- measured 1.0 s after the window appears, which is Godot booting, times ~19 launches. A window
# belongs to the desktop its process was started on, and that is fixed before the process runs.
# Falls back to the visible desktop rather than failing: the tests must still run where it is
# refused, just visibly.
# Every Godot launch below is admitted against the machine-wide memory ledger (Invoke-GodotPool).
. (Join-Path $PSScriptRoot "MemoryLedgerCore.ps1")
# Every goldens run and every golden move is appended to the goldens ledger.
. (Join-Path $PSScriptRoot "GoldenLedgerCore.ps1")
. (Join-Path $PSScriptRoot "TreeStampCore.ps1")

# The complete lane: every stage over everything. Only its PASS writes the green stamp, keyed on the
# content it judged (TreeStampCore.ps1), which CheckPushGreen.ps1 asks for before a push to main.
$CompleteRun = -not ($EngineSelector -or $UnitFilter -or $SkipUnits -or $SkipEngine -or $SkipGoldens -or $RegenGoldens -or $SelfTest)
$GreenKey = if ($CompleteRun) { Get-TreeKey -Root $RepoRoot -Paths $GreenKeyPaths } else { "" }
$GreenWhat = "CSVM/, CSVM.Tests/ and analysis/goldens/"
# The plain complete run on content that already passed it, in any worktree, returns at once. Any
# other argument asks for a run of its own, and -Force is the one that asks for nothing else.
$plainRun = @($PSBoundParameters.Keys | Where-Object { $_ -notin @("WaitQuiet", "QuietTimeoutSec") }).Count -eq 0
$green = if ($CompleteRun -and $plainRun) { Get-TreeStamp -Root $RepoRoot -Kind "green" -Key $GreenKey } else { $null }
if ($green) {
    Write-Host ""
    Write-Host "--- RunTests ------------------------------------------------------------"
    Write-Host "  PASS  already green: this tree's $GreenWhat passed the complete" -ForegroundColor Green
    Write-Host "        battery at $($green.time) in $($green.tree) ($($green.commit))" -ForegroundColor Green
    foreach ($line in @($green.stages | Where-Object { $_ })) { Write-Host "        $line" -ForegroundColor DarkGray }
    Write-Host "  result: PASS -- 0.0s total, exit 0; nothing ran, -Force runs the battery again" -ForegroundColor Green
    Write-Host "-------------------------------------------------------------------------"
    exit 0
}

# Gaming mode never starts the whole engine catalog or the goldens (Get-GamingDeferral). Decided
# here, before anything is opened or built, so the caller hears at once and can go on with a
# selection; GamingMode.ps1 status lists the run as owed.
$RunLabel = if ($CompleteRun) { "the complete battery" } else {
    "RunTests.ps1 " + (@($PSBoundParameters.GetEnumerator() | ForEach-Object { if ($_.Value -is [switch]) { "-$($_.Key)" } else { "-$($_.Key) $($_.Value)" } }) -join " ")
}
$gamingDeferral = if ($SelfTest) { $null } else {
    Get-GamingDeferral -Settings (Get-GamingMode) -FullEngine (-not $SkipEngine -and -not $EngineSelector) -Goldens (-not $SkipGoldensNow)
}
if ($gamingDeferral) {
    Add-GamingOwed -Worktree $RepoRoot -What $RunLabel
    Write-Host "  result: DEFERRED before the build, exit $MemDeferredExitCode; $gamingDeferral" -ForegroundColor Yellow
    exit $MemDeferredExitCode
}

# Before the desktop and the job exist, so a run that gives up leaves nothing open in this session.
if ($WaitQuiet -and -not (Wait-QuietMachine -TimeoutSec $QuietTimeoutSec)) {
    Write-Host "  result: DEFERRED before the build, exit $MemDeferredExitCode; another CSVM Godot ran past -QuietTimeoutSec ${QuietTimeoutSec}s" -ForegroundColor Yellow
    exit $MemDeferredExitCode
}
. (Join-Path $PSScriptRoot "HiddenDesktop.ps1")
. (Join-Path $PSScriptRoot "XrSimFeature.ps1")
$HiddenDesktop = Open-HiddenDesktop
# Every child below joins this job, held until the summary, so a killed runner takes them with it.
$null = Open-RunJob

# Gaming mode (GamingMode.ps1): read at every stage boundary. On, the run holds the machine-wide lock
# from the first heavy stage to the summary and its job runs throttled; off, the job runs at
# below-normal priority. -Heavy marks a stage gaming mode never starts: switched on mid-run, the run
# is deferred there instead of queueing.
$Gaming = New-GamingRun -Worktree $RepoRoot
function Enter-GamingStage {
    param([string]$Name, [switch]$NoWait, [switch]$Heavy)
    if ($Heavy -and -not $script:Deferred) {
        $line = Get-GamingDeferral -Settings (Get-GamingMode) -FullEngine ($Name -eq "engine") -Goldens ($Name -eq "goldens")
        if ($line) {
            $script:Deferred = $line
            $script:DeferredStage = $Name
            Add-GamingOwed -Worktree $RepoRoot -What $RunLabel
            Write-Host "  $line" -ForegroundColor Yellow
            return
        }
    }
    Sync-GamingStage $Gaming -NoWait:$NoWait
    $script:GoldenTimeoutSec = Get-GamingTimeoutSec $Gaming.Settings $GoldenWatchdogSec
    $script:EngineStallTimeoutSec = Get-GamingTimeoutSec $Gaming.Settings $EngineStallSec
    $script:EngineCeilingTimeoutSec = Get-GamingTimeoutSec $Gaming.Settings $EngineCeilingSec
    if ($Gaming.Deferred -and -not $script:Deferred) {
        $script:Deferred = $Gaming.Deferred
        $script:DeferredStage = $Name
    }
}
# The lock is released in the finally at the end of this script, however the run ends.
try {
if (-not $SelfTest) {
    Enter-GamingStage "build"
    if ($Gaming.Deferred) {
        Close-HiddenDesktop
        Close-RunJob
        Write-Host "  $(Format-GamingSummary $Gaming)" -ForegroundColor Yellow
        Write-Host "  result: DEFERRED before the build, exit $MemDeferredExitCode; $($Gaming.Deferred)" -ForegroundColor Yellow
        exit $MemDeferredExitCode
    }
}

if (-not (Test-Path $Sln)) {
    throw "Solution not found at $Sln"
}
if (-not (Test-Path $ScratchDir)) {
    $null = New-Item -ItemType Directory -Path $ScratchDir
}

# Runs Godot to completion and returns its exit code.
#
# The call operator cannot be used here: PowerShell only blocks on CONSOLE-subsystem executables, so
# `& $gui.exe` returns the instant the process starts and every stage would measure nothing.
#
# The stream redirection is not for capture -- it is what keeps the engine off the terminal. Started
# without std handles, the non-console binary calls AttachConsole(ATTACH_PARENT_PROCESS) and reopens
# stdout on CONOUT$, writing straight to the console screen buffer, past whatever the caller
# redirected; that is how a run can measure 0 captured lines while its text lands on screen anyway
# (SHELL-10). Handing the process real handles at creation leaves its own stdout alone. The files
# are only a post-mortem for a launch that dies before --log-file exists; the log is still the
# record every stage scores itself from.
#
# Start-Process cannot do the redirecting: with -RedirectStandard* it disposes the object it hands
# back, so $p.ExitCode reads as empty and every stage scores a green run as FAIL. Both pipes are
# drained asynchronously BEFORE the wait, or a chatty launch fills the ~4 KB buffer and deadlocks.
#
# When the hidden desktop is open every launch goes there instead, which is the same call with the
# std handles built by hand; the ProcessStartInfo path below is the fallback for a session that was
# refused one, and is what keeps this readable as a plain process launch.
#
# SHELL-19: the argument string is re-split by the callee, and this repo's path contains a space, so
# any argument carrying one is quoted here or Godot receives it split.
function Invoke-Godot {
    param(
        [Parameter(Mandatory=$true)][string[]]$Arguments,
        [int]$TimeoutSec = 0,
        [Parameter(Mandatory=$true)][string]$Kind
    )
    $item = [pscustomobject]@{ Label = $Kind; Args = $Arguments; Launch = $null; ExitCode = $MemDeferredExitCode }
    Invoke-GodotPool -Items @($item) -Kind $Kind -MaxConcurrent 1 -TimeoutSec $TimeoutSec
    return $item.ExitCode
}

# Set to the DEFERRED line once a launch waited past $MemMaxWaitSec, the engine refused to start
# below the memory floor, or the binary changed under the run (Get-RebuildCause). From then on no
# launch is admitted, and the run ends DEFERRED with the ledger's $MemDeferredExitCode.
$script:Deferred = $null
$script:DeferredStage = $null
# The CSVM.dll the build stage produced (its FileInfo), and whether a rebuild has stopped the run.
$script:BuiltDll = $null
$script:Rebuilt = $false
$script:RebuildCheck = $null

# A pool launch's --log-file, or "". Every pool launch names it in its own arguments, Invoke-Godot's
# included.
function Get-LaunchLog {
    param($Item)
    $at = [array]::IndexOf([string[]]@($Item.Args), "--log-file")
    if ($at -ge 0 -and $at + 1 -lt @($Item.Args).Count) { return [string]@($Item.Args)[$at + 1] }
    return ""
}

# Seconds since a running launch's log last grew, counted from its admission until it first does.
function Get-LaunchQuietSec {
    param($Item)
    $log = Get-LaunchLog $Item
    $length = if ($log -and (Test-Path -LiteralPath $log)) { (Get-Item -LiteralPath $log).Length } else { -1 }
    if ($length -ne $Item.LogLength) {
        $Item.LogLength = $length
        $Item.Quiet.Restart()
    }
    return $Item.Quiet.Elapsed.TotalSeconds
}

# The rebuild line, or $null. Checked at most once a second: the DLL's write time and size against
# the build stage's, and each running launch's log for the line a launch that met a half-written
# or swapped assembly prints before it sits until its watchdog.
function Get-RebuildCause {
    param([object[]]$Running)
    if (-not $script:BuiltDll) { return $null }
    if ($script:RebuildCheck -and $script:RebuildCheck.Elapsed.TotalSeconds -lt 1) { return $null }
    $script:RebuildCheck = [System.Diagnostics.Stopwatch]::StartNew()
    $now = Get-Item -LiteralPath $PerfDll -ErrorAction SilentlyContinue
    $cause = $null
    if (-not $now) {
        $cause = "CSVM.dll was deleted"
    } elseif ($now.LastWriteTimeUtc -ne $script:BuiltDll.LastWriteTimeUtc -or $now.Length -ne $script:BuiltDll.Length) {
        $cause = "CSVM.dll was rewritten at $($now.LastWriteTime.ToString('HH:mm:ss'))"
    }
    foreach ($item in $Running) {
        if ($cause) { break }
        $log = Get-LaunchLog $item
        # Only a log under 64 KB is read: one whose Launcher loaded passes that within seconds.
        $small = $log -and (Test-Path -LiteralPath $log) -and (Get-Item -LiteralPath $log).Length -lt 64KB
        if ($small -and (Select-String -LiteralPath $log -Pattern 'Cannot instantiate C# script' -SimpleMatch -Quiet)) {
            $cause = "$($item.Label) logged 'Cannot instantiate C# script'"
        }
    }
    if (-not $cause) { return $null }
    return "DEFERRED: rebuild, $cause after this run's build, so its launches were stopped; re-run once that build is done"
}

# Launches each item's .Args (at most $MaxConcurrent in flight), every launch admitted first by the
# machine-wide memory ledger (MemoryLedgerCore.ps1), and sets each item's .ExitCode. A launch is
# killed (exit 124) at $TimeoutSec, or once its --log-file has not grown for $StallSec, and its
# .Overdue says which. Both watchdogs start at admission, so waiting for memory never counts toward either.
# Order and membership never change; only start times move. An item never started keeps the
# .ExitCode it came with. An engine-shard item records its peak only when its .LearnPeak is true.
function Invoke-GodotPool {
    param([object[]]$Items, [string]$Kind, [int]$MaxConcurrent, [int]$TimeoutSec, [int]$StallSec = 0)
    $pending = New-Object System.Collections.Queue
    foreach ($item in $Items) { $pending.Enqueue($item) }
    $running = New-Object System.Collections.ArrayList
    $waiter = $null
    while ($running.Count -gt 0 -or ($pending.Count -gt 0 -and -not $script:Deferred)) {
        foreach ($item in @($running)) {
            if ($TimeoutSec -gt 0 -and $item.Watch.Elapsed.TotalSeconds -ge $TimeoutSec) {
                $item.Overdue = "ran past its ${TimeoutSec}s wall-time watchdog"
            } elseif ($StallSec -gt 0 -and (Get-LaunchQuietSec $item) -ge $StallSec) {
                $item.Overdue = "its log did not grow for ${StallSec}s"
            }
            if (-not $script:Rebuilt -and -not $item.Overdue -and -not (Test-GodotExited $item.Launch)) { continue }
            # An overdue launch is killed here, and its reservation released only after the kill.
            $item.ExitCode = Wait-Godot -Launch $item.Launch -TimeoutSec 1
            Close-MemReservation -Reservation $item.Reservation -LearnShardPeak:([bool]$item.LearnPeak)
            $running.Remove($item)
            if ($script:Rebuilt) {
                # Stopped, not finished: it reads as never started, as a launch the ledger deferred does.
                $item.Launch = $null
                $item.ExitCode = $MemDeferredExitCode
                continue
            }
            if ($item.ExitCode -eq $MemTripwireExitCode -and -not $script:Deferred) {
                $script:Deferred = "DEFERRED: memory, $($item.Label) exited $MemTripwireExitCode, the engine found available memory below the floor"
                Write-Host "  $script:Deferred" -ForegroundColor Yellow
            }
        }
        while ($pending.Count -gt 0 -and $running.Count -lt $MaxConcurrent -and -not $script:Deferred) {
            $next = $pending.Peek()
            # An item may carry its own ledger kind: an engine stage holds windowed and headless shards.
            $itemKind = if ($next.PSObject.Properties["Kind"] -and $next.Kind) { $next.Kind } else { $Kind }
            if (-not $waiter) { $waiter = New-MemWaiter -Kind $itemKind -Label $next.Label -Worktree $RepoRoot }
            $reservation = Step-MemWaiter $waiter
            if ($waiter.Deferred) { $script:Deferred = $waiter.Deferred }
            if (-not $reservation) { break }
            $waiter = $null
            $null = $pending.Dequeue()
            $env:CSVM_MEM_RESERVATION = $reservation.Path
            try {
                $next.Launch = Start-Godot -Arguments $next.Args
            } finally {
                Remove-Item Env:\CSVM_MEM_RESERVATION -ErrorAction SilentlyContinue
            }
            Set-MemReservationPid -Reservation $reservation -ProcessId (Get-GodotPid $next.Launch)
            $next | Add-Member -NotePropertyName Reservation -NotePropertyValue $reservation -Force
            $next | Add-Member -NotePropertyName Watch -NotePropertyValue ([System.Diagnostics.Stopwatch]::StartNew()) -Force
            $next | Add-Member -NotePropertyName Quiet -NotePropertyValue ([System.Diagnostics.Stopwatch]::StartNew()) -Force
            $next | Add-Member -NotePropertyName LogLength -NotePropertyValue ([long]-1) -Force
            $next | Add-Member -NotePropertyName Overdue -NotePropertyValue $null -Force
            $null = $running.Add($next)
        }
        if (-not $script:Deferred -and ($cause = Get-RebuildCause -Running $running)) {
            $script:Deferred = $cause
            $script:Rebuilt = $true
            Write-Host "  $cause" -ForegroundColor Yellow
            if ($waiter -and $waiter.Held) { $waiter.Held.Stream.Dispose() }
            # The job kills every launch of this run at once, so the reaping above returns at once;
            # without a job each is killed there after a second.
            Close-RunJob
            continue
        }
        Start-Sleep -Milliseconds 200
    }
}

# The engine stage's processes, in three groups the harness's render: term selects (SuiteRender): one
# windowed shard plus one per suite the weights file runs alone, which the harness's plan puts last;
# the shared count of headless shards (-Shards, gaming mode's tunable, or the default); and one
# headless process for the ci tier on the synthetic data root. -RealData also runs the ci tier on
# the real data, in the headless shards, so that process is an extra pass. A selection keeps one
# process per group, since it never holds a full shard's worlds. Learns says, per process, whether
# its peak teaches the ledger: only a windowed or headless shard of the complete catalog under the
# default count does, because any other plan hands a shard a different share of the catalog.
function Get-EngineShardPlan {
    param([int]$Requested, [string]$Selector, $GamingSettings, [int]$AloneCount, [switch]$RealData, [switch]$Release)
    # Three ledger kinds for a windowed process, since they differ fivefold in memory: the gate's
    # shard, -Release's (every shader-text suite on top), and a selection's or an alone suite's.
    $windowedKind = if ($Selector) { "engine-suites" } elseif ($Release) { "engine-shard" } else { "engine-windowed" }
    $shared = $Requested
    if ($shared -le 0) {
        $shared = if ($Selector) { 1 } elseif ($GamingSettings) { $GamingSettings.shards } else { $DefaultEngineShards }
    }
    if ($GamingSettings) { $shared = [math]::Min($shared, $GamingSettings.shards) }
    $windowed = if ($Selector) { 1 } else { 1 + $AloneCount }
    $default = -not $Selector -and -not $GamingSettings -and $shared -eq $DefaultEngineShards
    $groups = @(
        [pscustomobject]@{ Render = "windowed"; Count = $windowed; Headless = $false; Synthetic = $false
            Extra = $false; Kind = $windowedKind; Learns = @(for ($k = 1; $k -le $windowed; $k++) { $default -and $k -eq 1 }) }
        [pscustomobject]@{ Render = $(if ($RealData) { "headless+synthetic" } else { "headless" }); Count = $shared
            Headless = $true; Synthetic = $false; Extra = $false; Kind = "engine-headless"
            Learns = @(for ($k = 1; $k -le $shared; $k++) { $default -and -not $RealData }) }
        [pscustomobject]@{ Render = "synthetic"; Count = 1; Headless = $true; Synthetic = $true
            Extra = [bool]$RealData; Kind = "engine-headless"; Learns = @($false) }
    )
    return [pscustomobject]@{
        Shared = $shared; Windowed = $windowed; Total = $windowed + $shared + 1; Groups = $groups
        Learns = @($groups | ForEach-Object { $_.Learns })
    }
}

# The order the pool admits the engine stage's processes in; it admits in order and waits on its
# head. The synthetic process goes beside the windowed shard, while the headless shards could not
# all fit anyway, so it never trails them as a wave of its own. An alone suite's process goes last,
# so its estimate never holds the headless shards back while the windowed shard runs.
function Get-EngineLaunchOrder {
    param([object[]]$Runs, [string]$Selector)
    $alone = @($Runs | Where-Object { $_.Kind -eq "engine-suites" -and -not $Selector })
    $rest = @($Runs | Where-Object { $alone -notcontains $_ })
    return @($rest | Where-Object { $_.Render -eq "windowed" }) + @($rest | Where-Object { $_.Synthetic }) +
           @($rest | Where-Object { $_.Render -ne "windowed" -and -not $_.Synthetic }) + $alone
}

# The non-blocking half of Invoke-Godot, so the engine stage can have several shards in flight.
# Returns a launch object Wait-Godot consumes exactly once; the two paths (hidden desktop, plain
# ProcessStartInfo) are distinguished by its Kind, because only the second has streams to drain.
function Start-Godot {
    param(
        [Parameter(Mandatory=$true)][string[]]$Arguments
    )
    $quoted = @()
    foreach ($a in $Arguments) {
        if ($a -match '\s' -and $a -notmatch '^".*"$') {
            # --flag=value with a space keeps the flag outside the quotes, or Godot reads the whole
            # token as one path.
            if ($a -match '^(--[^=]+)=(.*)$') { $quoted += ('{0}="{1}"' -f $Matches[1], $Matches[2]) }
            else { $quoted += ('"{0}"' -f $a) }
        } else {
            $quoted += $a
        }
    }
    # Beside this run's own --log-file, so a crash in shot 3 of 11 leaves its evidence next to
    # shot 3 rather than being overwritten by shot 4.
    $streamBase = Join-Path $ScratchDir "godot"
    for ($i = 0; $i -lt $Arguments.Count - 1; $i++) {
        if ($Arguments[$i] -eq "--log-file") {
            $streamBase = $Arguments[$i + 1]
        }
    }
    if ($HiddenDesktop) {
        # CreateProcess takes ONE command line and it must carry argv[0] itself.
        $cmdLine = ('"{0}" {1}' -f $GodotExe, ($quoted -join " "))
        $handle = Invoke-WithXrSimFeature -Arguments $Arguments -Launch {
            Start-OnHiddenDesktop -Exe $GodotExe -CommandLine $cmdLine `
                                  -WorkingDirectory $RepoRoot `
                                  -StdOut "$streamBase.out" -StdErr "$streamBase.err"
        }
        return [pscustomobject]@{ Kind = "desktop"; Handle = $handle }
    }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName               = $GodotExe
    $psi.Arguments              = ($quoted -join " ")
    $psi.WorkingDirectory       = $RepoRoot
    $psi.UseShellExecute        = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    # Off Windows a windowed launch goes into a headless gamescope instead (HiddenDesktop.ps1).
    $exitFile = Use-HeadlessCompositor -Psi $psi
    $p = Invoke-WithXrSimFeature -Arguments $Arguments -Launch { [System.Diagnostics.Process]::Start($psi) }
    # Joined after it starts, which is safe because Godot starts no child process of its own.
    Add-ToRunJob -Process $p
    return [pscustomobject]@{
        Kind = "process"; Process = $p; StreamBase = $streamBase; ExitFile = $exitFile
        OutRead = $p.StandardOutput.ReadToEndAsync()
        ErrRead = $p.StandardError.ReadToEndAsync()
    }
}

# A Start-Godot launch's state, for either path: a desktop launch is a raw handle, a plain one a
# Process (the only kind off Windows, where the handle APIs do not exist).
function Test-GodotExited {
    param($Launch)
    if ($Launch.Kind -eq "desktop") { return [CSVMMemLedger]::HasExited($Launch.Handle) }
    return $Launch.Process.HasExited
}

function Get-GodotPid {
    param($Launch)
    if ($Launch.Kind -eq "desktop") { return [CSVMMemLedger]::ProcessId($Launch.Handle) }
    return $Launch.Process.Id
}

# Waits for one Start-Godot launch and returns its exit code (124 on timeout).
function Wait-Godot {
    param(
        [Parameter(Mandatory=$true)]$Launch,
        [int]$TimeoutSec = 0
    )
    if ($Launch.Kind -eq "desktop") {
        return Wait-OnHiddenDesktop -Process $Launch.Handle -TimeoutSec $TimeoutSec
    }
    $p = $Launch.Process
    if ($TimeoutSec -gt 0 -and -not $p.WaitForExit($TimeoutSec * 1000)) {
        if ($Launch.ExitFile) { $p.Kill($true) } else { $p.Kill() }
        $p.WaitForExit()
        $code = 124
        if ($Launch.ExitFile) { $null = Get-HeadlessExitCode $Launch.ExitFile }
    } elseif ($Launch.ExitFile) {
        $p.WaitForExit()
        $code = Get-HeadlessExitCode $Launch.ExitFile
    } else {
        $code = $p.ExitCode
    }
    [System.IO.File]::WriteAllText("$($Launch.StreamBase).out", $Launch.OutRead.Result)
    [System.IO.File]::WriteAllText("$($Launch.StreamBase).err", $Launch.ErrRead.Result)
    return $code
}

# A golden shot's verdict: "ok" on its pin, else "moved", except a moved Enhanced shot (its own
# args carry --graphics=enhanced) outside a regeneration, which is re-rendered once ("recheck").
# A re-render back on the pin is a "flake": those shots move by a pixel or one level under
# conditions no probe has reproduced, so one such move is evidence to keep, not a red.
function Get-GoldenVerdict {
    # $RetryHash untyped on purpose: $null means not yet re-rendered, "" a re-render with no hash.
    param($Shot, $Hash, $RetryHash, [switch]$Regen)
    if ($Hash -eq $Shot.hash) { return "ok" }
    if ($Regen -or @($Shot.args) -notcontains "--graphics=enhanced") { return "moved" }
    if ($null -eq $RetryHash) { return "recheck" }
    if ($RetryHash -eq $Shot.hash) { return "flake" }
    return "moved"
}

# How two frames of one shot differ, in the terms a flip is judged by: how many pixels, by how
# many levels at most, and inside which box. The PNGs are decoded here and the compare is compiled
# against System alone, since System.Drawing's assemblies differ between PowerShell 5.1 and 7.
function Get-GoldenFrameDiff {
    param([string]$A, [string]$B)
    if (-not ("CsvmGoldenDiff" -as [type])) {
        Add-Type -Language CSharp -TypeDefinition @"
using System;

public static class CsvmGoldenDiff
{
    public static string Compare(byte[] a, byte[] b, int width, int height, int stride)
    {
        int n = 0, max = 0, x0 = width, y0 = height, x1 = -1, y1 = -1;
        for (int y = 0; y < height; y++)
            for (int x = 0; x < width; x++)
            {
                int d = 0;
                for (int c = 0; c < 4; c++)
                    d = Math.Max(d, Math.Abs(a[y * stride + x * 4 + c] - b[y * stride + x * 4 + c]));
                if (d == 0) continue;
                n++; max = Math.Max(max, d);
                x0 = Math.Min(x0, x); y0 = Math.Min(y0, y); x1 = Math.Max(x1, x); y1 = Math.Max(y1, y);
            }
        if (n == 0) return "pixel-identical";
        return String.Format("{0} pixel(s) differ, at most {1} level(s), inside ({2},{3})-({4},{5})", n, max, x0, y0, x1, y1);
    }
}
"@
    }
    try {
        Add-Type -AssemblyName System.Drawing
        $frames = @(foreach ($path in $A, $B) {
            $bmp = New-Object System.Drawing.Bitmap $path
            try {
                $rect = New-Object System.Drawing.Rectangle 0, 0, $bmp.Width, $bmp.Height
                $lock = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                $bytes = New-Object byte[] ($lock.Stride * $bmp.Height)
                [System.Runtime.InteropServices.Marshal]::Copy($lock.Scan0, $bytes, 0, $bytes.Length)
                $bmp.UnlockBits($lock)
                [pscustomobject]@{ Size = "$($bmp.Width)x$($bmp.Height)"; W = $bmp.Width; H = $bmp.Height; Stride = $lock.Stride; Bytes = $bytes }
            } finally { $bmp.Dispose() }
        })
        if ($frames[0].Size -ne $frames[1].Size) { return "sizes differ, $($frames[0].Size) against $($frames[1].Size)" }
        return [CsvmGoldenDiff]::Compare($frames[0].Bytes, $frames[1].Bytes, $frames[0].W, $frames[0].H, $frames[0].Stride)
    } catch {
        return "no diff: $($_.Exception.Message)"
    }
}

if ($SelfTest) {
    $failed = 0
    function Assert-SelfTest {
        param([bool]$Ok, [string]$What)
        $script:RebuildCheck = $null
        if ($Ok) { Write-Host "  PASS  $What" } else { Write-Host "  FAIL  $What" -ForegroundColor Red; $script:failed++ }
    }
    $dir = Join-Path ([System.IO.Path]::GetTempPath()) "csvm-rebuild-selftest-$PID"
    $null = New-Item -ItemType Directory -Path $dir -Force
    $savedAvail = $env:CSVM_MEM_AVAILABLE_GB
    try {
        $PerfDll = Join-Path $dir "CSVM.dll"
        [System.IO.File]::WriteAllText($PerfDll, "built")
        $log = Join-Path $dir "s1.log"
        [System.IO.File]::WriteAllText($log, "Godot Engine v4.7`n")
        $shard = [pscustomobject]@{ Label = "s1"; Args = @("--path", $ProjectDir, "--log-file", $log, "res://scenes/Main.tscn") }
        $built = Get-Item -LiteralPath $PerfDll
        $script:BuiltDll = $built
        Assert-SelfTest (-not (Get-RebuildCause -Running @($shard))) "the build's own stamp and a clean log do not trigger"
        $script:BuiltDll = [pscustomobject]@{ LastWriteTimeUtc = $built.LastWriteTimeUtc; Length = $built.Length + 1 }
        Assert-SelfTest ((Get-RebuildCause -Running @()) -like "DEFERRED: rebuild, CSVM.dll was rewritten at *") "a different size triggers"
        $script:BuiltDll = [pscustomobject]@{ LastWriteTimeUtc = $built.LastWriteTimeUtc.AddSeconds(-5); Length = $built.Length }
        Assert-SelfTest ((Get-RebuildCause -Running @()) -like "DEFERRED: rebuild, CSVM.dll was rewritten at *") "a different write time triggers"
        $script:BuiltDll = $built
        [System.IO.File]::AppendAllText($log, "ERROR: Cannot instantiate C# script because the associated class could not be found.`n")
        Assert-SelfTest ((Get-RebuildCause -Running @($shard)) -like "DEFERRED: rebuild, s1 logged 'Cannot instantiate C# script'*") "a running launch's log line triggers"
        Assert-SelfTest (-not (Get-RebuildCause -Running @())) "the log line of a launch no longer running does not"
        Remove-Item -LiteralPath $PerfDll
        Assert-SelfTest ((Get-RebuildCause -Running @()) -like "DEFERRED: rebuild, CSVM.dll was deleted*") "a deleted DLL triggers"

        # The stall rule through the pool, the running host's PowerShell standing in for Godot on the
        # hidden desktop, admitted by a private memory ledger.
        $script:BuiltDll = $null
        $script:MemLedgerDir = Join-Path $dir "mem"
        $script:MemHistoryFile = Join-Path $MemLedgerDir "history.json"
        $script:MemEstimatesFile = Join-Path $MemLedgerDir "estimates.json"
        $env:CSVM_MEM_AVAILABLE_GB = "64"
        $GodotExe = (Get-Process -Id $PID).Path
        $fakes = [ordered]@{
            steady = '1..10 | ForEach-Object { Add-Content -LiteralPath ''LOG'' x; Start-Sleep -Milliseconds 500 }'
            hung   = 'Start-Sleep 60'
            spam   = 'while ($true) { Add-Content -LiteralPath ''LOG'' x; Start-Sleep -Milliseconds 300 }'
        }
        $fakeRuns = @(foreach ($name in $fakes.Keys) {
            $fakeLog = Join-Path $dir "$name.log"
            # The trailing # makes the host read the --log-file pair as a comment.
            [pscustomobject]@{ Label = $name; Launch = $null; ExitCode = -1
                Args = @("-NoProfile", "-Command", ($fakes[$name].Replace("LOG", $fakeLog) + " #"), "--log-file", $fakeLog) }
        })
        Invoke-GodotPool -Items $fakeRuns -Kind "probe" -MaxConcurrent 3 -TimeoutSec 15 -StallSec 3
        Assert-SelfTest ($fakeRuns[0].ExitCode -eq 0 -and -not $fakeRuns[0].Overdue) "a launch whose log keeps growing outlives the stall time"
        Assert-SelfTest ($fakeRuns[1].ExitCode -eq 124 -and $fakeRuns[1].Overdue -eq "its log did not grow for 3s") "a launch whose log never grows is killed at the stall time"
        Assert-SelfTest ($fakeRuns[2].ExitCode -eq 124 -and $fakeRuns[2].Overdue -eq "ran past its 15s wall-time watchdog") "a launch that never stops logging is killed at the ceiling"

        # The shard plan: the windowed shard and an alone suite's process come on top of the shared
        # headless count, then the synthetic process; only the default plan's windowed and headless
        # shards teach the estimates.
        $gamingTwo = [pscustomobject]@{ shards = 2 }
        $plans = [ordered]@{
            "default"      = @((Get-EngineShardPlan -Requested 0 -AloneCount 1), 6, 9, "1,0,1,1,1,1,1,1,0")
            "-Shards 6"    = @((Get-EngineShardPlan -Requested 6 -AloneCount 1), 6, 9, "1,0,1,1,1,1,1,1,0")
            "-Shards 7"    = @((Get-EngineShardPlan -Requested 7 -AloneCount 1), 7, 10, "0,0,0,0,0,0,0,0,0,0")
            "-RealData"    = @((Get-EngineShardPlan -Requested 0 -AloneCount 1 -RealData), 6, 9, "1,0,0,0,0,0,0,0,0")
            "-Shards 1"    = @((Get-EngineShardPlan -Requested 1 -AloneCount 1), 1, 4, "0,0,0,0")
            "-Shards 2"    = @((Get-EngineShardPlan -Requested 2 -AloneCount 1), 2, 5, "0,0,0,0,0")
            "gaming mode"  = @((Get-EngineShardPlan -Requested 0 -GamingSettings $gamingTwo -AloneCount 1), 2, 5, "0,0,0,0,0")
            "gaming, -Shards 6" = @((Get-EngineShardPlan -Requested 6 -GamingSettings $gamingTwo -AloneCount 1), 2, 5, "0,0,0,0,0")
            "a selection"  = @((Get-EngineShardPlan -Requested 0 -Selector "hud" -AloneCount 1), 1, 3, "0,0,0")
            "a selection, -Shards 3" = @((Get-EngineShardPlan -Requested 3 -Selector "hud" -AloneCount 1), 3, 5, "0,0,0,0,0")
        }
        foreach ($case in $plans.Keys) {
            $p, $shared, $total, $learns = $plans[$case]
            $got = ($p.Learns | ForEach-Object { [int]$_ }) -join ","
            Assert-SelfTest ($p.Shared -eq $shared -and $p.Total -eq $total -and $got -eq $learns) "shard plan, ${case}: $($p.Shared) shared of $($p.Total) process(es), learns $got"
        }
        # The launch order: the synthetic process right behind the windowed shard, an alone suite last.
        $runs = @(
            [pscustomobject]@{ Label = "w1"; Render = "windowed"; Synthetic = $false; Kind = "engine-windowed" }
            [pscustomobject]@{ Label = "w2"; Render = "windowed"; Synthetic = $false; Kind = "engine-suites" }
            [pscustomobject]@{ Label = "h1"; Render = "headless"; Synthetic = $false; Kind = "engine-headless" }
            [pscustomobject]@{ Label = "h2"; Render = "headless"; Synthetic = $false; Kind = "engine-headless" }
            [pscustomobject]@{ Label = "syn"; Render = "synthetic"; Synthetic = $true; Kind = "engine-headless" }
        )
        $order = (Get-EngineLaunchOrder -Runs $runs | ForEach-Object { $_.Label }) -join ","
        Assert-SelfTest ($order -eq "w1,syn,h1,h2,w2") "launch order, a full run: $order"
        $order = (Get-EngineLaunchOrder -Runs @($runs | Where-Object { $_.Label -ne "w2" }) -Selector "hud" | ForEach-Object { $_.Label }) -join ","
        Assert-SelfTest ($order -eq "w1,syn,h1,h2") "launch order, a selection: $order"

        # The goldens' moved-shot verdict over fabricated shots, and the frame diff over two
        # frames one pixel and one level apart.
        $enh = [pscustomobject]@{ hash = "pin"; args = @("--chapter=C1", "--det", "--graphics=enhanced") }
        $faithful = [pscustomobject]@{ hash = "pin"; args = @("--chapter=C1", "--det") }
        Assert-SelfTest ((Get-GoldenVerdict -Shot $enh -Hash "pin") -eq "ok") "goldens: an Enhanced shot on its pin is ok"
        Assert-SelfTest ((Get-GoldenVerdict -Shot $enh -Hash "a1") -eq "recheck") "goldens: a moved Enhanced shot is re-rendered once"
        Assert-SelfTest ((Get-GoldenVerdict -Shot $enh -Hash "a1" -RetryHash "pin") -eq "flake") "goldens: moved, then on its pin at the re-render, is a flake"
        Assert-SelfTest ((Get-GoldenVerdict -Shot $enh -Hash "a1" -RetryHash "a1") -eq "moved") "goldens: moved, then moved again, is moved"
        Assert-SelfTest ((Get-GoldenVerdict -Shot $enh -Hash "a1" -RetryHash "") -eq "moved") "goldens: a re-render that printed no hash is moved"
        Assert-SelfTest ((Get-GoldenVerdict -Shot $faithful -Hash "a1") -eq "moved") "goldens: a moved Faithful shot is moved, with no re-render"
        Assert-SelfTest ((Get-GoldenVerdict -Shot $enh -Hash "a1" -Regen) -eq "moved") "goldens: -RegenGoldens re-renders nothing"
        # System.Drawing is Windows-only on .NET 7 and later, so off Windows the diff reads "no diff".
        if ([Environment]::OSVersion.Platform -ne 'Win32NT') {
            Write-Host "  SKIP  goldens: frame diff (System.Drawing is Windows-only)"
        } else {
            Add-Type -AssemblyName System.Drawing
            $frames = @(foreach ($green in 0, 1) {
                $bmp = New-Object System.Drawing.Bitmap 4, 3
                $bmp.SetPixel(2, 1, [System.Drawing.Color]::FromArgb(255, 0, $green, 0))
                $framePath = Join-Path $dir "frame$green.png"
                $bmp.Save($framePath, [System.Drawing.Imaging.ImageFormat]::Png)
                $bmp.Dispose()
                $framePath
            })
            $diff = Get-GoldenFrameDiff $frames[0] $frames[1]
            Assert-SelfTest ($diff -eq "1 pixel(s) differ, at most 1 level(s), inside (2,1)-(2,1)") "goldens: frame diff, $diff"
            Assert-SelfTest ((Get-GoldenFrameDiff $frames[0] $frames[0]) -eq "pixel-identical") "goldens: frame diff of a frame against itself"
        }
    } finally {
        $env:CSVM_MEM_AVAILABLE_GB = $savedAvail
        Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
        Close-HiddenDesktop
        Close-RunJob
    }
    Write-Host ""
    if ($failed -gt 0) { Write-Host "SELFTEST FAIL: $failed check(s)" -ForegroundColor Red; exit 1 }
    Write-Host "SELFTEST PASS" -ForegroundColor Green
    exit 0
}

# Runs dotnet to completion in the run's job, writing its stdout and stderr lines to this script's
# output as they arrive and setting $LASTEXITCODE, as the call operator would. The call operator
# gives no handle to join to the job; this start does. Stderr lines arrive as plain strings, never
# as the ErrorRecords that under "Stop" would end the run mid-stage.
function Invoke-Dotnet {
    param(
        [Parameter(Mandatory=$true)][string[]]$Arguments,
        [hashtable]$Environment = @{}
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName        = "dotnet"
    $psi.Arguments       = (($Arguments | ForEach-Object {
        if ($_ -match '[\s"]') { '"{0}"' -f ($_ -replace '"', '\"') } else { $_ }
    }) -join " ")
    $psi.UseShellExecute        = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.StandardOutputEncoding = [Console]::OutputEncoding
    $psi.StandardErrorEncoding  = [Console]::OutputEncoding
    foreach ($name in $Environment.Keys) {
        $psi.EnvironmentVariables[$name] = $Environment[$name]
    }
    $p = [System.Diagnostics.Process]::Start($psi)
    # Joined after it starts, since ProcessStartInfo cannot start suspended: a child dotnet started
    # before this line would run outside the job, and its host has the SDK to load before it starts any.
    Add-ToRunJob -Process $p
    # Both streams are read at once, or a full stderr pipe blocks dotnet while stdout is drained.
    $readers = @($p.StandardOutput, $p.StandardError)
    $pending = @($readers[0].ReadLineAsync(), $readers[1].ReadLineAsync())
    while ($pending[0] -or $pending[1]) {
        for ($i = 0; $i -lt 2; $i++) {
            if ($pending[$i] -and $pending[$i].IsCompleted) {
                $line = $pending[$i].Result
                if ($null -eq $line) {
                    $pending[$i] = $null
                } else {
                    $line
                    $pending[$i] = $readers[$i].ReadLineAsync()
                }
            }
        }
        $open = @($pending | Where-Object { $_ })
        if ($open.Count -gt 0) {
            $null = [System.Threading.Tasks.Task]::WaitAny([System.Threading.Tasks.Task[]]$open, 250)
        }
    }
    $p.WaitForExit()
    $global:LASTEXITCODE = $p.ExitCode
}

$Stages   = New-Object System.Collections.ArrayList
$Unchecked = New-Object System.Collections.ArrayList

function Add-Stage {
    param(
        [string]$Name,
        [string]$Status,
        [double]$Seconds,
        [string]$Detail
    )
    # The stage that met a memory deferral is DEFERRED unless what did run failed: FAIL outranks
    # DEFERRED. Every Godot stage after it is skipped before it starts. A stage whose gaming-mode lock
    # wait deferred the run is named before it reports its skip, and reads DEFERRED.
    if ($Status -eq "SKIP" -and $Name -eq $script:DeferredStage) {
        $Status = "DEFERRED"
        $Detail = $script:Deferred
    } elseif ($script:Deferred -and -not $script:DeferredStage -and $Status -ne "SKIP") {
        $script:DeferredStage = $Name
        if ($Status -ne "FAIL") { $Status = "DEFERRED" }
        $Detail = "$Detail; $script:Deferred"
    }
    $null = $Stages.Add([pscustomobject]@{
        Name    = $Name
        Status  = $Status
        Seconds = $Seconds
        Detail  = $Detail
    })
}

# Something a stage did NOT check, in the words a reader needs to not mistake it for a pass.
function Add-Unchecked {
    param([string]$What)
    $null = $Unchecked.Add($What)
}

function Format-Seconds {
    param([double]$Seconds)
    return $Seconds.ToString("0.0", $Inv)
}

function Write-Stage-Banner {
    param([string]$Text)
    Write-Host ""
    Write-Host "== $Text ==" -ForegroundColor Cyan
}

function Get-StatusColor {
    param([string]$Status)
    if ($Status -eq "PASS") { return "Green" }
    if ($Status -eq "FAIL") { return "Red" }
    if ($Status -eq "TODO")  { return "DarkYellow" }
    if ($Status -eq "REGEN") { return "DarkYellow" }
    return "Yellow"
}

# SHELL-2: a stray Godot from an earlier run poisons the next one's error census and its
# window. Two filters, deliberately: a leftover of THIS script -- this tree's project dir
# AND $Marker, an argument only this script's own launches carry, so one still alive is stuck --
# gets killed; any other Godot on this tree is only reported. A live playtest or another agent's
# session is not ours to kill, and "everything launched against this tree" catches both.
function Stop-StrayGodots {
    param([string]$Marker, [switch]$OwnerScoped)
    $killed = 0
    $mine = @()
    $others = @()
    # Slashes compared as one, so a marker written with Windows separators matches on Linux too.
    $Marker = $Marker -replace '\\', '/'
    $godots = @(Get-GodotProcesses | Where-Object {
        $_.CommandLine -and $_.CommandLine.IndexOf($ProjectDir, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
    })
    foreach ($godot in $godots) {
        if (($godot.CommandLine -replace '\\', '/').IndexOf($Marker, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) {
            $others += $godot
            continue
        }
        # An engine-stage launch names the PowerShell that started it (owner-<pid>, in its
        # --log-file path). A live owner means another RunTests.ps1 is mid-run, whose shards are no
        # more ours to kill than a playtest is; only an orphan is a stray.
        if ($OwnerScoped -and $godot.CommandLine -match 'owner-(\d+)') {
            $owner = [int]$Matches[1]
            $ownerAlive = $false
            if ($owner -ne $PID) {
                try { $ownerAlive = $null -ne (Get-Process -Id $owner -ErrorAction Stop) } catch { $ownerAlive = $false }
            }
            if ($ownerAlive) {
                $others += $godot
                continue
            }
        }
        $mine += $godot
    }
    foreach ($stray in $mine) {
        try {
            Stop-Process -Id $stray.ProcessId -Force -ErrorAction Stop
            $killed++
        } catch {
            Write-Host "  could not kill stray Godot pid $($stray.ProcessId): $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
    Write-Host "stray Godots killed: $killed" -ForegroundColor DarkGray
    foreach ($other in $others) {
        Write-Host "  another Godot is live on this tree, left alone: pid $($other.ProcessId) $($other.CommandLine)" -ForegroundColor Yellow
    }
}

# Each engine shard's --net-port-base. A suite that opens a real socket opens it inside its own
# process's block of $NetPortBlock ports above that base (SuitePorts.cs), so two shards running at
# once never bind one port. A walk past a busy port does not save a shard: the failed bind has
# already printed an engine ERROR line, which fails it. A run first claims a slot, a lock file held
# for the engine stage, so two runs from two worktrees get disjoint blocks as well. Every block
# stands below the shipped pair (47500 game, 47501 LAN), which a game played on this machine holds,
# and below Windows' ephemeral range (49152 up).
$NetPortFirst = 40000
$NetPortBlock = 100
$NetPortSlotShards = 10
$NetPortSlots = 7

# The first free slot, held until its stream is disposed, or $null when every slot is taken. The
# handle, not the file, is the claim: a run that dies releases it with its process.
function Open-NetPortSlot {
    $dir = Join-Path ([System.IO.Path]::GetTempPath()) "csvm-net-ports"
    if (-not (Test-Path $dir)) {
        $null = New-Item -ItemType Directory -Path $dir -Force
    }
    for ($slot = 0; $slot -lt $NetPortSlots; $slot++) {
        try {
            $stream = [System.IO.File]::Open((Join-Path $dir "slot$slot.lock"), 'OpenOrCreate', 'ReadWrite', 'None')
            return [pscustomobject]@{ Slot = $slot; Stream = $stream }
        } catch {
            continue
        }
    }
    return $null
}

# Shard $ShardIndex (1-based) of a run holding $Slot.
function Get-NetPortBase {
    param([int]$Slot, [int]$ShardIndex)
    return $NetPortFirst + (($Slot * $NetPortSlotShards) + ($ShardIndex - 1)) * $NetPortBlock
}

# Folds the shard reports into one engine verdict. Every rule here exists because concurrency can
# manufacture a false pass: a shard exiting 0 without a report ran nothing, two shards claiming
# different CSVM.dll hashes did not measure one build, and shard suite counts that do not add up to
# the selection mean the plan lost or duplicated a suite. Allowlist caps are re-checked against the
# SUMMED counts, because each process only ever sees its own share of an allowed error.
function Merge-EngineShards {
    param([object[]]$Shards, [switch]$CheckShaders)

    $passed = 0; $failed = 0; $skipped = 0; $extraCovered = 0
    $compiled = @{}; $madeBy = @{}
    $problems = @(); $failedRows = @(); $seenNames = @{}
    $unexpected = @(); $overCap = @(); $screenedAll = $true; $anyScreen = $false
    $binaries = @{}; $allowSeen = @{}; $allowMax = @{}; $allowWhy = @{}
    $totals = @{}; $unweighted = @(); $slowest = 0.0; $reports = 0; $portBases = @{}

    foreach ($shard in $Shards) {
        if ($shard.ExitCode -eq 124) {
            $problems += "$($shard.Label): killed, $($shard.Overdue) (exit 124); partial log at $($shard.Log)"
        }
        if (-not (Test-Path $shard.Report)) {
            # A selector term that matched nothing ends the harness before any suite runs, so there
            # is no report to score. Say which term missed rather than only naming the missing file.
            $missed = @()
            if (Test-Path $shard.Log) {
                $missed = @(Get-Content -Path $shard.Log | Where-Object { $_ -match 'selector matched nothing' })
            }
            if ($missed.Count -gt 0 -and $missed[0] -match 'selector matched nothing: ([^;]+)') {
                $problems += "$($shard.Label): selector matched nothing: $($Matches[1].Trim())"
            } elseif ($shard.ExitCode -ne 124) {
                $problems += "$($shard.Label): Godot exited $($shard.ExitCode) with no report at $($shard.Report); log at $($shard.Log)"
            }
            continue
        }
        $json = $null
        try {
            # SHELL-7: .NET's reader, not Get-Content, for a BOM-less UTF-8 file.
            $json = [System.IO.File]::ReadAllText($shard.Report) | ConvertFrom-Json
        } catch {
            $problems += "$($shard.Label): could not read $($shard.Report): $($_.Exception.Message)"
            continue
        }
        $reports++
        $passed  += [int]$json.passed
        $failed  += [int]$json.failed
        $skipped += [int]$json.skipped
        # An extra pass (-RealData's synthetic process) repeats suites the shards also run, so it is
        # held to its own share of the selection, not to the shards' one-run-each partition.
        $extra = [bool]($shard.PSObject.Properties["Extra"] -and $shard.Extra)
        if ($extra) {
            $mine = [int]$json.passed + [int]$json.failed + [int]$json.skipped
            $extraCovered += $mine
            if ($mine -ne [int]$json.shard.renderTotal) {
                $problems += "$($shard.Label): covered $mine suite(s) of its render share's $($json.shard.renderTotal)"
            }
        }
        # A headless process compiles no shader, so every text it made must have been compiled by a
        # windowed one. Synthetic data makes texts the game never does, so its process is not held to it.
        $render = if ($shard.PSObject.Properties["Render"]) { [string]$shard.Render } else { "" }
        foreach ($suite in @($json.suites)) {
            foreach ($text in @($suite.shaderTexts)) {
                if (-not $text) { continue }
                if ($render -eq "windowed") { $compiled[$text] = 1 }
                elseif ($render -like "headless*") { $madeBy[$text] = $suite.name }
            }
        }
        if ($shard.ExitCode -ne 0 -and $shard.ExitCode -ne 1) {
            $problems += "$($shard.Label): Godot exited $($shard.ExitCode) though it wrote a report; log at $($shard.Log)"
        }
        # The editor survives a render instance still alive at exit and reports it on stderr; an
        # exported build crashes on the same teardown, so the line is the export's crash seen early.
        $errPath = "$($shard.Log).err"
        if ((Test-Path $errPath) -and (Select-String -Path $errPath -Pattern 'Pages in use exist at exit' -SimpleMatch -Quiet)) {
            $problems += "$($shard.Label): a render instance was still alive at exit, which crashes an exported build in its teardown; see $errPath"
        }
        $slowest = [math]::Max($slowest, [double]$json.phaseTotals.wallSeconds)
        $binaries[[string]$json.binary.md5] = 1
        $totals[[string][int]$json.shard.selectedTotal] = 1
        # The base the process says it opened its sockets from, against the one it was handed and
        # against every other shard's. Either miss puts two shards' suites on one port.
        $portBase = $json.shard.netPortBase
        if ($null -eq $portBase -or [int]$portBase -ne $shard.NetPortBase) {
            $problems += "$($shard.Label): opened its sockets from net port base '$portBase', not the $($shard.NetPortBase) it was handed"
        } elseif ($portBases.ContainsKey([int]$portBase)) {
            $problems += "$($shard.Label) and $($portBases[[int]$portBase]) shared net port base $portBase"
        } else {
            $portBases[[int]$portBase] = $shard.Label
        }
        foreach ($name in @($json.shard.unweighted)) {
            if ($name) { $unweighted += $name }
        }
        foreach ($suite in @($json.suites)) {
            if (-not $extra -and $seenNames.ContainsKey($suite.name)) {
                $problems += "suite '$($suite.name)' ran in more than one shard"
            }
            if (-not $extra) { $seenNames[$suite.name] = 1 }
            if ($suite.status -eq "fail") {
                $failedRows += [pscustomobject]@{ Index = [int]$suite.index; Name = $suite.name }
            }
        }
        if (-not $json.engineErrors.screened) {
            $screenedAll = $false
        } else {
            $anyScreen = $true
        }
        $unexpected += @($json.engineErrors.unexpected)
        foreach ($a in @($json.engineErrors.allowlist)) {
            $allowSeen[$a.pattern] = [int]$allowSeen[$a.pattern] + [int]$a.seen
            $allowMax[$a.pattern]  = [int]$a.max
            $allowWhy[$a.pattern]  = [string]$a.why
        }
    }

    # Run-wide caps, not per-process ones: N shards each under the cap can still sum past it.
    foreach ($pattern in $allowSeen.Keys) {
        if ($allowSeen[$pattern] -gt $allowMax[$pattern]) {
            $overCap += "$pattern seen $($allowSeen[$pattern])x across the run, allowed $($allowMax[$pattern])x -- $($allowWhy[$pattern])"
        }
    }
    if ($binaries.Keys.Count -gt 1) {
        $problems += "shards report different CSVM.dll hashes ($($binaries.Keys -join ', ')): they did not measure one build (METHOD-6)"
    }
    if ($totals.Keys.Count -gt 1) {
        $problems += "shards disagree on the selection size ($($totals.Keys -join ', '))"
    } elseif ($totals.Keys.Count -eq 1) {
        $expected = [int]@($totals.Keys)[0]
        $covered = $passed + $failed + $skipped - $extraCovered
        if ($covered -ne $expected) {
            $problems += "the shards covered $covered suite(s) of the selection's $expected"
        }
    }
    if ($CheckShaders) {
        $uncovered = @($madeBy.Keys | Where-Object { -not $compiled.ContainsKey($_) })
        foreach ($owner in @($uncovered | ForEach-Object { $madeBy[$_] } | Sort-Object -Unique)) {
            $n = @($uncovered | Where-Object { $madeBy[$_] -eq $owner }).Count
            $problems += "suite '$owner' made $n shader text(s) headless that no windowed process compiled: add it to headlessShaders in analysis\headless-limits.json"
        }
    }
    if ($reports -ne $Shards.Count) {
        $problems += "$($Shards.Count - $reports) of $($Shards.Count) shard(s) wrote no readable report"
    }

    $errorNote = if (-not $anyScreen) { "engine errors UNSCREENED" }
                 elseif (-not $screenedAll) { "engine errors PARTLY UNSCREENED" }
                 elseif ($unexpected.Count -gt 0 -or $overCap.Count -gt 0) { "engine errors UNEXPECTED" }
                 else { "engine errors clean" }
    foreach ($u in $unexpected) { $problems += "engine error: $u" }
    foreach ($o in $overCap) { $problems += "over cap: $o" }

    if ($reports -eq 0) {
        # With nothing to count, the summary row carries the first reason instead -- most often the
        # selector term that matched nothing, which is what a reader needs to see there.
        $detail = if ($problems.Count -gt 0) { ($problems[0] -replace '^engine: ', '') } else { "no shard wrote a report" }
    } else {
        $names = @($failedRows | Sort-Object Index | ForEach-Object { $_.Name })
        $detail = "$passed passed, $failed failed, $skipped skipped; $errorNote"
        if ($names.Count -gt 0) {
            $detail = "$detail [$($names -join ', ')]"
        }
    }
    # No report means no suite ran, whatever the exit code says. Treating that as a pass would let a
    # run that never started read as a green one -- the same trap the SKIP rows exist to avoid.
    $ok = ($reports -gt 0 -and $failed -eq 0 -and $problems.Count -eq 0 -and
           ($Shards | Where-Object { $_.ExitCode -ne 0 }).Count -eq 0)
    return [pscustomobject]@{
        Status = $(if ($ok) { "PASS" } else { "FAIL" })
        Detail = $detail
        Passed = $passed; Failed = $failed; Skipped = $skipped
        ErrorNote = $errorNote
        Problems = @($problems)
        Unweighted = @($unweighted | Sort-Object -Unique)
        SlowestShard = (Format-Seconds $slowest) + "s"
    }
}

# ---- build -------------------------------------------------------------------------------

if ($Quick) {
    Write-Host ""
    Write-Host "== quick: a PARTIAL gate ==" -ForegroundColor Cyan
    Write-Host "  units:  dotnet test --filter `"$UnitFilter`"" -ForegroundColor DarkGray
    Write-Host "  engine: --run-tests=$EngineSelector" -ForegroundColor DarkGray
    Write-Host "  goldens and hitch do not run; the landing gate is the complete .\scripts\RunTests.ps1" -ForegroundColor DarkGray
    Add-Unchecked "-Quick ran two checked-in tiers and is partial by construction: a PASS here is development confidence, and only the complete .\scripts\RunTests.ps1 satisfies the landing rule"
}

Write-Stage-Banner "build"
$watch = [System.Diagnostics.Stopwatch]::StartNew()
# Breakaway while it builds, so only dotnet itself is in the job and every child it starts runs
# outside it: its MSBuild nodes and compiler server are shared with every other build on this
# machine, and the job's close would kill them under a sibling's build.
# Throttled, the build keeps its children in the job instead (a child that breaks away loses the
# job's affinity): its nodes and compiler are its own then, so the close kills nothing shared.
Set-RunJobBreakaway -On (-not $Gaming.Settings)
Invoke-Dotnet -Arguments (@("build", $Sln) + (Get-GamingDotnetArgs $Gaming.Settings -Build))
$buildCode = $LASTEXITCODE
Set-RunJobBreakaway -On $false
$watch.Stop()
if ($buildCode -eq 0) {
    Add-Stage -Name "build" -Status "PASS" -Seconds $watch.Elapsed.TotalSeconds -Detail "dotnet build CSVM.sln"
} else {
    Add-Stage -Name "build" -Status "FAIL" -Seconds $watch.Elapsed.TotalSeconds -Detail "dotnet build exited $buildCode"
}
$buildOk = ($buildCode -eq 0)
if ($buildOk) {
    $script:BuiltDll = Get-Item -LiteralPath $PerfDll -ErrorAction SilentlyContinue
}

# ---- units -------------------------------------------------------------------------------

if (-not $SkipUnits -and $buildOk) { Enter-GamingStage "units" }
if ($SkipUnits) {
    Add-Stage -Name "units" -Status "SKIP" -Seconds 0 -Detail "-SkipUnits"
    Add-Unchecked "the unit tests did not run (-SkipUnits)"
} elseif (-not $buildOk) {
    Add-Stage -Name "units" -Status "SKIP" -Seconds 0 -Detail "build failed"
    Add-Unchecked "the unit tests did not run (the build failed)"
} elseif ($script:Deferred) {
    Add-Stage -Name "units" -Status "SKIP" -Seconds 0 -Detail "not run: the run was deferred in $script:DeferredStage"
} else {
    Write-Stage-Banner "units (dotnet test)"
    $trxDir = Join-Path $ScratchDir "testresults"
    $trx    = Join-Path $trxDir "units.trx"
    if (Test-Path $trx) {
        Remove-Item -Path $trx -Force
    }
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $testArgs = @("test", $Sln, "--no-build", "--nologo")
    if ($UnitFilter) {
        $testArgs += @("--filter", $UnitFilter)
    } elseif (-not $Release) {
        # The landing gate leaves the tests marked [Trait("Tier", "Release")] to -Release.
        $testArgs += @("--filter", "Tier!=Release")
        Add-Unchecked "the release-tier unit tests did not run (-Release runs them)"
    }
    $testArgs += @("--results-directory", $trxDir, "--logger", "trx;LogFileName=units.trx")
    if ($Gaming.Settings) {
        $testArgs += @(Get-GamingDotnetArgs $Gaming.Settings) + @("--", "RunConfiguration.MaxCpuCount=$($Gaming.Settings.dotnetCpus)")
    }
    # The testhosts must stay in the job, so no breakaway here; this run's MSBuild nodes are made
    # private instead, so the job's close cannot kill a node a sibling's build has taken over.
    Invoke-Dotnet -Arguments $testArgs -Environment @{ MSBUILDDISABLENODEREUSE = "1" }
    $unitCode = $LASTEXITCODE
    $watch.Stop()

    # The test host is gone now, so its temp roots (%TEMP%\csvm-tests\run-<pid>-*) delete in
    # place in well under a second. The host's own exit hook only hands them to a detached
    # delete, which is the backstop for a bare `dotnet test`; here the folder is left clean
    # before the next stage starts. A root whose process is still alive belongs to another run.
    $testTemp = Join-Path ([System.IO.Path]::GetTempPath()) "csvm-tests"
    if (Test-Path -LiteralPath $testTemp) {
        foreach ($root in [System.IO.Directory]::EnumerateDirectories($testTemp, 'run-*')) {
            if ((Split-Path $root -Leaf) -notmatch '^run-(\d+)-') { continue }
            $alive = $null
            try { $alive = Get-Process -Id ([int]$Matches[1]) -ErrorAction Stop } catch { $alive = $null }
            if ($alive) { continue }
            try { [System.IO.Directory]::Delete($root, $true) } catch { }
        }
    }

    # Counts come from the TRX, not from the console summary: one is a machine-readable
    # document, the other is localized prose.
    $total = -1; $passed = -1; $failed = -1; $skipped = -1
    if (Test-Path $trx) {
        try {
            [xml]$doc = Get-Content -Path $trx -Raw
            $counters = $doc.TestRun.ResultSummary.Counters
            $total    = [int]$counters.total
            $passed   = [int]$counters.passed
            $failed   = [int]$counters.failed
            $skipped  = $total - [int]$counters.executed
        } catch {
            Write-Host "  could not read $trx : $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
    if ($total -ge 0) {
        $detail = "$passed passed, $failed failed, $skipped skipped of $total"
    } else {
        $detail = "dotnet test exited $unitCode (no TRX written)"
    }
    if ($UnitFilter) {
        $detail = "$detail; filter '$UnitFilter'"
    }
    # A filter that selects nothing is a typo, not a green run: the same rule the engine selector
    # holds to. Zero tests can only mean the filter missed, since an unfiltered run always has some.
    $noUnitMatched = ($total -eq 0)
    if ($noUnitMatched) {
        $detail = "no test matched '$UnitFilter'"
    }
    if ($unitCode -eq 0 -and $failed -le 0 -and -not $noUnitMatched) {
        Add-Stage -Name "units" -Status "PASS" -Seconds $watch.Elapsed.TotalSeconds -Detail $detail
    } else {
        Add-Stage -Name "units" -Status "FAIL" -Seconds $watch.Elapsed.TotalSeconds -Detail $detail
    }
    if ($skipped -gt 0) {
        Add-Unchecked "$skipped unit test(s) SKIPPED, normally for missing extracted game data"
    }
    if ($UnitFilter) {
        Add-Unchecked "the unit tests outside --filter '$UnitFilter' did not run"
    }
}

# ---- engine ------------------------------------------------------------------------------

if (-not $SkipEngine -and $buildOk -and -not $script:Deferred) { Enter-GamingStage "engine" -Heavy:(-not $EngineSelector) }
if ($SkipEngine) {
    Add-Stage -Name "engine" -Status "SKIP" -Seconds 0 -Detail "-SkipEngine"
    Add-Unchecked "the in-engine suites did not run (-SkipEngine)"
} elseif (-not $buildOk) {
    Add-Stage -Name "engine" -Status "SKIP" -Seconds 0 -Detail "build failed"
    Add-Unchecked "the in-engine suites did not run (the build failed)"
} elseif ($script:Deferred) {
    Add-Stage -Name "engine" -Status "SKIP" -Seconds 0 -Detail "not run: the run was deferred in $script:DeferredStage"
} elseif (-not (Test-Path $GodotExe)) {
    Add-Stage -Name "engine" -Status "SKIP" -Seconds 0 -Detail "Godot not found at $GodotExe"
    Add-Unchecked "the in-engine suites did not run: no Godot at $GodotExe (in a worktree, set `$env:CSVM_DATA_ROOT to the primary tree)"
} else {
    Write-Stage-Banner "engine (--run-tests)"
    # SHELL-2, owner-scoped: every launch here carries owner-<pid> in its --log-file path, so a
    # leftover from a dead run is killed while a live sibling run's shards are reported and spared.
    Stop-StrayGodots -Marker "\.scratch\engine\owner-" -OwnerScoped

    # Freeze workaround, as in RunGame.ps1/RunDev.ps1: the bundled SDL hangs the main thread
    # when a >255-button DirectInput device disconnects. Real pads still work via XInput.
    if (-not $env:SDL_JOYSTICK_DIRECTINPUT) {
        $env:SDL_JOYSTICK_DIRECTINPUT = "0"
    }

    # An explicit selection keeps one process per group: the shard grammar divides by measured
    # weight, and a handful of named suites is faster started once than started N times.
    # A missing or unreadable weights file runs nothing alone, as the harness's own reading does.
    $aloneCount = 0
    try {
        $weightsJson = [System.IO.File]::ReadAllText((Join-Path $RepoRoot "analysis\engine-suite-weights.json")) | ConvertFrom-Json
        $aloneCount = @($weightsJson.alone | Where-Object { $_ }).Count
    } catch { }
    $shardPlan = Get-EngineShardPlan -Requested $Shards -Selector $EngineSelector -GamingSettings $Gaming.Settings -AloneCount $aloneCount -RealData:$RealData -Release:$Release
    # The landing gate: the whole catalog less SuiteCatalog.ReleaseTier, with the suites that are
    # windowed for their shader texts alone run headless. -Release and a selection run as named.
    $gateLane = if (-not $EngineSelector -and -not $Release) { "lane:gate" } else { $null }
    $shardCount = $shardPlan.Total
    if ($shardCount -gt $NetPortSlotShards) {
        throw "-Shards $($shardPlan.Shared) plus $($shardCount - $shardPlan.Shared) windowed and synthetic makes $shardCount processes: a run has $NetPortSlotShards disjoint net port blocks, so at most $NetPortSlotShards"
    }

    # Held from before the first launch until every shard has exited. With every slot taken, a
    # slot the pid picks still keeps this run's shards apart, though not off a sibling run's.
    $netSlot = Open-NetPortSlot
    $netSlotNumber = if ($netSlot) { $netSlot.Slot } else { $PID % $NetPortSlots }
    if (-not $netSlot) {
        Write-Host "  every net port slot is held by another run; slot $netSlotNumber is shared, so a network suite may meet a sibling's socket" -ForegroundColor Yellow
    }

    # Per-run launch directory. The owner pid in the path is what makes a stray distinguishable from
    # a sibling's live shard, and it keeps a timed-out shard's evidence from being overwritten.
    $engineRunDir = Join-Path $ScratchDir "engine\owner-$PID"
    if (Test-Path $engineRunDir) {
        Remove-Item -Path $engineRunDir -Recurse -Force
    }
    $null = New-Item -ItemType Directory -Path $engineRunDir -Force

    # Stale outputs go first: a run that dies before writing its report must not be scored
    # from the previous run's numbers.
    $shardRuns = @()
    $k = 0
    foreach ($group in $shardPlan.Groups) {
        for ($i = 1; $i -le $group.Count; $i++) {
            $k++
            # The harness writes its report and its per-suite artifacts beside this log, in a
            # directory named for the render term and shard -- so the launch directory decides both.
            $shardTerm = if ($group.Count -gt 1) { "shard:$i/$($group.Count)" } else { $null }
            $terms  = (@($EngineSelector, $gateLane, "render:$($group.Render)", $shardTerm) | Where-Object { $_ }) -join ","
            $name   = "$($group.Render)-shard${i}of$($group.Count)"
            $report = Join-Path $engineRunDir "$name\test-report.json"
            $log    = Join-Path $engineRunDir "$name.log"
            $label  = if ($group.Synthetic) { "syn" } elseif ($group.Headless) { "h$i" } else { "w$i" }
            foreach ($stale in @($report, $log, "$log.out", "$log.err")) {
                if (Test-Path $stale) {
                    Remove-Item -Path $stale -Force
                }
            }
            $netPortBase = Get-NetPortBase -Slot $netSlotNumber -ShardIndex $k
            $godotArgs = @("--path", $ProjectDir, "--log-file", $log, "res://scenes/Main.tscn", "--",
                           "--run-tests=$terms", "--net-port-base=$netPortBase")
            # One render thread: the dummy renderer's RID owners race under a separate one (#121949 in
            # headless-limits.json), and a headless process draws nothing for the thread to overlap.
            if ($group.Headless) { $godotArgs = @("--headless", "--render-thread", "safe") + $godotArgs }
            if ($group.Synthetic) { $godotArgs += "--synthetic-data" }
            $shardRuns += [pscustomobject]@{
                Index = $k; Label = $label; Terms = $terms; Report = $report; Log = $log
                NetPortBase = $netPortBase; LearnPeak = $shardPlan.Learns[$k - 1]
                Kind = $(if (-not $group.Headless -and $i -gt 1) { "engine-suites" } else { $group.Kind })
                Render = $group.Render; Synthetic = $group.Synthetic; Extra = $group.Extra
                Args = $godotArgs; Launch = $null; ExitCode = -1
            }
        }
    }
    $shardRuns = Get-EngineLaunchOrder -Runs $shardRuns -Selector $EngineSelector
    Write-Host "  $($shardPlan.Windowed) windowed (alone suites included), $($shardPlan.Shared) headless, 1 synthetic$(if ($RealData) { ' (an extra pass: -RealData runs the ci tier in the headless shards)' }), weighted by analysis\engine-suite-weights.json" -ForegroundColor DarkGray
    Write-Host "  net ports: slot $netSlotNumber, bases $(($shardRuns | ForEach-Object { $_.NetPortBase }) -join ', ')" -ForegroundColor DarkGray

    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    # Native calls run non-terminating, here and in the stages below: PowerShell 5.1 wraps their
    # stderr in ErrorRecords once this script's output is redirected, and under "Stop" the first one
    # ends the run mid-stage. They are judged by exit code; cmdlets keep "Stop" elsewhere.
    $ErrorActionPreference = "Continue"
    try {
        # Each shard is admitted by memory on its own and keeps its own watchdog, so one hung shard
        # fails itself and the others still report.
        Invoke-GodotPool -Items $shardRuns -Kind "engine-shard" -MaxConcurrent $shardCount `
                         -TimeoutSec $EngineCeilingTimeoutSec -StallSec $EngineStallTimeoutSec
    } finally {
        if ($netSlot) {
            $netSlot.Stream.Dispose()
        }
    }
    $ErrorActionPreference = "Stop"
    $watch.Stop()

    # The non-console binary's stdout is redirected away from the terminal, so the suite table that
    # used to appear live is replayed from the log. Only the harness's own lines -- the per-suite
    # verdicts and the summary block -- not the whole world-build chatter, which stays in the log
    # for a post-mortem.
    foreach ($shard in $shardRuns) {
        if (-not (Test-Path $shard.Log)) {
            continue
        }
        $prefix = "  $($shard.Label) "
        foreach ($line in (Get-Content -Path $shard.Log)) {
            if ($line -match '^\s*\[test\]|^\s*(PASS|FAIL|SKIP)\s') {
                Write-Host "$prefix$line"
            }
        }
    }

    # After a deferral the shards that ran are still merged and judged, so a deferral never hides
    # a failure; only their partial coverage of the selection is not one.
    $ranShards = @($shardRuns | Where-Object { $_.Launch -and $_.ExitCode -ne $MemTripwireExitCode })
    if ($script:Deferred -and $ranShards.Count -eq 0) {
        Add-Stage -Name "engine" -Status "DEFERRED" -Seconds $watch.Elapsed.TotalSeconds -Detail "no shard ran"
    } else {
        $judged = if ($script:Deferred) { $ranShards } else { $shardRuns }
        # Only -Release holds every windowed suite, so only it can show a text went uncompiled.
        $merged = Merge-EngineShards -Shards $judged -CheckShaders:($Release -and -not $EngineSelector -and -not $script:Deferred)
        if ($gateLane) {
            Add-Unchecked "the release tier's in-engine suites did not run, and no windowed process compiled the headless shards' shader texts (-Release does both)"
        }
        $status = $merged.Status
        $problems = @($merged.Problems)
        $detail = $merged.Detail
        if ($script:Deferred) {
            $problems = @($problems | Where-Object { $_ -notmatch '^the shards covered ' })
            $status = if ($merged.Failed -gt 0 -or $problems.Count -gt 0) { "FAIL" } else { "DEFERRED" }
            $detail = "$detail; $($ranShards.Count) of $shardCount shard(s) ran"
        }
        if ($EngineSelector) {
            $detail = "$detail; selector '$EngineSelector'"
        }
        $detail = "$detail; $($shardPlan.Windowed) windowed + $($shardPlan.Shared) headless + 1 synthetic, slowest $($merged.SlowestShard)"
        Add-Stage -Name "engine" -Status $status -Seconds $watch.Elapsed.TotalSeconds -Detail $detail
        foreach ($problem in $problems) {
            Write-Host "  !! $problem" -ForegroundColor Red
        }
        if ($merged.Skipped -gt 0) {
            Add-Unchecked "$($merged.Skipped) in-engine suite(s) SKIPPED, normally for missing extracted game data"
        }
        if ($EngineSelector) {
            Add-Unchecked "the in-engine suites outside the selector '$EngineSelector' did not run"
        }
        if ($merged.ErrorNote -eq "engine errors UNSCREENED") {
            Add-Unchecked "native engine ERROR lines were not screened (no readable engine log)"
        }
        if ($merged.Unweighted.Count -gt 0) {
            Add-Unchecked "$($merged.Unweighted.Count) suite(s) carry no measured weight and were balanced at the file's default: $($merged.Unweighted -join ', ') -- regenerate analysis\engine-suite-weights.json"
        }
    }
}

# ---- goldens -----------------------------------------------------------------------------

$GoldenManifest = Join-Path $RepoRoot "analysis\goldens\manifest.json"
$GoldenDir      = Join-Path $GoldenRoot "goldens"
$GoldenFailuresDir = Join-Path $GoldenRoot "goldens-failures"

function ConvertTo-JsonString {
    param([string]$Text)
    $sb = New-Object System.Text.StringBuilder
    $null = $sb.Append('"')
    foreach ($c in $Text.ToCharArray()) {
        switch ($c) {
            '"'  { $null = $sb.Append('\"') }
            '\'  { $null = $sb.Append('\\') }
            "`n" { $null = $sb.Append('\n') }
            "`r" { $null = $sb.Append('\r') }
            "`t" { $null = $sb.Append('\t') }
            default {
                if ([int]$c -lt 0x20) {
                    $null = $sb.Append(('\u{0:x4}' -f [int]$c))
                } else {
                    $null = $sb.Append($c)
                }
            }
        }
    }
    return $sb.Append('"').ToString()
}

# Re-emits the manifest in its one canonical shape. Every field is written from the parsed
# document, so a regeneration diff shows the hash lines and nothing else -- which is the whole
# reason regeneration is a deliberate switch: the diff IS the review.
function Write-GoldenManifest {
    param($Doc, [string]$Path)
    $lines = New-Object System.Collections.ArrayList
    $null = $lines.Add("{")
    $null = $lines.Add("  ""schema"": $([int]$Doc.schema),")
    $null = $lines.Add("  ""regenerate"": $(ConvertTo-JsonString $Doc.regenerate),")
    $null = $lines.Add("  ""readme"": $(ConvertTo-JsonString $Doc.readme),")
    $null = $lines.Add("  ""size"": $(ConvertTo-JsonString $Doc.size),")
    $null = $lines.Add("  ""gpu"": $(ConvertTo-JsonString $Doc.gpu),")
    $null = $lines.Add("  ""notes"": [")
    $notes = @($Doc.notes)
    for ($i = 0; $i -lt $notes.Count; $i++) {
        $comma = if ($i -eq $notes.Count - 1) { "" } else { "," }
        $null = $lines.Add("    $(ConvertTo-JsonString $notes[$i])$comma")
    }
    $null = $lines.Add("  ],")
    $null = $lines.Add("  ""shots"": [")
    $shots = @($Doc.shots)
    for ($i = 0; $i -lt $shots.Count; $i++) {
        $s = $shots[$i]
        $argJson = @($s.args | ForEach-Object { ConvertTo-JsonString $_ })
        $null = $lines.Add("    {")
        $null = $lines.Add("      ""name"": $(ConvertTo-JsonString $s.name),")
        $null = $lines.Add("      ""frame"": $([int]$s.frame),")
        $null = $lines.Add("      ""hash"": $(ConvertTo-JsonString $s.hash),")
        $null = $lines.Add("      ""exercises"": $(ConvertTo-JsonString $s.exercises),")
        if ($s.release) { $null = $lines.Add("      ""release"": true,") }
        $null = $lines.Add("      ""args"": [$($argJson -join ', ')]")
        $null = $lines.Add($(if ($i -eq $shots.Count - 1) { "    }" } else { "    }," }))
    }
    $null = $lines.Add("  ]")
    $null = $lines.Add("}")
    # UTF-8 without BOM, LF-terminated: this file is reviewed as a diff, so its bytes must not
    # move for reasons nobody asked for.
    $text = ($lines -join "`n") + "`n"
    [System.IO.File]::WriteAllText($Path, $text, (New-Object System.Text.UTF8Encoding($false)))
}

# The last non-empty line of a log -- often the only clue a silent death leaves (BL-039).
function Get-LastLogLine {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        return ""
    }
    $lines = @(Get-Content -Path $Path | Where-Object { $_.Trim().Length -gt 0 })
    if ($lines.Count -eq 0) {
        return ""
    }
    return $lines[$lines.Count - 1]
}

# Copies one attempt's full evidence (.log/.log.out/.log.err, and the PNG if one exists) into a
# dated failure folder, keyed by shot name and attempt number, so it survives both the next shot
# in this same loop and the next `RunTests.ps1` run -- both of which reuse $GoldenDir and would
# otherwise silently overwrite it. BL-039: an unreproduced silent exit-1 left nothing behind
# specifically because nothing preserved the one run that saw it.
function Save-GoldenFailureEvidence {
    param([string]$FailureDir, [string]$ShotName, [int]$Attempt, [string]$ShotLog, [string]$Png)
    $null = New-Item -ItemType Directory -Path $FailureDir -Force
    $prefix = Join-Path $FailureDir "$ShotName.attempt$Attempt"
    foreach ($pair in @(@($ShotLog, "$prefix.log"), @("$ShotLog.out", "$prefix.log.out"),
                        @("$ShotLog.err", "$prefix.log.err"), @($Png, "$prefix.png"))) {
        if (Test-Path $pair[0]) {
            Copy-Item -Path $pair[0] -Destination $pair[1] -Force
        }
    }
}

if (-not $SkipGoldensNow -and $buildOk -and -not $script:Deferred) { Enter-GamingStage "goldens" -Heavy }
if ($SkipGoldensNow) {
    $why = if ($SkipGoldens) { "-SkipGoldens" } else { "-Quick" }
    Add-Stage -Name "goldens" -Status "SKIP" -Seconds 0 -Detail $why
    Add-Unchecked "the golden-image shots did not run ($why): pixel regressions are not caught by this run"
} elseif (-not $buildOk) {
    Add-Stage -Name "goldens" -Status "SKIP" -Seconds 0 -Detail "build failed"
    Add-Unchecked "the golden-image shots did not run (the build failed)"
} elseif ($script:Deferred) {
    Add-Stage -Name "goldens" -Status "SKIP" -Seconds 0 -Detail "not run: the run was deferred in $script:DeferredStage"
} elseif (-not (Test-Path $GodotExe)) {
    Add-Stage -Name "goldens" -Status "SKIP" -Seconds 0 -Detail "Godot not found at $GodotExe"
    Add-Unchecked "the golden-image shots did not run: no Godot at $GodotExe"
} elseif (-not (Test-Path $GoldenManifest)) {
    Add-Stage -Name "goldens" -Status "SKIP" -Seconds 0 -Detail "no manifest at $GoldenManifest"
    Add-Unchecked "the golden-image shots did not run: no manifest at $GoldenManifest"
} else {
    $goldenWorkerCount = [Math]::Max(1, $GoldenWorkers)
    if ($Gaming.Settings) { $goldenWorkerCount = [Math]::Min($goldenWorkerCount, $Gaming.Settings.goldenWorkers) }
    Write-Stage-Banner $(if ($RegenGoldens) { "goldens (regenerating)" } else { "goldens" })
    # Every launch here carries the golden output path, an argument nothing but this stage passes,
    # so the kill cannot reach a live playtest or a hand-run capture.
    Stop-StrayGodots -Marker ($GoldenDir + [System.IO.Path]::DirectorySeparatorChar)
    if (-not $env:SDL_JOYSTICK_DIRECTINPUT) {
        $env:SDL_JOYSTICK_DIRECTINPUT = "0"
    }
    if (-not (Test-Path $GoldenDir)) {
        $null = New-Item -ItemType Directory -Path $GoldenDir
    }
    if ($goldenWorkerCount -gt 1) {
        Write-Host "  $goldenWorkerCount workers" -ForegroundColor DarkGray
    }

    # .NET's reader, not Get-Content: PS 5.1 decodes a BOM-less file as the system ANSI codepage,
    # which turns every em-dash in the manifest's prose into mojibake the moment it is written back.
    $manifest = [System.IO.File]::ReadAllText($GoldenManifest) | ConvertFrom-Json
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $moved      = @()      # shots whose hash differs from the manifest
    $broken     = @()      # shots that did not render, or rendered the wrong frame/size
    $retried    = @()      # shots that died silently and were re-run once with --verbose
    $recheck    = @()      # moved Enhanced shots owed their one re-render
    $flakes     = @()      # moved Enhanced shots whose re-render landed on the pin
    $reds       = @()      # moved Faithful shots, for the goldens ledger
    $adapters   = @{}
    # Lazily created: most runs never touch it, and BL-039's whole point is that a silent
    # exit-1 must leave something behind instead of being overwritten by the next shot or run.
    $failureRoot  = $null
    $failureStamp = Get-Date -Format "yyyyMMdd-HHmmss"

    # One process, one log, one .out/.err and one PNG per shot, whatever $goldenWorkerCount is --
    # concurrency only changes how many of these launch at once, never their identity.
    function Get-GoldenShotArguments {
        param($State, [bool]$Verbose)
        $shotArgs = @($State.Shot.args) + @("--frames=$([int]$State.Shot.frame)", "--screenshot=$($State.Png)")
        $godotArgs = @("--path", $ProjectDir, "--log-file", $State.Log)
        if ($Verbose) {
            # Godot's own engine flag, so it must sit before the "--" that hands the rest to the
            # game's arg parser -- inside $shotArgs it would just be an unread user arg.
            $godotArgs += "--verbose"
        }
        return ($godotArgs + @("res://scenes/Main.tscn", "--") + $shotArgs)
    }

    # Reads one attempt's outcome off its own log/PNG (SHOT-10: --screenshot exits 0 even when the
    # save fails, so the file's existence is the only proof it wrote anything) and files BL-039/
    # BL-320 evidence exactly as the serial path always has. Mutates $script:failureRoot because
    # this function is called from both the batch loop and the serial retry loop below, and the
    # evidence folder must be the same one either way.
    function Resolve-GoldenAttempt {
        param($State)
        # BL-320: a timeout is deterministic, not the transient silent-exit-1 BL-039 guards
        # against -- retrying a hung shot with --verbose just doubles its wall-clock. Preserve the
        # evidence and let the no-PNG block in the final pass report it once.
        if ($State.ShotCode -eq 124) {
            if ($script:failureRoot -eq $null) {
                $script:failureRoot = Join-Path $GoldenFailuresDir $failureStamp
            }
            Save-GoldenFailureEvidence -FailureDir $script:failureRoot -ShotName $State.Shot.name `
                -Attempt $State.Attempt -ShotLog $State.Log -Png $State.Png
            $State.TimedOut = $true
            return
        }
        $hasPng = Test-Path $State.Png
        $hash = ""; $size = ""; $gpu = ""; $frame = -1; $clock = ""
        if ($hasPng -and (Test-Path $State.Log)) {
            foreach ($line in (Get-Content -Path $State.Log)) {
                if ($line -match 'shot pixmd5=(\w+) size=(\S+) gpu=(.*)$') {
                    $hash = $Matches[1]; $size = $Matches[2]; $gpu = $Matches[3].Trim()
                }
                # The capture's own answer to which frame it landed on, and to what counted it: a
                # session's sim clock, or the rendered frames a screen with no session waited. The
                # leading \s keeps this off the sim_frame= field later in the same line.
                if ($line -match 'screenshot saved: .*\sframe=(\d+) clock=(\w+)') {
                    $frame = [int]$Matches[1]; $clock = $Matches[2]
                }
            }
        }
        $State.Hash = $hash; $State.Size = $size; $State.Gpu = $gpu; $State.Frame = $frame; $State.Clock = $clock

        # BL-039: a golden shot exiting nonzero with no PNG at all, silently, is the unreproduced
        # symptom this item exists for -- not the instant concurrent-run collision (LOG-13,
        # ~0.9s), which this loop's own Stop-StrayGodots already guards against. One retry with
        # the engine's own --verbose before giving up, and every attempt's evidence is preserved.
        $silentDeath = ((-not $hasPng) -and $State.ShotCode -ne 0)
        if ($silentDeath) {
            if ($script:failureRoot -eq $null) {
                $script:failureRoot = Join-Path $GoldenFailuresDir $failureStamp
            }
            Save-GoldenFailureEvidence -FailureDir $script:failureRoot -ShotName $State.Shot.name `
                -Attempt $State.Attempt -ShotLog $State.Log -Png $State.Png
            $lastLine = Get-LastLogLine -Path $State.Log
            Add-Content -Path (Join-Path $script:failureRoot "report.txt") -Value (
                "$($State.Shot.name) attempt $($State.Attempt) : exit=$($State.ShotCode) png=$hasPng " +
                "last-log-line: $lastLine")
            if ($State.Attempt -eq 1) {
                $State.NeedsRetry = $true
            }
        }
    }

    # A shot's files from an earlier launch, which a launch that writes nothing would be read as.
    function Remove-GoldenShotFiles {
        param($State)
        foreach ($stale in @($State.Png, $State.Log, "$($State.Log).out", "$($State.Log).err")) {
            if (Test-Path $stale) {
                Remove-Item -Path $stale -Force
            }
        }
    }

    $states = @()
    $releaseOnly = @(@($manifest.shots) | Where-Object { $_.release -and -not $Release }).Count
    foreach ($shot in @($manifest.shots)) {
        if ($shot.release -and -not $Release) { continue }
        $state = [pscustomobject]@{
            Shot = $shot; Png = (Join-Path $GoldenDir "$($shot.name).png"); Log = (Join-Path $GoldenDir "$($shot.name).log")
            Attempt = 1; ShotCode = -1; Launch = $null; NeedsRetry = $false; TimedOut = $false
            Label = $shot.name; Args = $null; ExitCode = -1
            # An Enhanced shot holds about twice a Faithful one, so one kind would admit fewer of both.
            Kind = $(if (@($shot.args) -contains "--graphics=enhanced") { "capture-enhanced" } else { "golden-shot" })
            Hash = ""; Size = ""; Gpu = ""; Frame = -1; Clock = ""; FirstHash = ""; FirstAttempt = 0
        }
        Remove-GoldenShotFiles -State $state
        $states += $state
    }
    # First pass: every shot's attempt 1 in registry order, at most $goldenWorkerCount in flight,
    # each admitted by memory on its own. At 1 this is the serial loop, one launch, one wait, repeat.
    # Each shot keeps its own per-launch watchdog, so one hung shot fails only itself.
    foreach ($state in $states) {
        $state.Args = Get-GoldenShotArguments -State $state -Verbose $false

    }
    $ErrorActionPreference = "Continue"
    Invoke-GodotPool -Items $states -Kind "golden-shot" -MaxConcurrent $goldenWorkerCount -TimeoutSec $GoldenTimeoutSec
    $ErrorActionPreference = "Stop"
    # A shot the ledger never started, or the engine refused below the floor, took no picture and
    # is neither a pass nor a break; the deferral itself is reported once by the stage row.
    $unrun = @($states | Where-Object { -not $_.Launch -or $_.ExitCode -eq $MemTripwireExitCode })
    foreach ($state in $states) {
        $state.ShotCode = $state.ExitCode
        if ($unrun -notcontains $state) {
            Resolve-GoldenAttempt -State $state
        }
    }

    # Second pass: the silent-death retry, serially and with --verbose, exactly as the plan
    # requires -- a batch's worth of concurrent launches is not where a flaky retry should run.
    foreach ($state in ($states | Where-Object { $_.NeedsRetry -and -not $script:Deferred })) {
        $retried += $state.Shot.name
        Write-Host "  RETRY $($state.Shot.name): exited $($state.ShotCode) with no PNG -- re-running with --verbose" -ForegroundColor DarkYellow
        $state.Attempt = 2
        $ErrorActionPreference = "Continue"
        $state.ShotCode = Invoke-Godot (Get-GoldenShotArguments -State $state -Verbose $true) -TimeoutSec $GoldenTimeoutSec -Kind "golden-shot"
        $ErrorActionPreference = "Stop"
        Resolve-GoldenAttempt -State $state
    }
    # A deferral skips the retry, so a shot still owed one is unrun, not broken.
    if ($script:Deferred) {
        $unrun += @($states | Where-Object { $_.NeedsRetry -and $_.Attempt -lt 2 })
    }

    # Final classification, identical to the serial path's own per-shot checks.
    foreach ($state in $states) {
        $shot = $state.Shot
        if ($unrun -contains $state) {
            continue
        }
        if (-not (Test-Path $state.Png)) {
            if ($state.TimedOut) {
                $detail = "$($shot.name): timed out after ${GoldenTimeoutSec}s (Godot exited 124) -- see $($state.Log)"
            } else {
                $detail = "$($shot.name): no PNG written (Godot exited $($state.ShotCode)) -- see $($state.Log)"
            }
            if ($failureRoot) { $detail = "$detail; evidence preserved in $failureRoot" }
            $broken += $detail
            Write-Host "  FAIL $($shot.name): no PNG at $($state.Png)" -ForegroundColor Red
            continue
        }
        if ($state.Hash.Length -eq 0) {
            $broken += "$($shot.name): no 'shot pixmd5=' line -- see $($state.Log)"
            Write-Host "  FAIL $($shot.name): the run printed no pixel hash" -ForegroundColor Red
            continue
        }
        $adapters[$state.Gpu] = 1
        # A shot that photographed a different frame is a clock regression, not a pixel one, and
        # reads as neither if it is folded into the hash compare. Which counter names the frame is
        # the capture's own answer and never this loop's: a session reports its sim clock, a screen
        # with no session the rendered frames it waited, and both are compared the same way against
        # the one number the manifest carries.
        if ($state.Frame -ne [int]$shot.frame) {
            $counter = if ($state.Clock) { "$($state.Clock) clock" } else { "no frame line" }
            $broken += "$($shot.name): captured frame=$($state.Frame) on the $counter, manifest says $([int]$shot.frame)"
            Write-Host "  FAIL $($shot.name): frame=$($state.Frame) ($counter), expected $([int]$shot.frame)" -ForegroundColor Red
            continue
        }
        if ($state.Size -ne $manifest.size) {
            $broken += "$($shot.name): rendered $($state.Size), manifest hashes are $($manifest.size)"
            Write-Host "  FAIL $($shot.name): rendered $($state.Size), expected $($manifest.size)" -ForegroundColor Red
            continue
        }
        $verdict = Get-GoldenVerdict -Shot $shot -Hash $state.Hash -Regen:$RegenGoldens
        if ($verdict -eq "ok") {
            Write-Host "  ok   $($shot.name)  $($state.Hash)" -ForegroundColor DarkGray
        } else {
            if (-not $RegenGoldens) {
                # The next run deletes this image at its start, and an unexplained move is only
                # judged by diffing the moved frame against the pinned one.
                if ($failureRoot -eq $null) {
                    $failureRoot = Join-Path $GoldenFailuresDir $failureStamp
                }
                Save-GoldenFailureEvidence -FailureDir $failureRoot -ShotName $shot.name `
                    -Attempt $state.Attempt -ShotLog $state.Log -Png $state.Png
            }
            if ($verdict -eq "recheck") {
                $state.FirstHash = $state.Hash
                $state.FirstAttempt = $state.Attempt
                $recheck += $state
                Write-Host "  MOVED $($shot.name): $($shot.hash) -> $($state.Hash), re-rendered once after the batch" -ForegroundColor DarkYellow
                continue
            }
            $moved += "$($shot.name) $($shot.hash) -> $($state.Hash) ($($state.Png))"
            if (-not $RegenGoldens) { $reds += [pscustomobject]@{ Shot = $shot.name; Pin = $shot.hash; Hash = $state.Hash } }
            $color = if ($RegenGoldens) { "DarkYellow" } else { "Red" }
            Write-Host "  MOVED $($shot.name): $($shot.hash) -> $($state.Hash)" -ForegroundColor $color
            Write-Host "        actual image: $($state.Png)" -ForegroundColor $color
        }
        $shot.hash = $state.Hash
    }

    # Third pass: each moved Enhanced shot's one re-render, serially after the batch, as the
    # silent-death retry runs. What else held the machine is read here, once, since the runner has
    # no census from the moved attempt's moment: gaming mode names the user's own game, the ledger
    # other trees' scripted Godots, and nvidia-smi, where it is on PATH, any other application.
    # A run's local golden output can go with its worktree; the goldens ledger
    # (GoldenLedgerCore.ps1) keeps the history and never decides the stage. Every stage that judged shots outside a regeneration
    # writes its run line, so clean runs are counted; nvidia-smi's table, the bulk of a line, is read
    # only when a move is recorded.
    $ledgerCensus = $null
    if (-not $RegenGoldens) {
        # Under "Stop", git's stderr outside a repo, or no git at all, would end the run here.
        $ErrorActionPreference = "Continue"
        $ledgerCommit = [string](& git -C $RepoRoot rev-parse HEAD 2>$null | Select-Object -First 1)
        $ErrorActionPreference = "Stop"
        $ledgerCensus = [ordered]@{
            kind = "run"; run = [guid]::NewGuid().ToString("N").Substring(0, 12); time = (Get-Date -Format s)
            tree = $RepoRoot; commit = $ledgerCommit; judged = $states.Count - $unrun.Count
            broken = $broken.Count; gaming = ""; memory = @(); godots = @(); gpu = @()
        }
        try {
            $ledgerCensus.gaming = Format-GamingSummary $Gaming
            $ledgerCensus.memory = @(Format-MemLedger)
            $ledgerCensus.godots = @(Get-CsvmGodots | ForEach-Object { "scripted CSVM Godot: pid $($_.Pid) $($_.Kind) $($_.Worktree)" })
        } catch {
            Write-Host "  WARN goldens ledger: this run's census is incomplete: $($_.Exception.Message)" -ForegroundColor Yellow
        }
        $smi = Get-Command nvidia-smi -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($smi -and ($recheck.Count + $reds.Count) -gt 0) {
            try {
                $psi = New-Object System.Diagnostics.ProcessStartInfo $smi.Source
                $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.CreateNoWindow = $true
                $smiProc = [System.Diagnostics.Process]::Start($psi)
                $smiOut = $smiProc.StandardOutput.ReadToEndAsync()
                if ($smiProc.WaitForExit(10000)) {
                    $ledgerCensus.gpu = @($smiOut.Result -split "`r?`n" | Where-Object { $_.Trim() })
                } else {
                    $smiProc.Kill()
                }
            } catch { }
        }
        Save-GoldenLedgerEntry $ledgerCensus "this run's census"
        # A Faithful shot is never re-rendered, so its move is red at once and has no diff.
        foreach ($red in $reds) {
            Save-GoldenLedgerEntry (New-GoldenLedgerShot -Run $ledgerCensus -Shot $red.Shot -Verdict "red" -Pin $red.Pin `
                -FirstHash $red.Hash -Diff "not re-rendered: a Faithful shot" -Failures $failureRoot) $red.Shot
        }
    }
    if ($recheck.Count -gt 0 -and -not $script:Deferred) {
        Add-Content -Path (Join-Path $failureRoot "report.txt") -Value (
            @("machine after the batch, $($ledgerCensus.time), $($ledgerCensus.gaming)") + $ledgerCensus.memory + $ledgerCensus.godots + $ledgerCensus.gpu)
    }
    $deferredMoves = @()
    foreach ($state in $recheck) {
        $shot = $state.Shot
        $first = "attempt $($state.FirstAttempt) $($state.FirstHash)"
        if (-not $script:Deferred) {
            # The moved attempt's files are copied out already.
            Remove-GoldenShotFiles -State $state
            $state.Hash = ""
            $state.Attempt++
            $ErrorActionPreference = "Continue"
            $state.ShotCode = Invoke-Godot (Get-GoldenShotArguments -State $state -Verbose $false) -TimeoutSec $GoldenTimeoutSec -Kind "golden-shot"
            $ErrorActionPreference = "Stop"
        }
        # A deferral skips or stops the re-render, so the shot is unrun, not moved, and its move
        # is named in the stage row rather than lost.
        if ($script:Deferred) {
            $unrun += $state
            $deferredMoves += $shot.name
            Add-Content -Path (Join-Path $failureRoot "report.txt") -Value (
                "$($shot.name): pin $($shot.hash), $first, not re-rendered: the run was deferred")
            Save-GoldenLedgerEntry (New-GoldenLedgerShot -Run $ledgerCensus -Shot $shot.name -Verdict "deferred" -Pin $shot.hash `
                -FirstHash $state.FirstHash -Diff "not re-rendered: the run was deferred" -Failures $failureRoot) $shot.name
            continue
        }
        Resolve-GoldenAttempt -State $state
        Save-GoldenFailureEvidence -FailureDir $failureRoot -ShotName $shot.name `
            -Attempt $state.Attempt -ShotLog $state.Log -Png $state.Png
        $verdict = Get-GoldenVerdict -Shot $shot -Hash $state.FirstHash -RetryHash $state.Hash
        $firstPng = Join-Path $failureRoot "$($shot.name).attempt$($state.FirstAttempt).png"
        $diff = if (Test-Path $state.Png) { Get-GoldenFrameDiff $firstPng $state.Png } else { "the re-render wrote no PNG" }
        $retryText = if ($state.Hash) { $state.Hash } else { "no hash" }
        Add-Content -Path (Join-Path $failureRoot "report.txt") -Value (
            "$($shot.name): pin $($shot.hash), $first, re-render (attempt $($state.Attempt)) $retryText, " +
            "$($verdict.ToUpper()); attempt $($state.FirstAttempt) against the re-render: $diff")
        # A re-render that timed out or printed no hash says nothing about the pixels, so the
        # ledger keeps it apart from a move that stayed.
        $ledgerVerdict = if ($verdict -eq "moved" -and -not $state.Hash) { "unrendered" } else { $verdict }
        Save-GoldenLedgerEntry (New-GoldenLedgerShot -Run $ledgerCensus -Shot $shot.name -Verdict $ledgerVerdict -Pin $shot.hash `
            -FirstHash $state.FirstHash -Rerender $state.Hash -Diff $diff -Failures $failureRoot) $shot.name
        if ($verdict -eq "flake") {
            $flakes += $shot.name
            Write-Host "  FLAKE $($shot.name): $($shot.hash) -> $($state.FirstHash), the re-render is on its pin; $diff" -ForegroundColor Yellow
        } else {
            $moved += "$($shot.name) $($shot.hash) -> $($state.FirstHash), re-render $retryText ($($state.Png))"
            Write-Host "  MOVED $($shot.name): $($shot.hash) -> $($state.FirstHash), re-render $retryText; $diff" -ForegroundColor Red
            Write-Host "        actual image: $($state.Png)" -ForegroundColor Red
        }
    }
    $deferredText = if ($deferredMoves.Count -gt 0) { "; moved, not re-rendered before the deferral [$($deferredMoves -join ', ')], kept in $failureRoot" } else { "" }
    $watch.Stop()
    if ($retried.Count -gt 0) {
        Add-Unchecked "$($retried.Count) golden shot(s) died silently on the first attempt and were retried with --verbose: $($retried -join ', ') -- evidence preserved in $failureRoot"
    }

    # The one legitimate reason for every hash to move at once. Printed whether or not anything
    # failed, because "the adapter also changed" is the difference between regenerate and
    # stop-the-line.
    $liveGpu = @($adapters.Keys) -join " + "
    if ($liveGpu -and $liveGpu -ne $manifest.gpu) {
        Write-Host "  GPU CHANGED: manifest '$($manifest.gpu)', this run '$liveGpu'" -ForegroundColor Yellow
        Write-Host "        a driver or card change legitimately moves every hash -- regenerate and say so in the commit" -ForegroundColor Yellow
        $manifest.gpu = $liveGpu
    }

    $shotCount = $states.Count
    $releaseText = if ($releaseOnly -gt 0) { "; $releaseOnly release-only shot(s) not run (-Release runs them)" } else { "" }
    if ($RegenGoldens) {
        Write-GoldenManifest -Doc $manifest -Path $GoldenManifest
        $detail = "regenerated $shotCount shot(s), $($moved.Count) hash(es) changed -> $GoldenManifest$releaseText"
        if ($broken.Count -gt 0) {
            Add-Stage -Name "goldens" -Status "FAIL" -Seconds $watch.Elapsed.TotalSeconds -Detail "$detail; $($broken.Count) shot(s) did not render"
            foreach ($b in $broken) {
                Write-Host "  !! $b" -ForegroundColor Red
            }
        } else {
            Add-Stage -Name "goldens" -Status "REGEN" -Seconds $watch.Elapsed.TotalSeconds -Detail $detail
        }
        Add-Unchecked "goldens were REGENERATED, not checked -- review the manifest diff and name the moved shots in the commit"
    } elseif ($moved.Count -eq 0 -and $broken.Count -eq 0) {
        $passDetail = "$shotCount shot(s) hash-identical; gpu $liveGpu"
        if ($unrun.Count -gt 0) { $passDetail = "$($shotCount - $unrun.Count) of $shotCount shot(s) hash-identical, $($unrun.Count) not run; gpu $liveGpu" }
        if ($goldenWorkerCount -gt 1) { $passDetail = "$passDetail; $goldenWorkerCount workers" }
        $passDetail = "$passDetail$deferredText$releaseText"
        if ($flakes.Count -gt 0) {
            Add-Stage -Name "goldens" -Status "FLAKE" -Seconds $watch.Elapsed.TotalSeconds `
                -Detail "$passDetail; $($flakes.Count) moved and came back on the pin at one re-render [$($flakes -join ', ')], kept in $failureRoot"
        } else {
            Add-Stage -Name "goldens" -Status "PASS" -Seconds $watch.Elapsed.TotalSeconds -Detail $passDetail
        }
    } else {
        $names = @($moved | ForEach-Object { ($_ -split ' ')[0] }) + @($broken | ForEach-Object { ($_ -split ':')[0] })
        $flakeText = if ($flakes.Count -gt 0) { ", $($flakes.Count) flake(s) [$($flakes -join ', ')]" } else { "" }
        Add-Stage -Name "goldens" -Status "FAIL" -Seconds $watch.Elapsed.TotalSeconds `
            -Detail "$($moved.Count) moved, $($broken.Count) broken of $shotCount [$($names -join ', ')]$flakeText$deferredText; actual images in $GoldenDir$(if ($failureRoot) { ", kept in $failureRoot" })"
        foreach ($m in $moved) {
            Write-Host "  !! moved: $m" -ForegroundColor Red
        }
        foreach ($b in $broken) {
            Write-Host "  !! $b" -ForegroundColor Red
        }
    }
}

# ---- perf --------------------------------------------------------------------------------

$PerfManifest = Join-Path $RepoRoot "analysis\perf\scenarios.json"
$PerfDir      = Join-Path $ScratchDir "perf"
$PerfHistory  = Join-Path $RepoRoot "perf-history.jsonl"

function Get-Median {
    param([double[]]$Values)
    if ($Values.Count -eq 0) {
        return [double]::NaN
    }
    $sorted = @($Values | Sort-Object)
    $mid = [int][math]::Floor($sorted.Count / 2)
    if (($sorted.Count % 2) -eq 1) {
        return [double]$sorted[$mid]
    }
    return ([double]$sorted[$mid - 1] + [double]$sorted[$mid]) / 2.0
}

# Every key=value on a [perf] line whose value parses as a number, in the order the line wrote
# them. Non-numeric fields (mode=fly, chapter=C1) are identity, not measurement, and are dropped.
function Read-PerfLine {
    param([string]$Line)
    $out = New-Object System.Collections.Specialized.OrderedDictionary
    foreach ($m in [regex]::Matches($Line, '([A-Za-z_][A-Za-z0-9_]*)=([^\s]+)')) {
        $d = 0.0
        if ([double]::TryParse($m.Groups[2].Value, [System.Globalization.NumberStyles]::Float, $Inv, [ref]$d)) {
            $out[$m.Groups[1].Value] = $d
        }
    }
    return $out
}

function Format-PerfNumber {
    param([double]$Value)
    return $Value.ToString("0.####", $Inv)
}

function Get-FileMd5 {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        return ""
    }
    return (Get-FileHash -Path $Path -Algorithm MD5).Hash.ToLowerInvariant()
}

# Perf and hitch never wait for the gaming-mode lock: in gaming mode they do not run, so no throttled
# record reaches perf-history.jsonl and no hitch run is judged beside a game.
if ($Perf) { Enter-GamingStage "perf" -NoWait }
if (-not $Perf) {
    # Nothing to say: the stage is opt-in, and an absent stage is not an unchecked one.
} elseif (-not $buildOk) {
    Add-Stage -Name "perf" -Status "SKIP" -Seconds 0 -Detail "build failed"
    Add-Unchecked "the perf scenarios did not run (the build failed)"
} elseif ($script:Deferred) {
    Add-Stage -Name "perf" -Status "SKIP" -Seconds 0 -Detail "not run: the run was deferred in $script:DeferredStage"
} elseif ($Gaming.Settings) {
    Add-Stage -Name "perf" -Status "DEFERRED" -Seconds 0 -Detail "DEFERRED (gaming mode): not measured beside a game"
    Add-Unchecked "the perf scenarios did not run (gaming mode); re-run -Perf with gaming mode off"
} elseif (-not (Test-Path $GodotExe)) {
    Add-Stage -Name "perf" -Status "SKIP" -Seconds 0 -Detail "Godot not found at $GodotExe"
    Add-Unchecked "the perf scenarios did not run: no Godot at $GodotExe"
} elseif (-not (Test-Path $PerfManifest)) {
    Add-Stage -Name "perf" -Status "SKIP" -Seconds 0 -Detail "no manifest at $PerfManifest"
    Add-Unchecked "the perf scenarios did not run: no manifest at $PerfManifest"
} else {
    Write-Stage-Banner "perf (graphics=$Graphics)"
    # Every launch here carries the .scratch\perf output path, an argument nothing else passes --
    # so the kill cannot reach a live playtest or a hand-run capture (SHELL-2).
    Stop-StrayGodots -Marker "\.scratch\perf\"
    if (-not $env:SDL_JOYSTICK_DIRECTINPUT) {
        $env:SDL_JOYSTICK_DIRECTINPUT = "0"
    }
    if (-not (Test-Path $PerfDir)) {
        $null = New-Item -ItemType Directory -Path $PerfDir
    }

    # SHELL-7: PS 5.1 decodes a BOM-less UTF-8 file as the ANSI codepage.
    $perfDoc = [System.IO.File]::ReadAllText($PerfManifest) | ConvertFrom-Json
    $perfFrameCount = [int]$perfDoc.frames
    if ($PerfFrames -gt 0) {
        $perfFrameCount = $PerfFrames
    }
    $perfIters = [int]$perfDoc.iterations
    if ($PerfIterations -gt 0) {
        $perfIters = $PerfIterations
    }
    $perfWarmups = [int]$perfDoc.warmups
    if ($perfWarmups -ge $perfIters) {
        $perfWarmups = $perfIters - 1
    }
    $dropFirstWindow = [bool]$perfDoc.dropFirstWindow
    $verdictMetrics = @($perfDoc.verdictMetrics)
    $awareness = @($perfDoc.awarenessMetrics)

    # Build identity, recorded on every line so a history entry can be traced to a tree state.
    $ErrorActionPreference = "Continue"
    $gitCommit = (& git -C $RepoRoot rev-parse --short HEAD 2>$null | Select-Object -First 1)
    $gitDescribe = (& git -C $RepoRoot describe --tags --always --dirty 2>$null | Select-Object -First 1)
    $gitStatus = @(& git -C $RepoRoot status --porcelain 2>$null)
    $ErrorActionPreference = "Stop"
    if (-not $gitCommit) { $gitCommit = "" }
    if (-not $gitDescribe) { $gitDescribe = "" }
    $gitDirty = ($gitStatus.Count -gt 0)
    $dllMd5 = Get-FileMd5 $PerfDll
    $runId = (Get-Date).ToString("yyyyMMdd-HHmmss", $Inv) + "-" + $PID
    $stamp = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ", $Inv)

    Write-Host ("  build: commit $gitCommit dirty=$gitDirty dll_md5=$dllMd5") -ForegroundColor DarkGray
    Write-Host ("  protocol: $perfFrameCount sim frames x $perfIters launch(es) per scenario, first $perfWarmups discarded") -ForegroundColor DarkGray

    $perfScenarios = @($perfDoc.scenarios)
    if ($PerfFilter) {
        $perfScenarios = @($perfScenarios | Where-Object { $_.name -like "*$PerfFilter*" })
    }
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $perfBroken = @()
    $perfRecords = @()
    foreach ($scenario in $perfScenarios) {
        $windowSamples = @{}   # metric -> list of per-window values
        $startupSamples = @{}  # metric -> list of per-launch values
        $startupOrder = @()
        $windowOrder = @()
        $gpuName = ""
        $vsyncMode = ""
        $hitchCounts = New-Object System.Collections.ArrayList  # HitchMonitor trips, one entry per kept launch
        $launchOk = 0
        for ($iter = 1; $iter -le $perfIters; $iter++) {
            $tag = "$($scenario.name)-$iter"
            $log = Join-Path $PerfDir "$tag.log"
            $png = Join-Path $PerfDir "$tag.png"
            foreach ($stale in @($log, $png)) {
                if (Test-Path $stale) {
                    Remove-Item -Path $stale -Force
                }
            }
            # --frames=N --screenshot= is what ends the run at exactly N sim frames, and the
            # saved-shot line prints sim_frame= so the count is proved rather than assumed.
            $runArgs = @($scenario.args) + $GraphicsArgs + @("--det", "--mute", "--perf", "--no-vsync",
                                             "--frames=$perfFrameCount", "--screenshot=$png")
            $ErrorActionPreference = "Continue"
            $runCode = Invoke-Godot (@("--path", $ProjectDir, "--log-file", $log,
                                       "res://scenes/Main.tscn", "--") + $runArgs) -Kind "perf"
            $ErrorActionPreference = "Stop"
            # A launch the ledger deferred, or the engine refused, measured nothing and broke nothing.
            if ($script:Deferred -and ($runCode -eq $MemDeferredExitCode -or $runCode -eq $MemTripwireExitCode)) {
                break
            }

            if (-not (Test-Path $log)) {
                $perfBroken += "$tag : no engine log at $log (Godot exited $runCode)"
                continue
            }
            $windows = @()
            $startup = $null
            $simFrame = -1
            $hitchLineCount = 0
            foreach ($line in (Get-Content -Path $log)) {
                if ($line -match '\[perf\] window ') {
                    $windows += ,(Read-PerfLine $line)
                } elseif ($line -match '\[perf\] startup ') {
                    $startup = Read-PerfLine $line
                } elseif ($line -match 'screenshot saved: .* sim_frame=(\d+)') {
                    $simFrame = [int]$Matches[1]
                } elseif ($line -match 'shot pixmd5=\w+ size=\S+ gpu=(.*)$') {
                    $gpuName = $Matches[1].Trim()
                } elseif ($line -match '\[perf\] hitch ') {
                    # HitchMonitor tripped during this launch. Counted, never
                    # judged (E12's own Trap): no threshold here can fail a build.
                    $hitchLineCount++
                } elseif ($line -match '\[perf\] vsync (on|off)') {
                    # Carried per E14's comparability rule: hitch counts (and this stage's own
                    # max_ms/p95_ms) are not comparable across vsync modes.
                    $vsyncMode = $Matches[1]
                }
            }
            if ($simFrame -ne $perfFrameCount) {
                $perfBroken += "$tag : ran to sim_frame=$simFrame, asked for $perfFrameCount -- see $log"
                continue
            }
            if ($startup -eq $null) {
                $perfBroken += "$tag : no '[perf] startup' line -- see $log"
                continue
            }
            if ($dropFirstWindow -and $windows.Count -gt 1) {
                $windows = @($windows[1..($windows.Count - 1)])
            }
            if ($windows.Count -eq 0) {
                $perfBroken += "$tag : no usable '[perf] window' line -- see $log"
                continue
            }
            $launchOk++
            if ($iter -le $perfWarmups) {
                continue   # cache warm-up: it ran, and that is all it was for
            }
            $null = $hitchCounts.Add([double]$hitchLineCount)
            foreach ($w in $windows) {
                foreach ($key in $w.Keys) {
                    if ($key -eq "sim_frame" -or $key -eq "frames" -or $key -eq "wall_ms") {
                        continue   # run identity, not a measurement
                    }
                    if (-not $windowSamples.ContainsKey($key)) {
                        $windowSamples[$key] = New-Object System.Collections.ArrayList
                        $windowOrder += $key
                    }
                    $null = $windowSamples[$key].Add([double]$w[$key])
                }
            }
            foreach ($key in $startup.Keys) {
                if (-not $startupSamples.ContainsKey($key)) {
                    $startupSamples[$key] = New-Object System.Collections.ArrayList
                    $startupOrder += $key
                }
                $null = $startupSamples[$key].Add([double]$startup[$key])
            }
        }
        if ($script:Deferred) {
            break
        }

        if ($windowSamples.Count -eq 0) {
            Write-Host "  FAIL $($scenario.name): no measured launch" -ForegroundColor Red
            continue
        }
        $metrics = New-Object System.Collections.Specialized.OrderedDictionary
        foreach ($key in $windowOrder) {
            $metrics[$key] = Get-Median @($windowSamples[$key].ToArray())
        }
        # E12: HitchMonitor trips this launch, median over the same kept-launch population as every
        # other metric here -- not a window metric (a trip is launch-wide, not per-60-frame-window),
        # but riding in $metrics is what makes it flow through -PerfCompare's existing ratio loop and
        # into the JSON "metrics" object for free.
        $metrics["hitch_count"] = Get-Median @($hitchCounts.ToArray())
        $startMetrics = New-Object System.Collections.Specialized.OrderedDictionary
        foreach ($key in $startupOrder) {
            $startMetrics[$key] = Get-Median @($startupSamples[$key].ToArray())
        }
        $windowCount = 0
        if ($windowOrder.Count -gt 0) {
            $windowCount = $windowSamples[$windowOrder[0]].Count
        }
        $perfRecords += [pscustomobject]@{
            scenario = $scenario.name
            windows  = $windowCount
            launches = $launchOk
            metrics  = $metrics
            startup  = $startMetrics
            gpu      = $gpuName
            vsync    = $vsyncMode
        }
        Write-Host ("  ok   {0,-12} windows {1}  render_cpu {2} ms  gpu {3} ms  draws {4}  startup total {5} ms  hitches {6}" -f `
            $scenario.name, $windowCount,
            (Format-PerfNumber $metrics["render_cpu_ms"]), (Format-PerfNumber $metrics["gpu_ms"]),
            (Format-PerfNumber $metrics["draws"]), (Format-PerfNumber $startMetrics["total"]),
            (Format-PerfNumber $metrics["hitch_count"])) -ForegroundColor DarkGray
    }
    $watch.Stop()

    # ---- history: one line per scenario per run, appended, never rewritten -------------------
    $historyLines = @()
    foreach ($rec in $perfRecords) {
        $sb = New-Object System.Text.StringBuilder
        $null = $sb.Append('{')
        $null = $sb.Append('"run":').Append((ConvertTo-JsonString $runId)).Append(',')
        $null = $sb.Append('"ts":').Append((ConvertTo-JsonString $stamp)).Append(',')
        $null = $sb.Append('"label":').Append((ConvertTo-JsonString $PerfLabel)).Append(',')
        $null = $sb.Append('"scenario":').Append((ConvertTo-JsonString $rec.scenario)).Append(',')
        $null = $sb.Append('"commit":').Append((ConvertTo-JsonString $gitCommit)).Append(',')
        $null = $sb.Append('"describe":').Append((ConvertTo-JsonString $gitDescribe)).Append(',')
        $null = $sb.Append('"dirty":').Append($(if ($gitDirty) { "true" } else { "false" })).Append(',')
        $null = $sb.Append('"dll_md5":').Append((ConvertTo-JsonString $dllMd5)).Append(',')
        $null = $sb.Append('"gpu":').Append((ConvertTo-JsonString $rec.gpu)).Append(',')
        # E12: carried explicitly (E14) -- hitch counts, and this stage's own max_ms/p95_ms, are not
        # comparable across vsync modes (a padded frame changes what a hitch even means).
        $null = $sb.Append('"vsync":').Append((ConvertTo-JsonString $rec.vsync)).Append(',')
        $null = $sb.Append('"frames":').Append($perfFrameCount).Append(',')
        $null = $sb.Append('"launches":').Append($rec.launches).Append(',')
        $null = $sb.Append('"warmups":').Append($perfWarmups).Append(',')
        $null = $sb.Append('"windows":').Append($rec.windows).Append(',')
        $null = $sb.Append('"metrics":{')
        $first = $true
        foreach ($key in $rec.metrics.Keys) {
            if (-not $first) { $null = $sb.Append(',') }
            $first = $false
            $null = $sb.Append((ConvertTo-JsonString $key)).Append(':').Append((Format-PerfNumber $rec.metrics[$key]))
        }
        $null = $sb.Append('},"startup":{')
        $first = $true
        foreach ($key in $rec.startup.Keys) {
            if (-not $first) { $null = $sb.Append(',') }
            $first = $false
            $null = $sb.Append((ConvertTo-JsonString $key)).Append(':').Append((Format-PerfNumber $rec.startup[$key]))
        }
        $null = $sb.Append('}}')
        $historyLines += $sb.ToString()
    }
    if ($historyLines.Count -gt 0) {
        # Appended as UTF-8 without BOM through .NET: Add-Content would write the ANSI codepage
        # and a second run would put a BOM in the middle of the file.
        [System.IO.File]::AppendAllText($PerfHistory, (($historyLines -join "`n") + "`n"),
                                        (New-Object System.Text.UTF8Encoding($false)))
    }

    # ---- A/B: pair against an earlier label and print ratios ---------------------------------
    if ($PerfCompare -and (Test-Path $PerfHistory)) {
        $baseByScenario = @{}
        foreach ($line in (Get-Content -Path $PerfHistory)) {
            if (-not $line.Trim()) {
                continue
            }
            $rec = $null
            try {
                $rec = $line | ConvertFrom-Json
            } catch {
                continue
            }
            if ($rec.label -eq $PerfCompare -and $rec.run -ne $runId) {
                $baseByScenario[$rec.scenario] = $rec   # later lines win: the most recent baseline
            }
        }
        Write-Host ""
        Write-Host "--- perf A/B: '$PerfLabel' vs '$PerfCompare' ----------------------------------" -ForegroundColor Cyan
        # A row is marked only when it clears BOTH the relative band and an absolute floor. The
        # floor is verification PERF-5 made mechanical: 0.045 ms of jitter on a 0.26 ms gpu figure
        # is a 17 % ratio and no difference at all.
        $verdictSet = @{}
        foreach ($m in $verdictMetrics) {
            $verdictSet[$m.metric] = $m
        }
        $startupBand = $perfDoc.startupBand
        $sameBinary = $false
        $flagged = @()
        foreach ($rec in $perfRecords) {
            $base = $baseByScenario[$rec.scenario]
            if ($base -eq $null) {
                Write-Host ("  {0}: no '{1}' record to pair against" -f $rec.scenario, $PerfCompare) -ForegroundColor Yellow
                continue
            }
            if ($base.dll_md5 -eq $dllMd5 -and $dllMd5 -ne "") {
                $sameBinary = $true
            }
            Write-Host ("  {0}   base commit {1} dll {2}" -f $rec.scenario, $base.commit, $base.dll_md5.Substring(0, [math]::Min(8, $base.dll_md5.Length))) -ForegroundColor DarkGray
            foreach ($section in @("metrics", "startup")) {
                $mine = $rec.$section
                $theirs = $base.$section
                foreach ($key in $mine.Keys) {
                    $prop = $theirs.PSObject.Properties[$key]
                    if ($prop -eq $null) {
                        continue
                    }
                    $b = [double]$prop.Value
                    $c = [double]$mine[$key]
                    $label = $key
                    $isVerdict = $true
                    $band = $startupBand
                    if ($section -eq "metrics") {
                        $isVerdict = $verdictSet.ContainsKey($key)
                        if ($isVerdict) {
                            $band = $verdictSet[$key]
                        }
                    } else {
                        $label = "startup." + $key
                    }
                    if ($b -eq 0) {
                        $ratioText = "  n/a"
                        $flag = " "
                    } else {
                        $ratio = $c / $b
                        $ratioText = $ratio.ToString("0.000", $Inv)
                        $flag = " "
                        $outsideBand = ([math]::Abs($ratio - 1.0) -gt [double]$band.band)
                        $aboveFloor = ([math]::Abs($c - $b) -ge [double]$band.minAbs)
                        if ($isVerdict -and $outsideBand -and $aboveFloor) {
                            $flag = "*"
                            $flagged += ("{0} {1} {2} -> {3} (x{4})" -f $rec.scenario, $label,
                                         (Format-PerfNumber $b), (Format-PerfNumber $c), $ratioText)
                        }
                    }
                    $color = "DarkGray"
                    if (-not $isVerdict) {
                        $color = "DarkYellow"
                    } elseif ($flag -eq "*") {
                        $color = "Yellow"
                    }
                    $note = ""
                    if (-not $isVerdict) {
                        $note = "  (awareness only)"
                    }
                    Write-Host ("     {0}{1,-20} {2,12} -> {3,12}   x{4}{5}" -f `
                        $flag, $label, (Format-PerfNumber $b), (Format-PerfNumber $c), $ratioText, $note) -ForegroundColor $color
                }
            }
        }
        Write-Host ""
        if ($flagged.Count -eq 0) {
            Write-Host "  nothing outside the recorded same-build bands." -ForegroundColor Green
        } else {
            Write-Host "  outside the recorded same-build bands:" -ForegroundColor Yellow
            foreach ($f in $flagged) {
                Write-Host "    * $f" -ForegroundColor Yellow
            }
        }
        Write-Host "  read the ratios like this:" -ForegroundColor Yellow
        Write-Host "    * marks a verdict metric past BOTH its relative band and its absolute floor -- a candidate, never a verdict. Nothing here fails." -ForegroundColor Yellow
        Write-Host "    the bands are machine- and day-specific: re-measure by running the suite twice unchanged (METHOD-2, METHOD-3, PERF-5)." -ForegroundColor Yellow
        foreach ($a in $awareness) {
            Write-Host ("    $($a.metric): $($a.why)") -ForegroundColor DarkYellow
        }
        if ($sameBinary) {
            Write-Host "  SAME BINARY: base and change share a CSVM.dll hash -- this is a same-build noise floor, not an A/B (METHOD-6)." -ForegroundColor Yellow
        } else {
            Write-Host "  binaries differ (CSVM.dll hash), so the new build did run (METHOD-6)." -ForegroundColor DarkGray
        }
    }

    $scenarioCount = @($perfScenarios).Count
    $detail = "$($perfRecords.Count)/$scenarioCount scenario(s), $perfFrameCount sim frames x $perfIters launch(es), history -> $PerfHistory"
    if ($PerfCompare) {
        $detail = "$detail; paired against '$PerfCompare'"
    }
    if ($perfBroken.Count -gt 0 -or $perfRecords.Count -ne $scenarioCount) {
        Add-Stage -Name "perf" -Status "FAIL" -Seconds $watch.Elapsed.TotalSeconds -Detail "$detail; $($perfBroken.Count) launch(es) unusable"
        foreach ($b in $perfBroken) {
            Write-Host "  !! $b" -ForegroundColor Red
        }
    } else {
        Add-Stage -Name "perf" -Status "PASS" -Seconds $watch.Elapsed.TotalSeconds -Detail $detail
    }
    Add-Unchecked "the perf stage measured and recorded, it did not judge: no threshold here can fail a build, and a history trend is awareness. A regression verdict needs a paired A/B (-PerfCompare) read against a freshly measured same-build noise band"
}

# ---- hitch ---------------------------------------------------------------------------------

# HitchMonitor only trips on a real rendered frame measured over wall time
# (Launcher._Process), so this cannot be a --run-tests suite: that harness runs every suite to
# completion inside one _Ready call and never yields a frame (same reason goldens is a scripted
# pass, above). Two launches instead, mirroring the goldens/perf shape: one clean, one carrying a
# known --hitch-inject= stall, each read back through its own engine --log-file plus the
# .hitches.jsonl sidecar HitchSidecar writes beside the PROJECT's own log (Log.SinkPath) -- not
# Godot's --log-file, which is a different file; the sidecar's path is recovered from the
# "[core] log file=..." line every session prints once at Log.Open.
#
# Opt-in (-Hitch) and placed last, after perf: HitchMonitor/HitchSidecar landed once and have
# taken exactly one substantive change since (a queue-size tune found by a controls capture, not
# by this stage), the check never changes the exit code, and it is a self-test of the detector's
# own plumbing, not a gameplay regression net -- it is not part of the retained landing gate (build,
# units, engine, goldens). Running it last, after every other Godot launch in this invocation has
# already completed, keeps workstation contention from a sibling stage out of its wall-time
# evidence (LOG-13, PERF-12/13/14).
$RunHitchNow = ($Hitch -and -not $SkipHitch -and -not $Quick)
if ($RunHitchNow) { Enter-GamingStage "hitch" -NoWait }
if (-not $RunHitchNow) {
    $why = if ($SkipHitch) { "-SkipHitch" } elseif ($Quick) { "-Quick" } else { "opt-in, pass -Hitch" }
    Add-Stage -Name "hitch" -Status "SKIP" -Seconds 0 -Detail $why
    Add-Unchecked "the hitch-detector check did not run ($why): its cadence is explicit, not automatic -- run it with -Hitch when landing a change to HitchMonitor.cs, HitchSidecar.cs or the hitch tick in Launch/FrameInstruments.cs, or periodically otherwise"
} elseif (-not $buildOk) {
    Add-Stage -Name "hitch" -Status "SKIP" -Seconds 0 -Detail "build failed"
    Add-Unchecked "the hitch-detector check did not run (the build failed)"
} elseif ($script:Deferred) {
    Add-Stage -Name "hitch" -Status "SKIP" -Seconds 0 -Detail "not run: the run was deferred in $script:DeferredStage"
} elseif ($Gaming.Settings) {
    Add-Stage -Name "hitch" -Status "DEFERRED" -Seconds 0 -Detail "DEFERRED (gaming mode): the clean run is not judged beside a game"
    Add-Unchecked "the hitch-detector check did not run (gaming mode); re-run -Hitch with gaming mode off"
} elseif (-not (Test-Path $GodotExe)) {
    Add-Stage -Name "hitch" -Status "SKIP" -Seconds 0 -Detail "Godot not found at $GodotExe"
    Add-Unchecked "the hitch-detector check did not run: no Godot at $GodotExe"
} else {
    Write-Stage-Banner "hitch (--hitch-inject=, graphics=$Graphics)"
    Stop-StrayGodots -Marker "\.scratch\hitchcheck\"
    if (-not $env:SDL_JOYSTICK_DIRECTINPUT) {
        $env:SDL_JOYSTICK_DIRECTINPUT = "0"
    }

    $HitchDir = Join-Path $ScratchDir "hitchcheck"
    if (-not (Test-Path $HitchDir)) {
        $null = New-Item -ItemType Directory -Path $HitchDir
    }

    # Runs one launch, then reads back its engine log for the sidecar path (the "[core] log
    # file=..." line -- Log.Info reaches GD.Print, so it lands in Godot's own --log-file exactly
    # like every "[perf] window ..." line the perf stage above already parses the same way) and
    # every "[perf] hitch ..." summary line HitchSidecar.WriteLogLine emits.
    #
    # --screenshot= is not optional here: --frames=N alone never quits the process -- the only
    # quit is CaptureDirector's, gated on a pending shot (CaptureDirector.cs:126) -- so a launch
    # with --frames= and no --screenshot= just runs forever. This is exactly what goldens/perf
    # already do; it was the one thing dropped when this stage first landed, and it hung the
    # whole RunTests.ps1 run for as long as nobody killed the orphaned Godot by hand.
    function Read-HitchRun {
        param([string]$RunName, [string[]]$RunArgs, [int]$ExpectFrame)
        $log = Join-Path $HitchDir "$RunName.log"
        $png = Join-Path $HitchDir "$RunName.png"
        foreach ($stale in @($log, "$log.out", "$log.err", $png)) {
            if (Test-Path $stale) {
                Remove-Item -Path $stale -Force
            }
        }
        $fullArgs = $RunArgs + @("--frames=$ExpectFrame", "--screenshot=$png")
        $ErrorActionPreference = "Continue"
        $code = Invoke-Godot (@("--path", $ProjectDir, "--log-file", $log,
                                "res://scenes/Main.tscn", "--") + $fullArgs) -Kind "hitch"
        $ErrorActionPreference = "Stop"
        $sinkPath = $null
        $hitchLines = @()
        $simFrame = -1
        if (Test-Path $log) {
            foreach ($line in (Get-Content -Path $log)) {
                if ($line -match '\[core\] log file=(\S+) mode=') {
                    $sinkPath = $Matches[1]
                }
                if ($line -match '\[perf\] hitch frame=(\d+) frame_ms=([\d.]+)') {
                    $hitchLines += [pscustomobject]@{ Frame = [int]$Matches[1]; FrameMs = [double]$Matches[2] }
                }
                if ($line -match 'screenshot saved: .* sim_frame=(\d+)') {
                    $simFrame = [int]$Matches[1]
                }
            }
        }
        return [pscustomobject]@{
            Name = $RunName; ExitCode = $code; Log = $log; SinkPath = $sinkPath
            HitchLines = $hitchLines; SimFrame = $simFrame; ExpectFrame = $ExpectFrame
        }
    }

    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $problems = @()

    # Clean run: no injected stall, well clear of the grace window (--frames=180 was measured
    # landing B6 to write nothing but the sidecar's own BOM). Decision 13 says a clean run must
    # stay silent -- a detector that fires on nothing would read as a monitor that fires on
    # everything, and this is the only check here that would catch that.
    $clean = Read-HitchRun -RunName "clean" -RunArgs (@("--det", "--no-vsync", "--mute") + $GraphicsArgs) -ExpectFrame 180
    if ($clean.SimFrame -ne $clean.ExpectFrame) {
        $problems += "clean: ran to sim_frame=$($clean.SimFrame), asked for $($clean.ExpectFrame) -- see $($clean.Log)"
    } elseif ($clean.SinkPath -eq $null) {
        $problems += "clean: no '[core] log file=' line -- see $($clean.Log)"
    } elseif ($clean.HitchLines.Count -ne 0) {
        $problems += "clean: expected 0 hitch lines, saw $($clean.HitchLines.Count) -- see $($clean.Log)"
    } else {
        # ChangeExtension($path, $null) matches HitchSidecar.cs's own derivation in C# -- but
        # PowerShell coerces $null to an empty string on the way into a [string] parameter, which
        # ChangeExtension treats as "replace with a bare dot", leaving a double dot before
        # "hitches" (SinkPath.ext -> SinkPath..hitches.jsonl). Passing the compound extension
        # directly sidesteps the coercion instead of fighting it.
        $cleanSidecar = [System.IO.Path]::ChangeExtension($clean.SinkPath, "hitches.jsonl")
        if (-not (Test-Path $cleanSidecar)) {
            $problems += "clean: no sidecar at $cleanSidecar"
        } else {
            $cleanBytes = (Get-Item $cleanSidecar).Length
            if ($cleanBytes -gt 8) {
                $problems += "clean: sidecar $cleanSidecar is $cleanBytes bytes, expected the UTF-8 BOM alone (0 records)"
            }
        }
    }

    # Injected run: --hitch-inject=50@300 is the verified-safe pair (@120 sits inside the
    # grace window on the dev machine and is not portable).
    # Must trip exactly once, with a full ring and a sidecar record matching the printed line.
    $inject = Read-HitchRun -RunName "inject" -RunArgs (@("--det", "--no-vsync", "--mute",
        "--hitch-inject=50@300") + $GraphicsArgs) -ExpectFrame 310
    if ($inject.SimFrame -ne $inject.ExpectFrame) {
        $problems += "inject: ran to sim_frame=$($inject.SimFrame), asked for $($inject.ExpectFrame) -- see $($inject.Log)"
    } elseif ($inject.SinkPath -eq $null) {
        $problems += "inject: no '[core] log file=' line -- see $($inject.Log)"
    } elseif ($inject.HitchLines.Count -ne 1) {
        $problems += "inject: expected exactly 1 hitch line, saw $($inject.HitchLines.Count) -- see $($inject.Log)"
    } else {
        $line = $inject.HitchLines[0]
        if ($line.Frame -ne 300) {
            $problems += "inject: hitch fired on frame $($line.Frame), expected 300"
        }
        # 50 ms injected plus a normal frame's own cost; the upper bound is a sanity ceiling, not
        # a tight one -- a slower CI machine's baseline frame is not what this check is proving.
        if ($line.FrameMs -lt 45.0 -or $line.FrameMs -gt 150.0) {
            $problems += "inject: frame_ms=$($line.FrameMs) outside the expected ~50 ms+overhead band [45, 150]"
        }
        $injectSidecar = [System.IO.Path]::ChangeExtension($inject.SinkPath, "hitches.jsonl")
        if (-not (Test-Path $injectSidecar)) {
            $problems += "inject: no sidecar at $injectSidecar"
        } else {
            # .NET's reader, not Get-Content: PS 5.1 decodes a BOM-less line as the ANSI codepage.
            # Every field here is numeric so it cannot actually mojibake, but this stays the one
            # reading convention the whole script uses for a file HitchSidecar writes.
            $sidecarLines = @([System.IO.File]::ReadAllLines($injectSidecar) | Where-Object { $_.Trim().Length -gt 0 })
            if ($sidecarLines.Count -ne 1) {
                $problems += "inject: sidecar has $($sidecarLines.Count) record(s), expected 1 -- $injectSidecar"
            } else {
                $record = $null
                try {
                    $record = $sidecarLines[0] | ConvertFrom-Json
                } catch {
                    $problems += "inject: sidecar record did not parse as JSON -- $($_.Exception.Message)"
                }
                if ($record -ne $null) {
                    if ([int]$record.frame -ne $line.Frame) {
                        $problems += "inject: sidecar frame=$($record.frame), log line said $($line.Frame)"
                    }
                    if ([math]::Abs([double]$record.frame_ms - $line.FrameMs) -gt 0.05) {
                        $problems += "inject: sidecar frame_ms=$($record.frame_ms) does not match the log line's $($line.FrameMs)"
                    }
                    # RingFramesDefault (hitchMonitor.ringFrames): populated to depth is B7's own
                    # requirement, not just present -- a ring stuck at partial depth would still
                    # read as "a ring exists" without this count.
                    $ringCount = @($record.ring).Count
                    if ($ringCount -ne 120) {
                        $problems += "inject: sidecar ring has $ringCount entries, expected 120 (hitchMonitor.ringFrames default)"
                    }
                    # C8: what the frame could NAME plus what nothing claimed is the frame's cost,
                    # by construction. Asserted as the identity rather than as "no samples": the
                    # injected stall is deliberately not wrapped in a scope (B5's rule -- an
                    # injected fault must read as unattributed time), and C9 may well seed a site
                    # that does fire during this launch, but neither can break the sum.
                    $attributed = [double]$record.attributed_ms
                    $unattributed = [double]$record.unattributed_ms
                    if ([math]::Abs(($attributed + $unattributed) - [double]$record.frame_ms) -gt 0.005) {
                        $problems += "inject: attributed_ms=$attributed + unattributed_ms=$unattributed does not close over frame_ms=$($record.frame_ms)"
                    }
                    if ([int]$record.sample_violations -ne 0) {
                        $problems += "inject: sample_violations=$($record.sample_violations) -- a nested or unclosed PerfSample scope"
                    }
                }
            }
        }
    }
    $watch.Stop()

    $detail = "clean: $($clean.HitchLines.Count) hitch line(s); inject: $($inject.HitchLines.Count) hitch line(s), " +
        "$(if ($inject.HitchLines.Count -gt 0) { "frame_ms=$($inject.HitchLines[0].FrameMs)" } else { "n/a" })"
    if ($problems.Count -eq 0) {
        Add-Stage -Name "hitch" -Status "TODO" -Seconds $watch.Elapsed.TotalSeconds -Detail "$detail; awareness only"
    } else {
        Add-Stage -Name "hitch" -Status "TODO" -Seconds $watch.Elapsed.TotalSeconds -Detail "$detail; $($problems.Count) awareness item(s)"
        foreach ($p in $problems) {
            Write-Host "  !! hitch awareness: $p" -ForegroundColor Yellow
        }
    }
    Add-Unchecked "the hitch stage reports detector health but does not gate this workstation's verification"
}

# ---- summary -----------------------------------------------------------------------------

# Wall-time budgets, checked in at analysis\verification-budgets.json rather than written here so
# the help above can name the file instead of figures that would drift out of it. They are
# awareness thresholds and never touch $failedStages: this is a workstation, and load the script
# cannot see must not turn a correct tree red. A stage the file does not name prints no budget.
$BudgetFile = Join-Path $RepoRoot "analysis\verification-budgets.json"
$Budgets = $null
if (Test-Path $BudgetFile) {
    try {
        # SHELL-7: .NET's reader, not Get-Content, for a BOM-less UTF-8 file.
        $Budgets = [System.IO.File]::ReadAllText($BudgetFile) | ConvertFrom-Json
    } catch {
        Write-Host "  could not read $BudgetFile : $($_.Exception.Message)" -ForegroundColor Yellow
    }
}
$BudgetLane = if ($Quick) { "quick" } else { "full" }
$LaneBudget = $null
if ($Budgets -and $Budgets.lanes -and $Budgets.lanes.PSObject.Properties[$BudgetLane]) {
    $LaneBudget = $Budgets.lanes.$BudgetLane
}
if ($LaneBudget -eq $null) {
    Add-Unchecked "stage wall times were not compared against a budget (no '$BudgetLane' lane readable in $BudgetFile): a verification-time regression would not be named here"
}

function Get-StageBudget {
    param([string]$Name)
    if ($LaneBudget -eq $null -or $LaneBudget.stages -eq $null) {
        return 0.0
    }
    $prop = $LaneBudget.stages.PSObject.Properties[$Name]
    if ($prop -eq $null) {
        return 0.0
    }
    if ($Name -eq "engine") {
        return [math]::Min([double]$prop.Value, $EngineBudgetCapSec)
    }
    return [double]$prop.Value
}

$nameWidth = 4
foreach ($stage in $Stages) {
    if ($stage.Name.Length -gt $nameWidth) {
        $nameWidth = $stage.Name.Length
    }
}
$failedStages = @($Stages | Where-Object { $_.Status -eq "FAIL" } | ForEach-Object { $_.Name })
$totalSeconds = 0.0
foreach ($stage in $Stages) {
    $totalSeconds += $stage.Seconds
}

# A skipped stage is compared against nothing. The landing gate's total is held to the lane's
# totalLimit, a stated limit and not a measurement: past it, work moves to the release tier.
$OverBudget = @()
if ($CompleteRun -and -not $Release -and -not $Gaming.Used -and $LaneBudget -and $LaneBudget.PSObject.Properties["totalLimit"] -and
    $totalSeconds -gt [double]$LaneBudget.totalLimit) {
    $OverBudget += "the run took $(Format-Seconds $totalSeconds)s against the landing gate's $(Format-Seconds ([double]$LaneBudget.totalLimit))s limit: move suites, unit tests or golden shots to the release tier"
}
$stageBudgetText = @{}
foreach ($stage in $Stages) {
    $budget = Get-StageBudget $stage.Name
    # A throttled run is slower than budget by design.
    if ($budget -le 0 -or $stage.Status -eq "SKIP" -or $Gaming.Used) {
        $stageBudgetText[$stage.Name] = ""
        continue
    }
    if ($stage.Seconds -gt $budget) {
        $stageBudgetText[$stage.Name] = "[over budget $(Format-Seconds $budget)s]"
        $OverBudget += "$($stage.Name) took $(Format-Seconds $stage.Seconds)s against a $(Format-Seconds $budget)s budget"
    } else {
        $stageBudgetText[$stage.Name] = "[budget $(Format-Seconds $budget)s]"
    }
}
Write-Host ""
Write-Host "--- RunTests ------------------------------------------------------------"
foreach ($stage in $Stages) {
    $line = "  {0}  {1}  {2,6}s  {3,-20}{4}" -f $stage.Status, $stage.Name.PadRight($nameWidth), (Format-Seconds $stage.Seconds), $stageBudgetText[$stage.Name], $stage.Detail
    Write-Host $line -ForegroundColor (Get-StatusColor $stage.Status)
}
foreach ($what in $Unchecked) {
    Write-Host "   .  not checked: $what" -ForegroundColor Yellow
}
if ($OverBudget.Count -gt 0) {
    Write-Host "   .  over budget, awareness only -- the exit code is unchanged (analysis\verification-budgets.json):" -ForegroundColor Yellow
    foreach ($over in $OverBudget) {
        Write-Host "        $over" -ForegroundColor Yellow
    }
}
if ($Gaming.Used) {
    Write-Host "   .  budgets: not compared (gaming mode)" -ForegroundColor Yellow
}
Write-Host "  $(Format-GamingSummary $Gaming)"
Exit-GamingRun $Gaming
# A complete PASS stamps the content it judged, unless a stage was skipped or the content moved
# under the run.
if ($CompleteRun -and $failedStages.Count -eq 0 -and -not $script:Deferred) {
    $judged = @($Stages | Where-Object { $_.Name -in @("units", "engine", "goldens") })
    $notRun = @($judged | Where-Object { $_.Status -notin @("PASS", "FLAKE") } | ForEach-Object { $_.Name })
    if (-not $GreenKey) {
        Write-Host "  green stamp: not written, git gave this tree no key" -ForegroundColor Yellow
    } elseif ($notRun.Count -gt 0) {
        Write-Host "  green stamp: not written, $($notRun -join ', ') did not run" -ForegroundColor Yellow
    } elseif ((Get-TreeKey -Root $RepoRoot -Paths $GreenKeyPaths) -ne $GreenKey) {
        Write-Host "  green stamp: not written, $GreenWhat changed during the run" -ForegroundColor Yellow
    } else {
        $head = [string](git -C $RepoRoot rev-parse --short HEAD)
        Set-TreeStamp -Root $RepoRoot -Kind "green" -Key $GreenKey -Fields ([ordered]@{
            time = (Get-Date).ToString("s"); tree = $RepoRoot; commit = $head
            stages = @($judged | ForEach-Object { "$($_.Name): $($_.Detail)" })
        })
        Write-Host "  green stamp: written for $GreenWhat; a push to main and a repeat of this run pass on it"
    }
}
$dataRootLine = "  data root: "
if ($env:CSVM_DATA_ROOT) {
    $dataRootLine += "$env:CSVM_DATA_ROOT (CSVM_DATA_ROOT)"
} else {
    $dataRootLine += "$RepoRoot (this tree)"
}
Write-Host $dataRootLine
# Say which desktop the launches went to. A silent fallback looks exactly like success until the
# windows start appearing, and by then nobody connects the two.
if ($HiddenDesktop) {
    Write-Host "  windows: hidden desktop '$([CSVMHiddenDesktop]::Name)' -- nothing was drawn on your screen"
} else {
    if (Test-HeadlessCompositor) {
        Write-Host "  windows: headless gamescope -- nothing was drawn on your screen"
    } else {
        Write-Host "  windows: THIS desktop -- the hidden one was refused, so launches were visible" -ForegroundColor Yellow
    }
}
Close-HiddenDesktop
Close-RunJob
if ($failedStages.Count -gt 0) {
    Write-Host ("  result: FAIL in {0} -- {1}s total, exit 1" -f ($failedStages -join ", "), (Format-Seconds $totalSeconds)) -ForegroundColor Red
    Write-Host "  a red that matches an entry in docs\verification.md 'Known environmental reds' has an owner and a one-line rerun there" -ForegroundColor Red
} elseif ($script:Deferred) {
    Write-Host ("  result: DEFERRED in {0} -- {1}s total, exit {2}; {3}" -f $script:DeferredStage, (Format-Seconds $totalSeconds), $MemDeferredExitCode, $script:Deferred) -ForegroundColor Yellow
} else {
    Write-Host ("  result: PASS -- {0}s total, exit 0" -f (Format-Seconds $totalSeconds)) -ForegroundColor Green
}
Write-Host "-------------------------------------------------------------------------"

if ($failedStages.Count -gt 0) {
    exit 1
}
if ($script:Deferred) {
    exit $MemDeferredExitCode
}
exit 0
# Closes the try opened before the build stage.
} finally {
    Exit-GamingRun $Gaming
}
