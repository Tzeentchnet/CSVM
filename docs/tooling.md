# Tooling, the game files, the launch scripts, and the release scripts

How the engine reads the game files, how the game gets launched, and how a release is exported and
published. For which archive each reader covers and how far each is validated, see
[the reader map](formats/README.md#reader-map); for the engine's own flags, [cli.md](cli.md).

## The game files, read in place

Every format is read from the original's own files through `BasePaths.Game`
(`CSVM/src/Extraction/GameFileSource.cs`, [architecture/Extraction.md](architecture/Extraction.md)):
an install folder, the game disc or its `GAME` folder, an ISO 9660 image, or a raw CD image. The
disc ships each chapter folder as an LZX cabinet (`ZBD/C1.CAB`) with the texture tiers inside
under 8.3 aliases; `CabinetSource` unpacks a chapter's cabinet in memory on first use and restores
the `rtextureN` names. The cabinets' chapter data is byte-identical to an install's; a localized
disc (the German one) differs only in its sounds, `crimson.rof`, the string DLLs and the movies.
`--copy-game-files=<source>` (and the source screen's Copy, then play) copies the files a session
reads into `<data root>/CrimsonSkiesGame`, which the locator then finds first.

**Chapter textures load from the top `rtextureN` tier, falling back to `texture.zbd`**
(`TextureSet.ForChapter`, and `SessionPaths.ChapterTextures` for unzbd's output), where `N` is a
**size budget in MB of video-card texture memory**. ⚠ **The tiers are not mere downscales of
`texture.zbd`, which a resolution comparison misses**: the top tier holds the same file set at the
same dimensions, but hundreds of those files differ in pixel content, and the tier copies are
richer, never worse (see [formats/hud.md](formats/hud.md) on the gauge needle).

The `.rof` UI archives (`GOSDATA/ASSETS/crimson.rof` plus the `crimptch.rof` patch overlay), the
loose cinemas and the `langui.dll`/`language.dll` string tables are read in place by `RofFiles`
(`CSVM/src/Extraction/RofFiles.cs`). It answers each member at its archive path in upper case, each
`.BM` texture also as `<NAME>.PNG` (the greyscale shading map) and `<NAME>_MASK.PNG` (**the paint
region masks**, R/G/B = paint slots 1/2/3), `ui_strings.json`, every UI string joined to its
`RESOURCE.H` symbol, and **`menu_layout.json`**, the decoded `LAYOUT.CSV` screens the runtime reads
instead of the originals. `PatternLibrary` reads the paint patterns out of that view. Formats:
[rof](formats/rof.md), [strings](formats/strings.md), [menu layout](formats/menu-layout.md).

**unzbd's output is the modding path.** CSVM runs no extractor. A tree unzbd wrote (the build
v0.4.0 bundled), mirroring the game's `ZBD` folders in [ZbdTree](architecture/Extraction.md)'s case
(`planes.zip`, `zrdr.zip`, `soundsh.zip`, `interp.json`, `messages.json`, per chapter
`C1/gamez.zip`, `C1/rtexture15.zip`, `C1/zrdr.zip`, `C1/cam_anim.zip`, per mission
`C1/IA1/zrdr.zip`, `C1/IA1/mis_anim.zip`), is read only from a folder named as the modding folder;
each loader takes a zip or its unpacked sibling folder, the folder winning
(`SessionPaths.PreferUnzipped`). A data root's old `extracted/` is not read unless named. The
model-diff tests read the developer's `extracted/` as their oracle (`CSVM.Tests/ModelDiff.cs`),
found through `CSVM_DATA_ROOT`. Layout: [formats/extraction.md](formats/extraction.md).
## Launch scripts

**`RunGame.ps1`, the play entry point.** `dotnet build`, then Godot with **no user args**, so the
main menu (the Original presentation, `src/UI/Menu/Original/`) shows. Args are forwarded verbatim,
so a content arg (`--fly`/`--stunt`/`--plane=`/`--chapter=`/`--screenshot=`) bypasses it.
`-EngineArgs` places Godot's own options before the `--` instead, the way `RunProbe.ps1`'s does:
`-EngineArgs '--xr-mode','on'` for a headset, `'--render-thread','safe'` for the single-thread
renderer ([cli.md](cli.md)'s last section).

**`RunDev.ps1`, the dev helper**, same build step but with console prompts: no args gives
interactive menus (plane roster, chapter) and then `--fly`, flight flags prompt for what is
missing, and the static views (`--plane=`, `--chapter=`, `--damage=`) pass through promptless
apart from `--damage=`'s own plane prompt.

**`RunTests.ps1`, the verification entry point.** One command, one summary block, one exit code.
Stages, in order, each reported `PASS` / `FAIL` / `SKIP` / `TODO`:

| Stage | Runs / reads its verdict from / fails on |
|---|---|
| `build` | `dotnet build CSVM/CSVM.sln`; its exit code; a compile error, which also stops the run |
| `units` | `dotnet test --no-build`; the TRX log in `.scratch/testresults/`, never the console summary; any failed test |
| `engine` | Godot `--run-tests` in windowed processes for the suites that need a renderer or compile their shaders (LOG-8), `-Shards` headless ones and a synthetic one; each shard's JSON report; a failed suite, a missing report, a watchdog timeout (exit 124), a shader text no windowed process compiled |
| `goldens` | One `--det` Godot per manifest shot (a release-only shot under `-Release` only); the raw-pixel md5 on its `[core] shot pixmd5=…` line, not the PNG bytes (SHOT-6); a hash, frame or size off the manifest |
| `perf` | `-Perf` only: `analysis/perf/scenarios.json`; the `[perf]` lines, medianed into `perf-history.jsonl`; nothing, it records only |
| `hitch` | `-Hitch` only, last: two scripted launches; each launch's `.hitches.jsonl` sidecar; nothing, awareness only |

Switches: **`-Suite <name>[,<name>]`** (exact in-engine suite names), **`-Filter <substring>`**
(engine suite names), **`-UnitFilter <expr>`** (into `dotnet test --filter`), **`-Shards <n>`**,
**`-Quick`**, **`-SkipUnits`**, **`-SkipEngine`**, **`-SkipGoldens`**, **`-RegenGoldens`**,
**`-Release`** (the release-only golden shots too, below), **`-GoldenWorkers <n>`**, **`-Hitch`**, **`-SkipHitch`**, **`-Perf`** (+ `-PerfLabel`,
`-PerfCompare`, `-PerfFilter`, `-PerfIterations`, `-PerfFrames`), and **`-Graphics
original|enhanced`** (default `original`, which appends nothing; `enhanced` appends
`--graphics=enhanced` to the perf and hitch launches only), **`-RealData`** (the ci tier on the
real extraction too, below), and **`-WaitQuiet`** (+ `-QuietTimeoutSec`, below).

**`-WaitQuiet` is the one way to wait for a quiet machine.** Before the build it waits until no
scripted CSVM Godot runs on the machine: any Godot whose `--path` names a `CSVM` folder, from any
tree, that holds a live ledger reservation or carries a scripted flag (`--det`, `--run-tests`,
`--frames=`, `--shots=`, `--screenshot=`, the set the ledger admits). **An interactive session is
not waited on**: the user's own play (`RunGame.ps1` without a scripted flag, an editor's F5 run)
and an open editor are left out, since holding test runs while the user plays is gaming mode's job
(below); a play session started with `--det` counts as scripted. It prints each one it waits on as
`pid <n> <ledger kind or unledgered> <worktree>`, again when the set of worktrees changes and every
60 s. The memory ledger already queues every launch on memory; this waits out the CPU and GPU
contention of runs that fit side by side, which is what slows a shard and runs a golden shot past
its watchdog. Past `-QuietTimeoutSec` (default 1800 s) the run ends `DEFERRED: quiet`, exit 3,
without building. `Wait-QuietMachine` in `MemoryLedgerCore.ps1` is the code, and `MemoryLedger.ps1 -SelfTest` checks
its census.

**A rebuild under a run stops it.** The build stage records `CSVM.dll`'s write time and size;
every launch pool (shards, golden shots, perf, hitch, the golden retry) checks them once a second,
and reads each running launch's `--log-file` while it is under 64 KB for `Cannot instantiate C#
script`, the line a launch that met a swapped assembly prints before it sits until its watchdog.
Either one prints `DEFERRED: rebuild, <cause> ...`, closes the run's job, which kills every launch
at once, and ends the run DEFERRED, exit 3: a stopped launch counts as never started, what finished
before it is still judged, and later Godot stages are skipped. The shard-hash compare (METHOD-6)
remains the proof after the fact. `.\scripts\RunTests.ps1 -SelfTest` checks the trigger against a scratch
DLL and log without building. A red summary names `docs/verification.md`'s known environmental
reds.

**Every test stage prints its wall time against a budget, and a budget never fails a run**.
The numbers live in `analysis/verification-budgets.json`, one lane for the complete gate and one
for `-Quick`, and live nowhere else so they cannot drift; each is the slowest of three
back-to-back warm runs plus 50 %. A skipped stage is compared against nothing. Build carries no
budget, since only cutting features shortens it. **The landing gate's total is held to the lane's
`totalLimit`, 300 seconds**, a stated limit and not a measurement: a complete run past it prints
`over budget` (never a failure), and the answer is to move suites, unit tests or golden shots to
the release tier, which `-Release` runs with no limit. The engine
budget is capped at 80 % of a shard's 1200 s ceiling, so no budget written into the file sits at
the kill line, where a stage would go red without printing `over budget` first.

**A shard's watchdog judges progress, a golden shot's wall time.** An engine shard is killed (exit
124) once its `--log-file` has not grown for 120 s (`$EngineStallSec`), or at a 1200 s ceiling
(`$EngineCeilingSec`, about 1.7 times the slowest loaded shard measured) that ends one which hangs
while still logging; the stage names which, as `sN: killed, its log did not grow for 120s` or `sN:
killed, ran past its 1200s wall-time watchdog`. A shard prints a `[test] suite` line per suite as
it finishes, and under another run's load it slows but keeps printing, where a hung one stops. A
golden shot keeps a 300 s wall-time watchdog (`$GoldenWatchdogSec`), since it logs nothing while
it renders its frames; the perf and hitch launches carry none. Gaming mode's `watchdogFactor`
scales all three numbers alike. `Invoke-GodotPool` polls the log's length
beside its rebuild check, and `.\scripts\RunTests.ps1 -SelfTest` drives the rule through the pool with
stand-in launches: one whose log keeps growing outlives the stall time, one that never writes is
killed at it, and one that never stops writing is killed at the ceiling.

**A selection that matches nothing is a failure**: `-Suite`, `-Filter` and `-UnitFilter` each fail
their stage naming the term, rather than reporting a green zero.

**`-Quick` is the broad partial gate**: build, the quick unit tier (`--filter "Tier=Quick&Tier!=Release"`), the
quick engine tier (`--run-tests=tier:quick`), no goldens and no hitch. Membership of both tiers is
checked in, as the `[Trait("Tier", "Quick")]` classes and `SuiteCatalog.QuickTier`. An explicit
`-Suite`/`-Filter` unions with the engine tier and a `-UnitFilter` replaces the unit tier. Quick
prints a `not checked:` line per omitted surface, and never satisfies the landing gate.

**A complete PASS writes a green stamp, and stamped content is not run twice.** The key is the git
hash of `CSVM/`, `CSVM.Tests/` and `analysis/goldens/` as the working tree holds them, tracked or
not, read through a throwaway copy of the index (`TreeStampCore.ps1`, `Get-TreeKey`); a commit of
that content has the same key. The stamp is a file under `csvm-stamps/` in the common git
directory, so every worktree reads it and none is committed; one older than 60 days is swept. Only
the complete lane writes it (no selection, no skipped stage, units, engine and goldens each PASS or
FLAKE, the key unchanged across the run; the release-only golden shots are not part of it, with or
without `-Release`), and the summary's `green stamp:` line says which of those
held. The plain complete run on stamped content prints `already green` with the stamp's time, tree
and stage lines and exits 0; any other argument runs, and `-Force` is the one that changes nothing
else. `CheckPushGreen.ps1` is git's pre-push hook over the same key: a push to `refs/heads/main`
whose commit carries no stamp exits 1 and names the commit, and `git push --no-verify` skips it
(a landing over a waived red). A stamped push then runs the content checks over what it adds to the
remote's main, the range CI compares, so an over-long comment stops here. `-Install` copies `scripts/hooks/pre-push` into the common git
directory's `hooks/`, `-Commit <rev>` asks about one commit, and `-SelfTest` drives keys, stamps
and the hook against a throwaway repository. The stamp says the content passed on this machine with
its game data; it does not cover `scripts/`, so a change to the runner itself is checked with
`-Force`.

**The ci engine tier (`--run-tests=tier:ci`) is what CI requires, and a skip in it fails.** Its
membership is checked in as `SuiteCatalog.CiTier`, one name per line and sorted. A suite earns its
place by passing `RunCiSuites.ps1` (below): headless, with no extraction but the `--synthetic-data`
tree of invented records, with no IPv6 loopback and no OS shell or real display, and by being shown
to go red when one of its inputs in that tree is broken. It joins when it stops needing the install,
and leaves rather than taking an exception when it starts needing one. The plane and Original-shell
suites skip without the switch, so the tier is only green with it. The suites on the `headlessOnly`
list in `analysis/headless-limits.json` (a unit test keeps them off the tier), `enet-dual-stack`,
`enet-stable-ipv6-reply` and `build-stamp-focus` are out for that reason.
The ENet and LAN discovery suites bound to `127.0.0.1` are in. A network match suite flies the
install's `C1/MP1` (Capture the Flag `C1/MP2`) when the data root carries it, and otherwise
`--stage=empty` with its own spawn table and arena of flags and rearm nodes, and notes which. The tier carries
`SuiteTier.SkipFails`, so a listed suite that SKIPs reports FAIL with its skip reason and the run
exits nonzero; any other selector, including `suite:<name>` on a listed suite, keeps SKIP as a
non-failure, so the local battery is unchanged. The tier checks mechanisms on invented or absent
data and never replaces the full local battery. A suite whose install reads sit in a few legs
splits rather than staying off: those legs keep the original name and its `RequireData` gates, the
rest move to a `<name>-core` suite on the tier, and no leg runs in both, so the local battery still
makes every check once. A check that pins a value the install ships reads what it expects from the
data root, and keeps its literal pin as a `TestContext.CheckShipped`, which only a real extraction
makes, so a decode that garbles the shipped value still goes red on the install.

**`RunCiSuites.ps1` is the CI engine stage, and runs locally on Linux or macOS the same way.** The
`engine` job in `.github/workflows/checks.yml` runs it on `ubuntu-latest` after `dotnet build
CSVM/CSVM.sln` and one `<godot> --headless --path CSVM --import`, with Godot 4.7 .NET downloaded
from the official release, checked against the release's `SHA512-SUMS.txt` and cached per release.
A contributor runs those two commands and then `./scripts/RunCiSuites.ps1 -Godot <path to the mono build>`
(`-Selector` for another selector than `tier:ci`, `-NetPortBase`, `-TimeoutSec`). It starts one
headless Godot with `CSVM_DATA_ROOT` at a fresh empty folder, `--synthetic-data` (so the run reads
the invented tree written for its process id, and the report must name that root and
`syntheticData: true`; `-NoSyntheticData` runs over the empty folder alone) and the XDG folders inside
`.scratch/ci-suites/`, which it wipes first and which receives `godot.out`, `godot.err` and a copy of
the screened engine log; the job uploads those, `.scratch/test-report.json` and `.scratch/logs/` on
every outcome. ⚠ **The verdict comes from the report, not from Godot's exit code.** A headless
process prints engine error lines a windowed one does not, such as a menu suite's text-server
lines. A headless harness adds the `headlessEngineErrors` patterns of
`analysis/headless-limits.json` to its allowlist, uncapped, and the script also excuses an
unexpected line matching one, the mechanism `sandbox/LinuxRelease.ps1` uses; any other unexpected
line, an allowance over its cap, an unscreened log, a FAIL, a missing or stale report, or a crash
exit fails the run. It refuses to start on Linux without `libfontconfig.so.1`, for the reason the
Linux release check gives.

**The complete run is the landing gate, and `-Release` is the whole catalog.** The gate passes the
harness the `lane:gate` term, which leaves out `SuiteCatalog.ReleaseTier` (long scenarios and the
longer suites of seldom-used features) and runs the `headlessShaders` and `headlessPhotos` suites
headless, or synthetic when the ci tier holds them, so its windowed shard holds only the suites that
need a renderer. A `headlessPhotos` suite passes every check headless and takes its photographs for
the user only in a windowed run: a selection or `-Release`. `-Release` runs every suite as the paragraphs below describe, with the shader-text check,
and the release-only golden shots; the gate prints what it left out as `not checked:`. A suite
joins the release tier when it costs the gate more than about 4 seconds and a cheaper gate suite
or unit test still covers its mechanism, so no core path (campaign, combat) is left unchecked. Every network suite (`net-`, `enet-`,
`lan-discovery`, `ctf-towed-banner`) sits in the release tier, and so outside the ci tier, while
networking is not being changed: their wall-clock timeouts go red under the gate's parallel load.
A change to networking runs them with `-Release` (or `-Filter net-`). A `-Suite`/`-Filter`
selection runs what it names, release tier included.

**The engine stage runs its catalog in concurrent Godot processes of three kinds**, which the
harness's `render:<kind>` term selects (`SuiteRender`). **Windowed** runs every suite the
`headlessOnly`, `headlessDiffers`, `headlessShaders` and `headlessPhotos` maps of `analysis/headless-limits.json` name:
the suites that need a renderer, every suite that switches graphics modes (a switch makes texts for
every shader key its process holds, so what it makes depends on the shard), and the ones whose
shader texts no other windowed suite makes, so a windowed process still compiles every text the
catalog makes. **Synthetic** is one headless
process for `SuiteCatalog.CiTier` on the `--synthetic-data` tree, as CI runs it. **Headless** shards
run the rest on the real extraction; they compile no shader and upload nothing, so each holds about
a third of a windowed shard's memory and has its own ledger kind, `engine-headless`. Both headless
kinds run `--render-thread safe`: under the project's separate render thread the dummy renderer's
RID owners race (godot#121949), which prints a spread of engine errors at no fixed count. **`-RealData`**
also runs the ci tier on the real extraction, inside the headless shards, with the synthetic
process kept as an extra pass: pass it before a push, at a plan's close and on a merge to main.
`-Shards <n>` sets how many headless shards divide their share; the default is 6 for a full run and
1 whenever `-Suite`/`-Filter`/`-Quick` names a selection. Membership comes from the harness's
`shard:<index>/<count>` term over the per-suite weights at `analysis/engine-suite-weights.json`, so
the same tree always divides the same way; an unweighted suite is charged the default and printed
as `not checked:`. **A suite the file lists under `alone` gets a windowed process of its own**,
which keeps `graphics-retext-compiles`'s first TAA frame out of a shard holding worlds: a full
run's default is one windowed shard, the alone shard, six headless shards and the synthetic
process, nine processes. Six is what the memory ledger admits at once beside the windowed shard and
the synthetic process with the development machine's own programs open (about 27 GB free); a
seventh waits out a whole shard as a second wave there. `-Shards 7` makes ten processes, every net
port block a run holds, and suits a machine with about 30 GB free or more. The ledger admits the
stage in order: the windowed shard, the synthetic process, the headless shards, then the alone
shard, so a short process never trails the headless shards as a wave of its own. A selection keeps one process per kind, since it never holds a full
shard's worlds. Regenerate the weights from the shard reports of one warm full run, as its
`readme` says.

**A `-Release` run fails when a headless process made a shader text no windowed process compiled**, and
names the suite: each report lists every suite's shader texts as hashes (`ShaderCensus`), and the
merge holds the headless shards' texts against the windowed ones'. The fix is to add that suite to
`headlessShaders`. The synthetic process is not held to it, since invented data makes texts the
game never does, so only a `-RealData` run checks the ci tier's texts.

Each shard gets its own log, streams, report and artifacts under `.scratch/engine/owner-<pid>/`;
what that does not isolate is a suite whose store sits outside `.scratch/`, so overlapping runs are
not safe (LOG-13). **The stage's verdict is the merge of every shard's report**, in registry order
via each suite's `index`: counts sum, the error allowlist's caps are re-checked against the SUMMED
counts, and **a shard exiting 0 with no report FAILS the stage**.

**Every shard opens its sockets from its own `--net-port-base`.** The stage first claims a slot, a
lock file under `%TEMP%\csvm-net-ports\` held until every shard exits, so a second run from another
worktree takes another slot. Shard `k` of slot `s` gets base `40000 + (10 * s + k - 1) * 100`: seven
slots of ten shards, below the shipped 47500/47501 a game played on this machine holds and below
Windows' ephemeral range. A run of more than 10 processes (every kind counted) is refused. Each report's `shard.netPortBase` must equal the base its shard was handed and differ from
every other shard's, or the stage fails (LOG-24).

**`test-report.json`'s schema is versioned** (`"schema"`, bumped when a field changes meaning or
goes). Besides the per-suite rows and their registry `index`, it holds a `binary` block
(the loaded `CSVM.dll`'s path and MD5), the run's `selector`, a `shard` block and a `phaseTotals`
block splitting wall time into world build, disposal and the rest, so a report can be matched to
its build and the shard merge proved complete. Read the current field list from a report.

**The golden stage is scripted, not an in-engine suite**, because the `--run-tests` harness runs
every suite inside one `_Ready` call without yielding a frame, so no suite there can photograph
anything. A mismatch leaves the actual PNG and that shot's log in
`.scratch/goldens/<shot>.{png,log}`. **`-RegenGoldens`** re-renders every shot and rewrites
`manifest.json` in place, byte-identically apart from the hash lines that moved; GOLD-1 says when
that is the right answer. **`-GoldenOutputRoot <absolute folder>`** puts `goldens/` and
`goldens-failures/` below an existing directory outside the checkout instead. The runner rejects
relative paths, checkout paths, links and junctions so a no-screenshots-in-repository run cannot
silently write back through an alias.

**A shot marked `"release": true` in the manifest runs only under `-Release`**, the battery before
a release. Every other run skips it, and its stage line counts the skipped shots ("29 release-only
shot(s) not run"); `analysis/goldens/README.md` names the set. `-RegenGoldens` without `-Release` re-pins only the shots it
ran and leaves the release-only pins as they are, so a change that moves one of them is re-pinned
with `-RegenGoldens -Release`.

**A shot's `frame` is checked before its hash**, off the capture's own `frame=N clock=<sim|render>`
field, because a shot that photographed a different moment is a clock regression and reads as
neither a pass nor a pixel change once it is folded into the hash compare. The capture names the
counter, never the harness: a run with a session reports its sim clock, which under `--det` advances
one step per rendered frame, and a screen with no session reports the rendered frames its countdown
waited, read off Godot's own counter rather than off the countdown itself. Both answer the same
question, so one manifest number covers a flight shot and a menu shot alike.

**Golden shots launch concurrently, `-GoldenWorkers` of them at a time (default 4)**, in
registry-order batches, each with its own watchdog, process, log and PNG. The default is
the fastest worker count that stayed bit-identical on the one machine measured, and
**`-GoldenWorkers 1`** is the serial reference path.

**A moved Enhanced shot is re-rendered once before it counts.** An Enhanced shot is one whose
manifest args carry `--graphics=enhanced`. Those shots occasionally move by a pixel or one level
under conditions no probe has reproduced (`analysis/goldens/README.md`), so the stage re-renders
each moved one, serially, after the batch. Back on its pin, it prints a `FLAKE` line and the stage
row reads `FLAKE`, which leaves the exit code at 0. Off its pin again, it is `MOVED` and the stage
fails. Either way `.scratch/goldens-failures/<stamp>/` keeps both attempts' PNGs and logs, and its
`report.txt` holds the frames' diff (pixel count, largest level, bounding box) and the machine as
read after the batch: gaming mode, the memory ledger's live reservations, the scripted CSVM
Godots running and, when `nvidia-smi` is on PATH, its process table. A move whose re-render a
deferral stopped is named in the stage row and in `report.txt`. A Faithful shot's move, and any
move under `-RegenGoldens`, is never re-rendered. The cause of these moves is unknown; #210 owns
finding it from the kept frames.

**Every goldens run and every golden move is also appended to the goldens ledger**, because the
`goldens-failures` folder goes with its run tree's `.scratch`. The ledger is
`goldens-ledger.jsonl` at the root of the main checkout (found through the git common directory,
so every worktree writes the one file), git-ignored and beside `perf-history.jsonl`, where neither
`CleanScratch.ps1` nor a worktree removal reaches it; a tree git cannot resolve writes to its own
root and warns. Every goldens stage outside `-RegenGoldens` writes one `run` line carrying the
census once (`run`, `time`, `tree`, `commit`, `judged`, the count of shots the batch judged,
`broken`, the count that did not render, `gaming`, `memory`, `godots` and `gpu`, the nvidia-smi table), then one `shot` line
per move naming its `run`: `time`, `tree`, `commit`, `shot`, `verdict`, `pin`, `firstHash` (the
moved hash), `rerender`, `diff` and its fields `pixels`, `maxLevel` and `box` (`[x0, y0, x1, y1]`),
and `failures` (the run's `goldens-failures` folder). The verdict of a re-rendered Enhanced shot is
`flake`, `moved` when the re-render stayed off the pin, or `unrendered` when it timed out or
printed no hash; `deferred` is an Enhanced move whose re-render a deferral stopped, and `red` a
Faithful move, which is never re-rendered. Those two have no `rerender` and no diff fields, since
the stage measured no second frame. **A clean run writes its run line too**, so the ledger counts
the batteries that ran clean against the moves it records, and whether a shot flips more under
load than the clean runs ran under. The nvidia-smi table is the bulk of a run line (a run line is
about 0.5 KB without it and 5.7 KB with it), so it is read only for a run that records a move; a
clean run's load is its gaming mode, live reservations and CSVM Godots. At one battery an hour
that is about 4 MB a year. Each line is written whole under a machine-wide mutex, so two batteries
finishing at once neither lose nor interleave a line; an append that fails, or waits 30 s for the
mutex, prints a warning and never decides the stage. **`.\scripts\GoldenLedger.ps1`** prints the ledger's
move, run and clean-run counts, then the moves grouped by shot, most recent first, with its counts
per verdict, then its last moves (`-Recent N`, default 5), each with its region and its run's load
(gaming mode, live reservations, CSVM Godots, GPU processes). `.\scripts\GoldenLedger.ps1 -SelfTest`
checks the path and its fallback, the append from four concurrent writers, the mutex timeout, the
shot lines and diff fields of every verdict, the clean-run count and the summary against a private
file named by `CSVM_GOLDEN_LEDGER` (test-only). The code is `GoldenLedgerCore.ps1`, which takes no
parameters so that dot-sourcing it binds nothing in `RunTests.ps1`.

**The hitch stage is opt-in (`-Hitch`), not part of the landing gate**, because it never changes
the exit code: run it when landing a change to `HitchMonitor.cs`, `HitchSidecar.cs` or the hitch
tick in `Launch/FrameInstruments.cs`. **`-SkipHitch`** forces it off even when `-Hitch` is given, and `-Quick`
never runs it. A clean `--frames=180` launch should
stay silent and `--hitch-inject=50@300 --frames=310` should trip once on frame 300; it runs last so
its evidence is never taken beside another stage's load (LOG-13, PERF-12/13/14).

### The perf stage (`-Perf`)

**A duration here is a count of SIM frames, never wall seconds.** Each scenario runs
`--det --perf --no-vsync --mute` plus `--frames=N --screenshot=`, and the saved-shot line prints
`sim_frame=N` so the count is proved rather than assumed (every perf scenario runs a session, so
its captures are always sim-clocked). `--perf` reports
a `[perf] window …` line per 60 rendered frames and a `[perf] startup …` line that closes
arithmetically over the build; the script parses both.

**Scenario set** (`analysis/perf/scenarios.json`, whose `args` are the literal command a human
re-runs): `empty-stage` (no gamez, the control a world or clutter change must leave alone),
`c1-flight` (the only moving camera), `c2b-water`, `c4-terrain` and `c5-city`. Defaults are 300 sim
frames × 3 launches, overridden by `-PerfFrames` and `-PerfIterations`; `-PerfFilter` narrows the
set.

**Protocol and verdict.** The first launch of each scenario is discarded, because a cold file cache
*reshapes* a startup profile instead of scaling it (PERF-7), and each kept launch drops its first
window, which carries shader compilation. The record stores medians plus commit, `--dirty` flag,
GPU string, the launch's `"vsync"` mode and the **md5 of the loaded `CSVM.dll`** (METHOD-6).
**A paired A/B is the only verdict**: `-PerfLabel base`, flip the one line under test (METHOD-5),
rebuild, then `-PerfLabel change -PerfCompare base` prints the ratios, calling identical hashes a
noise floor.

**What is read and what is refused.** The verdict metrics are `render_cpu_ms`, `gpu_ms`, the counts
`draws` / `prims` / `nodes` and the startup phases, and a row is marked `*` only when it clears
**both** a relative band and an absolute floor, each this machine's own noise (PERF-9…PERF-11).
Every other recorded metric prints as awareness only, each because its own instrument is unfit for
a ratio (PERF-1, PERF-2), with the reason in the manifest's `notes`.

**Exit-code contract: 1 if any stage FAILED, 0 otherwise, and a skip is not a failure.** A missing
dependency and `-SkipUnits`/`-SkipEngine` report `SKIP` at 0 with a `not checked:` line, so "the
data was not there" never reads as "the check held". `-RegenGoldens` reports `REGEN`, never `PASS`.

**Worktrees.** Extracted data and Godot are both found through `CSVM_DATA_ROOT`, so
`$env:CSVM_DATA_ROOT = 'Z:\CSVM'; .\scripts\RunTests.ps1` from a worktree behaves identically to the
primary tree; without it the engine stage reports `SKIP` with the path it looked at. The unit tests
fall back to their own checkout, so a root holding no extraction skips the engine suites but *not*
the data-dependent units. The original's own files are found the same way, as
`<data root>/CrimsonSkiesGame`, unless **`CSVM_INSTALL_ROOT`** names an install folder, which beats
every other place for the engine and the tests alike (`Extraction/GameFileSource.cs`). The other
variable a scripted run may want is
`CSVM_TRACE_SISCRIPT=<node name>`, which makes `ScriptPlayback` log a `sitrace` line in the `anim`
category with that node's per-step pose, `dt` and step distance every tick.

Stray Godots are killed before the engine, golden, hitch and perf stages, **filtered to this tree's
project dir AND an argument only that stage's own launches carry** (SHELL-2): `--run-tests`, or the
`.scratch\goldens\` / `.scratch\hitchcheck\` / `.scratch\perf\` output paths. All quit by
themselves, so one still alive is stuck and ours; any other Godot here is left alone.

**All three scripts set `SDL_JOYSTICK_DIRECTINPUT=0`**, respecting a pre-set value, as the
controller-disconnect freeze workaround: Godot's bundled SDL hangs the main thread forever when a
>255-button DirectInput device disconnects, and disabling that backend removes the phantom views
while real pads keep working via XInput/HIDAPI. The variable can go once the bundled Godot's SDL
carries libsdl-org/SDL#15304 (SDL 3.4.4 or later); check `SDL_PrivateJoystickForceRecentering`
in its `thirdparty/sdl/joystick/SDL_joystick.c` for the `int i` counter, since a version number
alone is not proof.

## Exporting a release build

`CSVM/export_presets.cfg` (committed) holds one preset, **"Windows Desktop"**: release export,
x86_64, `embed_pck=true`, so a single `CSVM.exe` with the pck inside, plus the **self-contained**
.NET publish output beside it as `data_CSVM_windows_x86_64/`. The exported build resolves every root
to the exe's own folder: the optional copy of the game files lands there as `CrimsonSkiesGame\`,
and the build writes its logs to a plain `logs\`
beside the exe rather than to the `.scratch\logs\` a repo run uses (`Log.DirectoryFor` is the one
switch); F12 screenshots go to a `Screenshots\` folder beside the exe (`CaptureDirector.ShotDirFor`).
Per-user state is not in that folder by default: options, bindings, campaign profiles, scores
and custom planes are written to `%APPDATA%\Godot\app_userdata\CSVM` (Godot's `user://`). A
`portable.txt` beside the exe, or `--portable`, keeps them in a `userdata\` folder there instead
(`Utils/UserData.cs`).

**One-time template install.** The Godot export templates are user-global, not part of the repo's
pinned editor: extract the inner `templates/` FILES of `tools/godot-4.7-mono-export-templates.tpz`
into `%APPDATA%\Godot\export_templates\4.7.stable.mono\` (create the dir; do not keep the
`templates/` level).

**`ExportRelease.ps1` (repo root)** run with no parameters runs the whole Windows sequence: it checks the
export templates and the rest of the payload exist (named errors up front), empties `.scratch\export\`,
builds, imports headless, exports, copies the payload in beside the output, and zips the folder to
`.scratch\CSVM-v<version>-win64.zip`. That folder is cleared because all of it is zipped, and the
clear refuses to run if it holds a junction, since PowerShell 5.1's recursive delete follows one
into its target. In a worktree, which has no `tools\`, it takes Godot and SDL2 from the tree
`CSVM_DATA_ROOT` names, as `RunTests.ps1` does. A release carries no extractor and no Rust
build: the engine reads the game files itself.

**`-Linux`** is opt-in and leaves the Windows zip as it is. After the zip it exports the
`Linux/X11` preset into `.scratch\export-linux\`, stages the Linux payload (`packaging/MANIFEST.md`'s
Linux table) and packs `.scratch\CSVM-v<version>-linux-x64.tar.gz` inside WSL (`wsl -d Debian`),
since only a tar written on Linux can carry the executable bit: the files are copied into the
distro's own filesystem, given `0755` (`CSVM.x86_64`, directories) or `0644`
(everything else), and archived root-owned. The script reads the executable's mode back from the
archive and prints its SHA-256. A missing Linux export template or an unreachable WSL distro is a
named error before the Windows build starts; the one-time setup is `wsl --install -d Debian`,
whose image carries `tar`. The engine csproj sets
`InvariantGlobalization`, so the self-contained .NET runtime never loads `libicu`; without it, a
system lacking that library (the author's WSL Debian among them) aborts at startup with "Couldn't
find a valid ICU package installed on the system". `sandbox\LinuxRelease.ps1` checks the tarball
this writes (see "The Linux release check in WSL" below), and `PublishRelease.ps1` publishes
it beside the zip ("Publishing a release").

**`-MacOS`** is opt-in the same way and experimental. It exports the `macOS` preset headless into
`.scratch\export-macos\CSVM.zip`, a universal `CSVM.app` (arm64 and x86_64, with one
self-contained .NET runtime per architecture in `Contents/Resources/data_CSVM_macos_*/`). Apple
Silicon runs nothing without at least an ad-hoc signature. ⚠ Godot's built-in signer writes the
DER entitlements blob in a form the kernel cannot parse, so the app passes `codesign --verify` and
is still killed at exec (exit 137). The script therefore unpacks Godot's zip into
`.scratch\export-macos-stage\` and re-signs `CSVM.app` ad-hoc with `rcodesign` (pinned by
SHA-256, installed by hand into `tools\rcodesign\`), with the hardened runtime and the .NET
entitlements in `packaging/macos-entitlements.plist`. Ad-hoc signing needs no Apple account. The
app is not notarized, so the README tells the player to clear the quarantine flag with `xattr`.
The script zips the signed app with the payload (`packaging/MANIFEST.md`'s macOS table), copying
each file's Unix mode from Godot's zip, because Godot's zip writer is the one here that records
them. .NET's writer marks every entry as made on Windows, so the script sets each central
directory record's host byte back to Unix, without which a Mac unpacks the executable without its
execute bit. ⚠ Godot
builds the bundle in `<temp>\CSVM` and zips that whole folder, where test suites leave files, so the
export runs with `TEMP` pointed at a fresh folder and the script refuses a zip holding anything
outside `CSVM.app/`. The preset has no Shader Baker, since baking Metal pipelines needs a Metal
device, and Godot refuses an arm64 export unless `project.godot` imports ETC2/ASTC (the project
imports no texture, so the setting costs nothing). On macOS the exported build's root is the folder
holding `CSVM.app`, not the executable's `Contents/MacOS` (`Config.ExportRoot`), so logs,
screenshots and the game-file copy sit beside the app. The result is
`.scratch\CSVM-v<version>-macos.zip`, a local build for testing. The released macOS zip comes
from `.github/workflows/macos-release.yml` instead ("Publishing a release"), which exports on a
GitHub macOS runner with the Shader Baker on, so a Mac starts with its Metal pipelines baked, and
signs with Apple's own `codesign`.

**The version has one home: `application/config/version` in `CSVM/project.godot`.** Bump it there
and nowhere else. The engine reads it at startup for the log's first line and the menu's corner
stamp; the Windows export preset stamps it into the exe's file and product version, which is what
`application/modify_resources=true` in the preset is for (off, the export succeeds and ships an exe
whose Properties pane still names Godot's own template); and `ExportRelease.ps1` reads the key back
to name the zip. The script reads the stamp off the exported exe afterwards and throws if it is not
the version it started from, since nothing else about a missing stamp is visible. ⚠ The script
snapshots and restores `project.godot` around the export and is its only writer, the version is
read from that file, never written into it, and never stamped into the preset during a run.
The zip is built through `System.IO.Compression`, since `Compress-Archive` reports success after
writing nothing when a single file is locked.

**Which number to bump** is decided per release, against what changed since the last tag
(`git log v<last>..HEAD`), in the commit that is about to be published; builds between releases
keep stating the last released version, and `BUILD-INFO.txt` names the exact commit. The **patch**
number is for a release that only fixes, including a fix that brings behaviour closer to the
original; a player finds nothing new in it. The **minor** number is for a release that adds
something a player can see (a mode, a screen, an input device, a mechanic), which is where a
milestone lands; fixes shipped alongside a feature do not make it a patch. The **major** number is
the author's call that the remake stands in for the original end to end; until then the version
stays `0.x`, and afterwards a major bump is reserved for a change that breaks saved profiles or
replaces a subsystem wholesale. ⚠ A patch release never changes the format of anything written to
`user://` and never changes the network protocol, so builds that differ only in the patch number
read each other's profiles and can play in the same session. The network half is enforced at the
join: each lobby sends its major.minor of `BuildVersion` (`Net/NetBuildVersion.cs`), the host
refuses a mismatched guest through `SessionClosed` with both versions named, and the LAN games list
greys a game of another major.minor.

The payload is `packaging/MANIFEST.md`'s table, copied from its repo sources on every export, which
keeps it byte-identical (the tarball's text files as git stores them, LF; see below).

**`packaging/CSVM-VR.cmd` is the zip's VR launcher**, and its one script: `start` runs `CSVM.exe`
from the launcher's own folder with `--xr-mode on` ahead of the arguments it was given, so the
engine argument stands before any `--` (`docs/cli.md`, "Godot engine arguments"). A `.cmd` rather
than a Windows shortcut because a `.lnk` stores an absolute target, which an unzipped folder cannot
know. `.gitattributes` checks it out CRLF on every OS, which is what cmd reads. The tarball leaves it
out, since VR is the Windows build's alone. ⚠ Proving it never means running it against the real
exe: that starts OpenXR on whatever headset is attached. A stand-in `CSVM.exe` that writes its own
command line (compiled with `Add-Type -OutputType WindowsApplication`, so no window opens) beside a
copy of the launcher shows the arguments and the working directory it gets.

**`packaging/README.md` is the whole of what a downloader is told**, written for someone who found
the zip on the releases page and knows nothing else about the project: where the download comes
from and how to check its SHA-256 against the release page, the requirements including the renderer
floor below, choosing the game files and the optional copy on first start, the `logs\` and `user://` locations, what the other files
at the zip root are, and where a report goes. Four things in it restate facts that live in code or
in this file, and go stale silently when one of them moves: the renderer floor and the
`[perf] gpu=` line a below-floor machine writes, the log directory and the version on the log's
first line, the source screen's behaviour (`UI/Screens/SourceFlow.cs`), and the payload list. ⚠ **The author reviews it before
any release**, since outward communication is theirs; it is the one payload file that is not
finished when it is correct.

**`packaging/README-linux.md` is its Linux twin**, shipped as `README.md` at the tarball root. It
drops the Windows-only material (SmartScreen, Direct3D 12) and adds the
community-tested label, the Vulkan-only requirement, unpacking with the executable bits, where the
original game's folder comes from (a copied Windows install; the Wine and Proton prefix search is
untested), the settings folder under `~/.local/share/godot/app_userdata/CSVM`, and an "On Steam
Deck" section. It restates the same facts as the Windows README plus the install search places in
`InstallLocator`, and the author reviews it on the same terms.

**Two of the zip's files are about the build rather than part of it.**
`LICENSE-thirdparty.txt` carries the notices the payload's own contents oblige it to carry, which
`LICENSE` (CSVM, GPL-3) does not cover: the Godot engine linked into `CSVM.exe`, the engine's own
third-party components and the self-contained .NET runtime in `data_CSVM_windows_x86_64\`, plus
`pl_mpeg` and PromptFont; its header also carries the one line crediting
[TerranMechworks/mech3ax](https://github.com/TerranMechworks/mech3ax).
`packaging/BuildThirdPartyNotices.ps1` assembles it, reading every text out of the shipped artefact
rather than off a website: ⚠ the Godot Windows distribution and the export-template archive ship no
`LICENSE.txt` or `COPYRIGHT.txt` on disk at all, so the script runs the pinned editor headless over
a throwaway project in `TEMP` and reads them back through `Engine.get_license_text()`,
`get_copyright_info()` and `get_license_info()`; and the .NET half is `LICENSE.TXT` and
`THIRD-PARTY-NOTICES.TXT` from the `Microsoft.NETCore.App.Runtime.win-x64` NuGet pack the publish
draws from, not the machine-wide `dotnet` install, which is usually a newer build.
The file's header states the Godot build, the .NET runtime version and the runtime pack it was
assembled for, and `ExportRelease.ps1` re-checks all of them against what it is packaging, so a
stale notice is a build failure rather than a wrong claim inside a shipped zip. Regenerate when
one of them throws.

**The tarball ships its own notice**, `packaging/LICENSE-thirdparty-linux.txt` under the same name
`LICENSE-thirdparty.txt`, written beside the zip's by `BuildThirdPartyNotices.ps1 -Linux` (which
rewrites both). Its .NET half is the `Microsoft.NETCore.App.Runtime.linux-x64` pack of the same
version. The Godot sections are the editor's, which is valid because the engine compiles its
licence tables from one `COPYRIGHT.txt` on every platform; the script runs the Linux template's
`--version` in WSL and refuses a template of another build. Neither notice may name the other
platform's runtime pack or file names: the script, `ExportRelease.ps1` and
`sandbox\LinuxRelease.ps1`'s payload stage each refuse one that does, so the zip's notice cannot
ship in the tarball. Neither notice has an SDL section; the zip carries SDL's own licence as
`LICENSE-SDL2.txt`, and the tarball ships no SDL2.

**The tarball's text files are LF.** Git stores every payload text file LF and `core.autocrlf`
checks it out CRLF, so the zip, a plain copy, carries CRLF, the Windows convention. The Linux
staging marks its text rows (`README.md`, `LICENSE`, `LICENSE-thirdparty.txt`)
`Lf` in `$LinuxReleaseFiles` and drops the CR of every CRLF pair as it copies them, which gives the
committed bytes (`git hash-object` of the source equals `git hash-object --no-filters` of the staged
copy); `BUILD-INFO.txt` is written LF. This is done at staging rather than by a `.gitattributes`
`eol=lf` rule because `LICENSE` also ships in the zip, and a rule would change
what every worktree checks out. `sandbox\LinuxRelease.ps1`'s payload stage fails any top-level
tarball file without a NUL byte that contains a CR.

`BUILD-INFO.txt` is the one payload file generated rather than copied, because what it states is
different on every run: the CSVM commit the executable was built from, with whether its worktree
was clean. The export records that qualifier instead of refusing on it, since building off a dirty tree is the
normal development case and only a published binary makes a false source-correspondence claim to
anybody; `PublishRelease.ps1` is where a qualifier becomes a refusal.

Two filters in the preset are required.
`include_filter="data/*.json"` keeps `stock_loadouts.json`/`effect_pools.json`, non-imported
resources the default export silently drops, without which every plane flies unarmed; their loaders
read them through `Godot.FileAccess` rather than `GlobalizePath` plus System.IO, which is what
makes the pck copies reachable. ⚠ `exclude_filter="config.json"` keeps the dev box's personal
tuning override out of every build. Smoke-test an export from a **bare folder** with a **foreign
CWD** and no `CSVM_DATA_ROOT`; either can mask a broken default root.

## Publishing a release

**Before the publish, run `.\scripts\RunTests.ps1 -Release`** on the commit to be released: the
complete battery plus the release-only golden shots, which no other run checks. `PublishRelease.ps1`
does not run it and does not check that it ran.

**`PublishRelease.ps1` (repo root)** is the publish, from one run: it reads the version from
`CSVM/project.godot`, runs `ExportRelease.ps1 -Linux`, checks the zip and the tarball that came
out, computes their SHA-256s, creates the annotated tag on the commit that was built, pushes it, and
creates the GitHub release with the archives as its assets. Every release carries three
platforms, so publishing needs the WSL Debian distro that `-Linux` above describes. The macOS zip
is built by `.github/workflows/macos-release.yml`: the script dispatches it on the built commit
before the local export starts, waits for it after the Linux check, downloads the zip, and reads
its `BUILD-INFO.txt` like the other two. The runner checks the commit out from origin, so the script
refuses a HEAD that is not on `origin/main`: push main before publishing. The pre-release flag
stays off, because a build that is hidden from the repository's Latest badge is not the one a
visitor lands on. Because the tag, the executables' stamped version, the archives' names, the
published checksums and the notes all come out of that single run, none of them can disagree with
another.

Each archive is uploaded twice: under its versioned name, and as a byte-identical copy named
`CSVM-win64.zip`, `CSVM-linux-x64.tar.gz` or `CSVM-macos.zip`, staged in `.scratch\latest\`. GitHub serves
`releases/latest/download/<name>` from the release marked Latest, so a link to a version-free name
always fetches the newest build; the Lutris install script follows the latest release that way. The
notes say the copies share the published checksums.

`-NotesFile` supplies the prose that goes above the generated sections; the script writes the
verification and provenance sections itself, so the file never states a checksum or a commit of its
own, and it refuses a notes file that does. The generated text restates `BUILD-INFO.txt`'s
commit as a link, so the release page and the archive give the same account of what was built.
`-DryRun` runs every check and the export and stops before the tag. `-TagSuffix rehearsal`
publishes under `v<version>-rehearsal` instead: a real tag, upload and release to exercise the whole
path, deleted afterwards with the `gh release delete ... --cleanup-tag` command the run prints, so
the release version's own tag is still minted exactly once. `-Yes` skips the confirmation prompt,
which is otherwise the last point at which the tag and the upload can be called off.

**The Linux tarball** goes into the same release as the zip: one tag, two assets. It gets the
zip's checks (it exists and
postdates the run; its `BUILD-INFO.txt`, read out of the archive with Windows' own `tar.exe`, names
the commit and records no qualifier). Then `sandbox\LinuxRelease.ps1` runs in full on the tarball
(see "The Linux release check in WSL" below), and a failure ends the run before the tag with nothing
created. The tree and `HEAD` re-check comes after that check, so it covers its minutes too. The
generated notes then list both downloads with their sizes and SHA-256 (`Get-FileHash` for the zip,
`sha256sum` for the tarball), link the Linux README's "On Steam Deck" section at the tagged commit
rather than restating it, and name both executables under the commit;
the tag message carries both checksums and `gh release create` uploads both files. The Windows
Sandbox run (`sandbox\PublicRelease.ps1`) is not part of the publish; it is run by hand.

**What it refuses.** A dirty CSVM worktree, since the release says the zip was built from a commit.
The commit needs no pushed-check of its own because pushing the
tag publishes it, though the script says so when `HEAD` is on no remote branch, since a reader who
opens the branch expects to find the release's commit in its history. It also refuses a `BUILD-INFO.txt`
that records a dirty source, an existing release, and a tag that already exists either
locally or on the remote. ⚠ **A tag is never re-pointed**, which is why there is no `-Force`: it is
the source correspondence for binaries that may already be downloaded, and nothing on the
downloader's machine says it moved. The way to correct a bad release is another version, not another
meaning for this one. The tree and `HEAD` are re-read after the export for the same reason, since a
build takes minutes and an edit landing during one would tag a commit that is not what was built.

**`gh` must be installed and authenticated** (`winget install GitHub.cli`, then `gh auth login` with
the `repo` scope). ⚠ A shell started before the install does not have `gh` on `PATH`, so open a
fresh one; the script looks in winget's install locations before giving up, which is what keeps a
long-lived agent shell working. Every `gh` call passes `--repo` explicitly rather than letting it
infer the repository from the working directory, and the upload passes `--verify-tag` so `gh` cannot
invent a tag of its own when the push has not happened. ⚠ A `gh` or `git` call whose failure is a
normal answer, such as asking for a release that does not exist yet, goes through the script's
`Invoke-Probe`: PowerShell 5.1 turns a native command's *redirected* stderr into a terminating
`NativeCommandError` under `$ErrorActionPreference = 'Stop'`, so `2>$null` around one of those ends
the run instead of answering the question.

## Clean-machine runs in Windows Sandbox

**`RunSandbox.ps1` (repo root)** runs a release zip on a machine that has never seen this project.
It stages `.scratch\sandbox\<timestamp>-<vgpu|novgpu>\` with an `input\` folder (the zip plus the
driver script, mapped read-only) and a writable `output\`, writes the `.wsb`, starts Windows Sandbox
on it and waits for the driver's `done.txt`. `-NoVGpu` is the below-the-floor machine, `-MemoryMB`
its memory, `-MapReadOnly` adds host folders the zip does not carry (a retail install, mapped as
`CrimsonSkiesGame`), `-Networking` gives the guest a network (off by default; the SmartScreen verdict on an
unknown download is fetched, so a run that records that prompt needs it), and `-Driver` chooses what
runs inside, so a later item can supply its own procedure without rebuilding the harness. The drivers
share `sandbox/SandboxCommon.ps1`, copied in beside the driver and dot-sourced by name: the step log,
the window census, screenshots, the machine facts and the watched launch of `CSVM.exe`. Everything
the run produced stays on the host in `output\`: screenshots, both streams, the build's own `logs\`,
a line-by-line `steps.log` and `summary.json`.

**`sandbox/RendererFloor.ps1`** is the driver that answers "what does this machine do with this
build". It unzips to `C:\CSVM`, launches `CSVM.exe` the way a recipient double-clicks it, records
every window and dialog it sees (title, class, owning process and child-control text), screenshots
at eight seconds and at the end, copies `logs\` back, and reports the renderer from the build's own
`[perf] gpu=` line. A launch counts as reaching the game only if it drew its own window, put no
dialog on screen, wrote a log and was still running when the watch ended; when the plain launch does
not, the driver repeats it with `--rendering-driver d3d12`, with `--rendering-method
gl_compatibility` and with `--rendering-driver opengl3`, so a fallback that does work becomes a
documented troubleshooting line rather than a guess. With an install mapped as `CrimsonSkiesGame`
it also flies a chapter with `--no-vsync`, because whether a machine renders a menu says nothing about whether it
can fly.

**`sandbox/PublicRelease.ps1`** is the driver that follows `packaging/README.md` literally on a zip
carrying the mark of the web, with a retail install mapped in (`-MapReadOnly`). The zip is copied
into Downloads as a browser leaves it, unzipped through the shell's own copy engine so the mark
propagates to the files inside, and then each double-click the README names is done twice: once
through Explorer, which is where the security prompt appears and is recorded, and once as a plain
process, which is what "Run anyway" leads to. `CSVM.exe` is started before it can find the game,
for the screen that asks for the game files; the README's Copy, then play runs as
`CSVM.exe --headless -- --copy-game-files=<install>` on the mapped install (the picker needs a
click a script may not give, and both run `GameFileCopy`), which lands the files in
`CrimsonSkiesGame` beside `CSVM.exe`; and the menu and a C1 flight read that copy in place. The
summary records the mark on the zip and on the unzipped files, the copy's time, file count and
size, the save folder, and each launch's windows and dialogs.

What the rig had to learn, none of it visible in a failed run:

- ⚠ **The element is `<vGPU>`.** A `<VGpu>` spelling is ignored without an error, and the run then
  measures a machine with the host's GPU passed through, which is not a floor test at all. The check
  is the guest's own hardware, which the driver records first: below the floor it has only the
  "Microsoft Remote Display Adapter" and no registered Vulkan ICD, and with the vGPU on it has the
  "Microsoft Virtual Render Driver" and the host card's Vulkan.
- ⚠ **Ask the person to close the sandbox window; never close it from a script.** Killing the
  processes wedges the Container Manager until an elevated `Restart-Service CmService -Force`; the
  window ignores a posted close; and an Alt+F4 is delivered into the guest, or, when the raise the
  script asked for is refused, into whatever window the person was working in.
- **One session at a time.** A second session started while one is live comes up with no mapped
  folders and no driver, so nothing runs and nothing is written. The process to test for is
  `WindowsSandboxRemoteSession`.
- **WMI is access-denied to the sandbox account**, so the machine facts come from the display-class
  registry key rather than from `Win32_VideoController`.
- **The engine's flags are user args, so a scripted run passes them after a bare `--`.** Before it
  they reach Godot, which ignores them, and a `--fly` silently becomes a plain menu launch.
- **The logon command can fire before the mapped folders mount,** so it polls for them, and its
  console is invisible, so it redirects. That redirect is still buffered when the session ends, which
  is why the driver appends `steps.log` line by line and reads its own `summary.json` back off the
  share before saying it finished. The append opens the file with every share flag, because a host
  that tails the log while the guest writes it otherwise makes every later append fail silently.
- ⚠ **A file carrying the mark of the web is not double-clicked with `Start-Process`.** ShellExecute
  does not return until the security prompt is answered, so the driver hangs there, and a prompt
  raised from a hidden helper process never reaches the screen at all. The driver hands the file to
  `explorer.exe`, which returns at once and shows the prompt where a person would see it.
- **CIM is access-denied to the sandbox account too**, and `Get-NetAdapter` throws a terminating
  error through `-ErrorAction SilentlyContinue`, which empties every machine fact gathered in the
  same expression. Network presence is read from `NetworkInterface.GetIsNetworkAvailable()`.

**The renderer floor, as observed.** The build does not refuse to start without Vulkan. On the
below-floor machine Godot reports `Required Vulkan instance extension VK_KHR_surface not found`,
then `Your video card drivers seem not to support Vulkan, switching to Direct3D 12`, and runs
Forward+ on Direct3D 12's `Microsoft Basic Render Driver`, which is the WARP software rasterizer.
No error dialog appears at any point, and nothing has to be passed to reach that fallback. The menu
and the no-game-data screen render normally. A flight does not: loading a chapter fills the software
device, `buffer_create` fails with `0x8007000e` (out of memory) tens of thousands of times, and the
process dies of an access violation (`0xC0000005`) about fourteen seconds in, leaving no window and
no message. Guest memory is not the constraint, since 8 GB and 16 GB fail identically. So the floor
is a GPU with a working Vulkan or Direct3D 12 driver. What a machine below it shows a player is the
boot card and then nothing: with game data present the intro film's first 4 MB vertex buffer fails
with `DXGI_ERROR_DEVICE_REMOVED` (`0x887a0005`) and the process dies of the same access violation a
few seconds in, before any menu. Only the no-game-data screen survives on that machine, so a menu
observed without data says nothing about the floor.

## The Linux release check in WSL

**`sandbox/LinuxRelease.ps1`** is the Linux sibling of `sandbox/PublicRelease.ps1`, run on the host
rather than inside a sandbox: it drives WSL Debian over the tarball `ExportRelease.ps1 -Linux`
built (`-Tarball` names another) and the author's install (`CrimsonSkiesGame\` under this tree or
the one `CSVM_DATA_ROOT` names; `-Install` names another). It fails on any failure and prints
RunTests.ps1-style stage lines and one verdict. Three stages, each run even when an earlier one failed, where it still
can:

- **payload**: the archive's listing against `packaging/MANIFEST.md`'s Linux table, read from that
  file rather than restated: every named entry present (a folder name must hold a file, a name
  with a `*` must match one), nothing
  at the root the table does not name, `CSVM.x86_64` at `-rwxr-xr-x`, the
  notice stamped for the Linux payload, and no carriage return in any top-level text file (a file
  with no NUL byte).
- **copy**: the unpacked `CSVM.x86_64 --headless -- --copy-game-files=<install>` into a fresh data
  root, the source screen's Copy, then play, which must exit 0 and leave the copy's `ZBD` folder in
  `<data root>/CrimsonSkiesGame`. A missing runtime file in `data_CSVM_linuxbsd_x86_64/` fails the
  launch.
- **engine** (skipped by `-NoSuites`): `--run-tests=shard:<i>/<n>` over that same root, whose game
  files every session reads in place, in `-Shards` processes (default 6, the alone suite taking one of them), shard `k` with
  `--net-port-base=30000 + (k - 1) * 100`, below Linux's ephemeral range. The suite list is the harness registry's and the division is `analysis/engine-suite-weights.json`,
  copied in beside the exe where the harness looks for it; the merge refuses a missing report, a
  suite run twice, a coverage short of the registry, and an unexpected engine error line.

Everything in the distro sits under `~/csvm-linux-check`, wiped when the next run starts, with
`XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME` set per process inside it, so no run
touches the distro user's `~/.local/share/godot` and parallel shards share no `user://`. The
listing, logs, reports and each shard's engine log are copied to `.scratch\linux-check\<timestamp>\`.
`PublishRelease.ps1` runs this check on the tarball it just exported and stops before the tag
when it fails.

What the check had to learn:

- ⚠ **The engine flags go before the bare `--` and the game flags after it**, as everywhere else;
  without the `--` an export ignores `--run-tests` and boots the menu.
- **No `--log-file` is passed.** Each process logs to its own `user://logs/godot.log` and the
  harness screens that. `Environment.GetCommandLineArgs` does not carry Godot's own flags on Linux,
  so `Launcher.EngineLogFileArg` reads `/proc/self/cmdline` there instead.
- **Some suites cannot pass headless on any platform.** They read back what only a renderer or a
  display produces (mesh and MultiMesh instance data, viewport pixels, windows and screens).
  `analysis/headless-limits.json` lists them with the reason each fails (`headlessOnly`), beside
  the engine error lines only a headless process prints (`headlessEngineErrors`); the script
  reads them as `$HeadlessOnly` and `$HeadlessEngineErrors`, and `RunCiSuites.ps1` reads the same
  file. The same
  suites and the same error counts come out of the Windows export run headless, which is how an
  entry is admitted: a suite that fails on Linux alone is a Linux bug and never goes on the list.
  Listed suites still run, and one that passes is reported so a stale entry is seen.
- ⚠ **The shards run on the safe render thread (`--render-thread safe`).** Godot 4.7's headless
  dummy renderer keeps its mesh, material and texture RIDs in tables that are not thread-safe, and
  the project's separate render thread allocates them on the calling thread while the render
  thread initialises, reads and frees them. On the separate thread every full run logs null mesh
  and material errors (`mesh_get_surface_count`, `material_set_shader`, `update_end`), wrong or
  uninitialised RIDs, intermittent network-suite failures and a crash at exit in some shards; on
  the safe thread it logs none, and the Windows export run headless behaves the same. The fix is
  upstream in godotengine/godot#121958 (milestone 4.8, not in 4.7.2), so the flag goes on that
  upgrade. The render thread's hand-offs stay covered by the windowed battery, which uses the real
  renderer's thread-safe tables.
- **The suites read the player's zips-only tree, where the Windows battery reads unpacked
  folders.** A texture archive refuses a read after `Dispose` in both shapes alike, so a read of a
  closed archive fails the battery as it would fail here, rather than passing on the folders alone.
- ⚠ **A shard that exits with a signal after writing its report fails the stage.** A render
  instance still alive at exit (a mesh instance on a node nobody freed) crashes an exported build in
  its teardown, on either platform: 139 or 134 on Linux, `0xC0000005` or `0xC0000374` (heap
  corruption) from the Windows export. The editor survives the same leak and prints
  `Pages in use exist at exit in PagedAllocator` on stderr, which `RunTests.ps1`'s engine stage
  fails on, so the battery sees the leak before an export does. A player's quit takes the same
  teardown, which is why the check does not trust the report here.
- One-time setup in WSL Debian: `sudo apt install libfontconfig1`. Godot's Linux build loads it for
  system fonts and logs an engine error on every lookup without it; players' systems have it, a
  minimal WSL Debian does not, and the script refuses to start without it. The goldens are not run,
  since WSL cannot render them.

## Vegetation models (`MakeVegetationModel.ps1`)

The 3D look-alikes of the vegetation cards are generated by Blender Python scripts run headless in
Blender 5.2 (the LTS line, the version the cloud puff renders already use), never with a Blender
window and never with the blender-mcp tools, which drive the user's live Blender.

- `CSVM/data/vegetation_models/<species>.py` is one generator per card species, named after the
  card's model without `.flt`; `veg_blender.py` beside it holds the shared scene, export and render
  code and the conventions. Geometry is built with `bmesh` and the texture is drawn in the script
  with numpy, so nothing needs a download (Sapling Tree Gen is an extension since Blender 4.2 and
  ships with none of the installed versions). Species that share a builder keep it beside
  `veg_blender.py`, and each species' generator holds one card species' numbers (silhouette,
  shape and colours, the cards per chapter) and calls it: `veg_palm.py` builds `palmtree1`,
  `palmtree2` and `palmtree3`; `veg_fir.py` builds `firtree1`, `firtree2`, `dougfirtree1` and
  `spruce` (a numbers key it leaves out takes `firtree1`'s value; `colours` may be a dict per
  chapter); `veg_bush.py` builds `bush1`, `bush2`, `brush2` and `brush4`; `veg_rosette.py`
  builds `brush1`; `veg_tussock.py` builds `brush3`. A module named `veg_*.py` is a helper, not
  a species, and is never passed to `-Species`. `canopytree.py` builds C3's crown model and its
  two sibling shapes (`canopytree2`, a tall emergent, and `canopytree3`, a broad low crown), which
  stand over the painted jungle canopy where no card exists: crowns with no trunk, their pivots at
  their lowest points, each rendered beside a 12.8 m swatch of `forest1` (one repeat of the
  painted canopy) in place of a card. `plainstree.py` builds the Plains' own trees under `PLAINS/`,
  which no card meets either: `cedar` (stacked ragged cones on a short trunk, a shelterbelt's outer
  rows) and `deadtree` (a grey trunk forking into bare limbs and twigs), each with a `_far`
  stand-in (one cone; the trunk and first limbs, drawn from the same limb list) on one atlas, and
  `cottonwood` with `cottonwood_far`, `citytree.py`'s builders (imported, its `main` runs only as a
  script) at a broader crown in pale dusty olive on an atlas of its own. Its
  files were written under Blender 5.3 (`-Blender`), as the farm-town models were.
  `appalachiatree.py` builds the ridge-and-valley forest under `APPALACHIA/`, seven species (oak,
  maple, hickory, poplar, pine, hemlock and a dead chestnut snag) in three tiers each: a `_hero` near
  model with a branched skeleton and a crown of alpha-tested leaf-cluster cards, a middle model
  under the species' bare name, and one `_far` stand-in, a lumpy cap with no trunk. The broadleaf
  textures are neutral grey and take their crown colour from a per-instance tint; `palette.json`
  beside the models lists each species' share, where it grows, its models by tier, its tint stops
  with their weights, and the atlas quarter that holds the wood, which a tint must leave alone.
  Its snags are weathered grey-brown with grain streaks and cracks, their limbs a step darker
  (`SNAG_BARK`, `snag_bark`). A rerun wipes every `.glb.bin` in its output folder, the baked
  stand-ins included, so to change one species run it with `--out` on a scratch folder and copy
  that species' files across.
- `impostors.py` bakes each species' forest stand-in, `<mid>_imp.glb.bin` beside its models, from
  its hero model: a hexagon of side cards and a level card (14 triangles) carrying the crown's
  neutral albedo and alpha from six sides and from above, the top view closed between leaf
  clusters so a canopy seen from above has no holes. Run it headless as
  `blender -b --factory-startup --python impostors.py -- [--out DIR] [--px 256] [--only SPECIES ...]`;
  `--only` bakes the named species and leaves the other files' bytes alone.
- `canopytile.py` renders `canopy_tile.png.bin`, the forest canopy surface's leaf picture (crowns
  seen from above, tiling), from the middle-tier models at the palette's shares. `GeneratedForest` reads its light and shade
  only; the crown classes give the colour.
- The output is `CSVM/data/vegetation_models/<chapter>/<species>.glb.bin`, committed beside its
  generator: GLB bytes under the `.bin` extension, so Godot imports nothing, no `.import` file
  exists, and the export's `data/*.bin` filter packs it. `Mech3/VegetationModels.cs` loads it at run
  time with `GltfDocument.AppendFromBuffer` and draws it on its card's stamps near the camera. A rerun writes it byte
  for byte the same under the same Blender build; the exporter writes its own version into the
  file (`Khronos glTF Blender I/O v5.2.<n>`), so a Blender update changes those bytes alone. Keep
  the committed file when nothing else moved. A generator writes one file per chapter in its
  `CARDS`; where the chapters' cards are one species at one size (the palms on C2 and C3,
  `dougfirtree1`, `bush1` and `bush2` on C1 and C1B), the files are identical. Where a chapter's
  card is the same picture at another width and height (C4's firs), its entry builds the model
  to that card, so the silhouette follows the card rather than a uniformly scaled model. Where a
  chapter's card is the same picture in other colours (`spruce` on C2 and C4), its entry takes
  its own colours and writes its own bytes.
- Conventions: metres, the pivot at the trunk base on the ground, Y up in the GLB (Blender's Z up,
  converted by the exporter), the height of the card it replaces, one mesh with one alpha-masked,
  double-sided material on one texture atlas, and normals bent out from the trunk axis so the
  crown shades as a volume. The chapter folder exists because one model name carries different
  cards per chapter (`firtree1` is 10 x 18 m on C1 and 10 x 13 m on C4).
- **The clump tiles** (`veg_blender.clump_render`), for a species that draws as forest mass (the
  firs, `spruce` and `canopytree`; the palms, bushes and brushes do not, and write none), sit beside the model: `<species>.clump.png.bin`,
  `<species>.clump.side.png.bin` and `<species>.clump.json`, the far forest's tiles for that card
  ([formats/model-packs.md](formats/model-packs.md), "Clump tiles"). Each tile is a group of the
  generator's `clump_trees` count of the model's trees (2 to 4), laid out as `CanopyClumps` composes
  a tile: 24 m wide at 10 px a metre, as tall as the card's tile, strata across the width, each tree
  at 0.85 to 1.1 of its size, turned at random, and up to 16 m deeper and 8 m higher toward the back.
  It is rendered orthographic from the side in EEVEE at four times that size and averaged down, the
  alpha cut at 0.5, under the sky and a sun from above the camera, so neither side is lit (the game
  adds the sun side). A second render emits each tree's offset from its own trunk for the side map.
  The generator's `clump_grade`, one per chapter, scales the colour per channel so the tiles' mean
  sits on that chapter's card's, which draws unlit to 1 km before the clumps take over. The PNGs are written by the script's own
  encoder with no time chunk, and a rerun writes all three files byte for byte the same.
  `canopytree.py` writes one strip for its three shapes through `clump_render`'s `stand` hook: each
  tree a shape by a draw, a filler or an emergent at the near crowns' scales, spread by its own
  width, sunk so its top stands `ModelRiseM` over a holdout ground plane, which cuts the sunk parts
  and hides a deeper row's foot, and tinted per crown as the game tints a near crown (its object
  colour multiplied onto the texture for the strip render alone). Its `elevation` tilts the camera
  30 degrees down over a footprint 4 m behind the tile's foot and stretches the frame vertically by
  1/cos through the pixel aspect, so a vertical card shows the crowns' tops as a camera at that
  pitch sees them (a fir's tile is a side view; a crown's side is a sliver). Its grade is one: the
  game grades the strip to the crowns' mean at load, as it grades the models.
- **Nothing traced from the original's textures goes into a model.** The original card appears
  only in the comparison render: its texture on a quad at its real size beside the model, unlit
  as the game draws it, under the same orthographic camera and sun, from eye level (`_side`) and
  from 35 degrees above (`_above`), plus the model's atlas on its own (`_atlas`), and the clump
  strip on grey (`_clump`) with its side map (`_clump_side`). These go to `.scratch/vegetation/`
  and are never committed. The card's pixels never reach a clump tile; `clump_grade` is a number
  chosen against the card's mean colour.
- **The renders judge shape and brightness, not hue.** They light the model under a sky, while the
  game draws it unlit and grades it to its card by brightness alone, so a palette tuned until the
  render matches the card draws yellower in game. A generator's frond and needle colours are numbers
  set against the card's crown texels per brightness level and judged in a game capture beside the
  card. A colour change that alters how many random
  draws the texture takes (a highlight's odds, a leaflet count) also moves the geometry, which shares
  the generator's random stream; check the printed size against the committed one.

`.\scripts\MakeVegetationModel.ps1 -Species firtree1 [-Chapter C1] [-NoRender]` regenerates one species
and its clump tiles, prints its triangle count, size, output paths and, with the renders, the
tiles' mean colour, and leaves Blender's log in
`.scratch/vegetation/<species>.log`. The card is read from `extracted/` under `CSVM_DATA_ROOT`,
else the tree, else the main checkout, and the generator stops if the card's size differs from
the one it was built for. The script launches no Godot.

## City models (`MakeVegetationModel.ps1 -Folder city_models`)

The Enhanced look's C5 buildings are generated the same way, headless in Blender 5.2, from
`CSVM/data/city_models/`: `c5.py` holds each building kind's measured hull and its near variants,
`city_blender.py` the shared builder and the file conventions, and `city_atlas.py` the facade atlas
painter and its layout (numpy only, so the analysis scripts import it).

- A kind's hull is a profile of horizontal sections from the base up, measured from the original
  mesh by `analysis/city-hulls/tiers.py`; the generator reads no game file. A building that stands
  turned in its mesh frame (the `cblock2`, `cblock3`, `cblock5` and `cblock6` kinds, at 45 degrees)
  is measured turned back (`tiers.py --turn=45`), built in its own frame and turned again on
  export. A band between unlike sections, which a stack of rectangles cannot hold (ridged wings
  with gable ends, a hipped skirt round a notched plan, twin pyramids), is built by the hull's
  `bands` entry (`city_blender.hip_band`, `c5.py`'s `pyramids`). The far box is that profile
  alone, plus any measured part a profile cannot hold (a chimney, a roof light, `cb07b`'s open
  frame, the roof billboards of `cb22` and `cb23`). A near variant is the profile or its own
  profile of the same hull, with
  parapets, a set-back top floor, light wells, a crown stepped in or reshaped, a pitched roof cut
  to a flat walk, dormers, street awnings, and roof dressing (water tanks, bulkheads, machine
  rooms, vents, chimneys), inside the plan's margin: at most about 3 m in from the original's
  surface, at most about 4 m above it, nothing past it sideways. `analysis/city-hulls/margin.py`
  measures the three per mesh; it reads the original as a height field, so an awning counts as
  solid to the ground and a light well cut beside one reads deeper than it is.
- The output is `CSVM/data/city_models/C5/<model>.glb.bin` per kind (mesh nodes `near0` to
  `near3`, two to four by how often the shape is placed, and `far`, one material whose `baseColorFactor` grades the far box's mean atlas colour to the
  original's mean unlit colour, its painted lit windows left out because the engine lights the
  windows itself), `facade.png.bin` (the atlas, sRGB) and `facade_ids.png.bin` (per texel the window
  id, the floor within the tile and the glass weight). The export's `data/*.bin` filter packs them
  as it packs the vegetation models. A rerun under the same Blender build writes every file byte
  for byte the same.
- `TEXCOORD_0` is facade tile coordinates (8 m tiles, two 4 m floors): on a wall u runs left to
  right along the wall plane with a whole-number offset per plane, so every window column of a
  building has its own integer u, and v is height over 8 m. Every facade row has an even bay
  count, so all four rows of a family have a pier every 4 m (`city_atlas.grid_m`). A plane holds
  a whole number of those 4 m bays between its ends, stretched by at most 10 %, or else centred
  with a solid strip at each end; a wall end inside a plane that falls off the grid is a solid
  strip too, so no window is cut at a corner whichever row the shader picks. The near variants'
  set-backs, light wells, low ends and attics stand on the grid, which leaves solid only the
  2.5 m sides of light wells and notches and the ends of the long-side set-backs under `cb12b`'s
  and `cb14c`'s roofs. A dormer front is 2 m wide and shows one 2 m bay from a tile edge: one
  whole window of every walk-up row, off centre in the paired row. `cb02a`'s L-steps stand on its
  grid, 1.33 m in from the measured 5.3 m. `py -I analysis/city-hulls/corners.py` checks every
  windowed wall edge of the shipped models against every row's bays (`--strips` lists the solid
  strips). `TEXCOORD_1` is (family, surface class:
  0 wall, 1 roof, 2 light metal, which the shader takes ungraded so posts and rails stay pale on a
  dark building, 3 cornice, the light metal cell ungraded and brightened by
  `CityModels.CorniceGain`, 4 board, whose `TEXCOORD_1.x` is the board's format instead of the
  family). The walk-ups under a tile roof (`cb12`, `cb13`, `cb15`, `cb16`) wear a
  0.6 m cornice line at the top of the wall under every roof edge and eave, after the bright line
  along the originals' dentil cornice (`c5.py`'s `CORNICE_M`). A gabled kind maps its gable ends onto the wall's solid band. The six families
  are grey stone and brick walk-ups, warm and dark office towers, and the two walk-ups again under
  a brown tile roof, their rows in wall colours of their own (`TILE_WALLS`) held to the first two
  families' mean, so their grades stand. The shader recolours a tile roof per building
  (`CityModels.Roofs`). `city_atlas.py`'s docstring gives the cell layout and the ids encoding.
- The boards (surface class 4) fill the atlas's free strips under the families and right of the
  metal cells, ungraded: six landscape posters (12 x 6 m boards) and four portrait ones
  (5.9 x 8.86 m), the shader picking one per building from its seed so the near model and the far
  box agree, a plank back and a red brick gable, which tile. A poster's face is the one the
  original's poster faces, both faces on `cb23`'s single board, and the other face is the back.
  The posters are ours: block lettering and plain shapes (a plane, a propeller, a shield, rays,
  stripes, a skyline) over companies the game's own text names (`ui_strings.json`: Blake
  Aviation, the Tornado engines, the Achilles Armor Company, and the plane and engine makers
  Hughes, Wright, Bristol, Ford and Colt) and two plain words. At run time the chapter's own
  posters (`poster02` and `poster04` landscape, `poster03` portrait) join the draw with an equal
  chance: `CityModels` copies them from the textures the game loads into empty strip cells of
  the atlas image, so the committed atlas holds none of them. `CityModels.PosterGain` lifts a
  poster to the original's lit poster on a night frame. `cb17a`'s gable ends take the brick cell
  at the original gable texture's unlit mean colour, since another family's solid band under the
  kind's grade came out about 2.5 times too dark.
- The `det` dressing (`c5.py`'s `DRESSING`) is a model file per dressing kind like a building's,
  with one near node and a far node, its pieces at the places measured on the original and its far
  node at the original's triangles: street awnings in light metal, fire escapes as dark plates for
  the flights and landings with a lattice band along each flight and a rail over each landing, roof
  boxes and vent stubs, a ledge ring, and a lattice mast. The near node adds the flat pieces'
  undersides. The lattice is the board format 4, our own truss drawn as light metal on black;
  a file whose material is named `*.cutout` draws through `CityModels`'s cut-out shader, which
  discards its black. `analysis/city-hulls/margin.py` checks a dressing model by its box: within
  the original's grown by `DET_TOL` (0.05 m).
- Nothing from the original's textures goes into a model or the atlas: the facade families are
  drawn after what the originals show, and each kind's grade is a number set from the original's
  mean colour of its texels at or below `UNLIT_LUMA`, as `analysis/city-hulls/census.py` measures
  it (its `unlit colour` table).

`.\scripts\MakeVegetationModel.ps1 -Folder city_models -Species c5 -NoRender` regenerates the atlas
and every kind, printing a `CITY` line per kind (triangles per mesh, family, grade); Blender's log
is `.scratch/vegetation/c5.log`. With `CSVM_DATA_ROOT` naming a checkout that holds `extracted/`,
`py -I analysis/city-hulls/margin.py` prints the margin per mesh and
`py -I analysis/city-hulls/preview.py <dir outside the repo>` draws the originals beside the
models, the atlas and a night mock; with model names after the folder it draws only those shapes,
each original beside every near variant and its far box (`--exposure=K` lifts the light on both so
dark massing reads, `--scale=S` sets pixels per metre). The previews hold original pixels and are
never committed.

## Farm-town models (`MakeVegetationModel.ps1 -Folder generated_models -Species farm_town`)

The generated worlds' models are one catalogue, `CSVM/data/generated_models/`: a generator script
per group of models, every model and picture in `models/`, the effects' sprites in `effects/`. A
biome names the models it places, and no name in the folder is a biome's. The farm town and camp
props (farmhouse, gambrel barn, windmill, grain bin, the fly-through barn, timber and concrete
elevators, three stores, two town houses, wall and bell tents, crate, crate stack, and the career's
flak battery) are original models built headless in Blender from `farm_town.py`, which holds the
shapes and the export on `city_blender.py`'s builder, `farm_town_textures.py` paints the textures
(numpy), `farm_town_render.py` renders the review cells. Output is `models/<model>.glb.bin` with its
`<material>.png.bin` textures beside it (no embedded images). `farm_town.py`'s docstring is the
contract for the destructible path:

- Nodes, unmoved in the model frame, front facing +Z: `near0` and `far` standing, `collision0..n`
  convex hulls (material `collision`), `wreck_near0` and `wreck_far`, `debris0..n` loose wreck
  pieces where they come to rest, `wreck_collision0..n`. The fly-through barn's hulls leave its
  34 x 15 m passage open.
- A gun adds `turret0` and `gun0`, its traverse ring and its gun, unmoved too, its barrels along -Z. Their pivots and the muzzle are `FLAK_*` in `farm_town.py` and the model's `GeneratedModels` `Rig`, which must agree.
- A wreck and its debris use only the intact model's materials plus `char`. A model with a
  derelict variant has `<model>_derelict.glb.bin` (near, far and collision only) whose materials are
  the intact ones' `<stem>_derelict` twins; the engine shows the intact file's wreck with the twins
  swapped in when the derelict variant dies, so a wreck keeps its parent's paint. `char` is never
  swapped. `py -I analysis/plains-models/check_materials.py CSVM/data/generated_models/models` checks
  the rule; `analysis/plains-models/montage.py` lays out the review montage.
- `*.cutout` materials are alpha-masked and double-sided, as in the city models.
- A new material goes at the end of `farm_town.py`'s `MATS`, so every earlier material keeps its index and
  the other models' files keep their bytes. The concrete elevator's (`silo_concrete`, `band_paint`,
  `coop_sign`, `ladder.cutout`, then `coop_sign_2` to `_4`) are the last; each name board reads a made-up
  co-op's or grain company's name, drawn from `farm_town_textures.py`'s own block letters, on its own file
  (`elevator_concrete`, `elevator_concrete_2` to `_4`) with the same shape and wreck.

The shared building blocks (faces mapped in metres, boxes, prisms, beams, hulls, the wreck parts,
windows, doors, stairs, railings, trestle bents, wheels) live in `CSVM/data/model_kit/model_kit.py`,
and were lifted out of `farm_town.py`; a generator calls `configure()` with
its material tiles and its `char` index. `model_bake.py` beside it bakes photo materials in Cycles.

## Ordnance models (`MakeVegetationModel.ps1 -Folder ordnance_models -Species glidebomb`)

`CSVM/data/ordnance_models/glidebomb.py` builds the career glidebomb on `model_kit` and writes
`glidebomb.glb.bin` beside itself (an `ORDNANCE` line). Its nodes are `body` and the two wings,
`wing_r` and `wing_l`, each wing's node origin on the pivot pin, held open in the file; the game folds
them (`GlidebombModel`). The gamez frame holds, nose toward -Z, and the materials are plain colours.

## Coal-town models (`MakeVegetationModel.ps1 -Folder generated_models -Species coal_town`)

The ridge-and-valley biome's 1930s coal town (the mine, company houses in three paints, company
store, church, depot, water tower, two hoppers, boxcar, caboose and a 2-8-0 with its tender) is built by `CSVM/data/generated_models/coal_town.py` on `model_kit`, with the farm town's node
contract above. Its faces wear CC0 Poly Haven photos (`MATERIALS.md` beside the script) read from
`--photos`, a folder outside the repo; `model_bake.py` unwraps each model's near and far meshes into
one atlas and its wreck into another, bakes the photos' colour, Cycles ambient occlusion, a ground
grime band and the photo normals' relief into `<model>.jpg.bin` and `<model>_wreck.jpg.bin`,
and writes the tangent normal map at half size as `<model>_n.jpg.bin`, scaled for the ground
normal arm's strength. Only the baked JPEGs and the `.glb.bin` files are in the repo. Original mode
draws the colour atlas alone, so occlusion and relief are baked into it; Enhanced adds the normal
map. A JPEG keeps no APP1 or ICC block, which Godot's loader refuses. `--render <dir>` writes the
contact-sheet cells under a hazy afternoon (`coal_town_render.py`). Rolling stock stands with its
wheels on y = 0, the rail top, on standard gauge. Stencilled lettering is a material of its own:
`lettering()` paints invented initials and a number from a built-in 5 by 7 stencil font over a crop
of the car's paint photo, mapped once over its patch.

The mine is three files placed about one point, so each stands, burns and falls alone: `tipple`
(the house over three loading tracks along X at z = -4.65, 0 and 4.65, ties 6.4 m and chute lips
5.6 m over the rails, the covered gallery down to the headframe's bin house and the slate conveyor
to its dump tower), `headframe` (with its hoist house and bin house) and `powerhouse` (the boiler
house and its 42 m stack). `MINE` in the script and `GeneratedKits.Mines["mine"]` hold the
same offsets; `--debug-models=mine` stands the three together. The powerhouse file carries an empty
node, `smoke0`, at the stack's mouth, which `GeneratedModels.SmokeOf` returns for a smoke effect.
A car's moving parts are file nodes of their own beside `near0`, drawn in the model's frame
(`Model.parts`): each truck with its wheels (`truck0`, `truck1`), and on the locomotive each pair
of drivers (`axle0` to `axle3`) and each side's coupling rod, main rod and crosshead (`rods0`,
`main0`, `head0` the -Z side). `GeneratedModels` stands each as a node of its name at its parts'
middle, and its footprint takes them, so a car stands on its wheels.

The farms, lumber camps and hideouts are `farms.py` beside it (`-Species farms`), on the same
blocks, bake and table (its `MATS` extends `coal_town.py`'s): a farmstead (stone farmhouse in two
paints, bank barn with its ramp toward -Z, springhouse, corn crib, silo, chicken house, wagon shed,
pump and trough, a worm fence and a wire fence with a gate), a lumber camp (sawmill with `smoke0` on
its boiler stack, log deck, lumber stacks, bunkhouse, cookhouse, stable, A-frame loader, a log car on
standard gauge) and a hideout at a dead mine (collapsed tipple, boarded portal in its hillside, still,
plane shelter for the Balmoral, fuel dump, lookout, radio mast). `farmhouse_2` holds no wreck and
reads `farmhouse`'s. `FARMSTEAD`, `CAMP` and `HIDEOUT` in the script and `GeneratedKits.Groups`
(`farmstead`, `lumber_camp`, `hideout`) hold the same offsets; the hideout adds `farm_town.py`'s
tents and crates. `--only` names the models to write; the script never writes another generator's files.

The career sortie's own models (#470) are `sortie.py` beside it (`-Species sortie`), on `farms.py`'s
blocks and bake: `flak_pit` (a sandbagged pit with a gun of about three inches on a pedestal mount
and an ammunition stack outside it) and the dump's three parts, `dump_stack`, `dump_tarp` and
`dump_drums`. The battery's file adds `turret0` (the mount that traverses) and `gun0` (the cradle
and barrel along -Z, which elevate) beside `near0`, and three empties, `turret`, `gun` and
`firepoint`, at the traverse pivot, the trunnions and the muzzle. Its `BATTERY_RIG` and
`GeneratedModels`' rig hold the same points, which `CoalTownModelsTests` compares. The train's
gun cars (#499) are there too, on `coal_town.py`'s trucks and couplers: `flak_car`, a flatcar with
armour sides carrying the battery's gun at `FLAK_SCALE`, and `quad_car`, an armoured wagon with a
four-barrel mount turning in an open roof tub. Each file marks its rig as the battery's does
(`FLAK_CAR_RIG`, `QUAD_CAR_RIG`). `--only` writes just the named models. `--render <folder>` writes
each model's cells to `<folder>/sortie/`.

## `tools/` (git-ignored)

Downloaded binaries: the Godot 4.7 .NET editor at `tools/godot/Godot_v4.7-stable_mono_win64/` (use
`*_console.exe` for CLI runs), or on Linux at `tools/godot/Godot_v4.7-stable_mono_linux_x86_64/`
(`scripts/GodotPath.ps1` picks the one for the OS; see "Developing on Linux" below), and the SDL2 runtime at `tools/sdl2/` (below). `tools/mech3ax/` is a
local checkout of the Rust extractor kept as a read-only reference for format edge cases; nothing
builds it, ships it or pushes it.

### SDL2 for flight sticks (`tools/sdl2/`)

The SDL3 inside Godot 4.7 enumerates no DirectInput-only device on the author's machine, so CSVM
reads flight sticks through the official SDL2 runtime instead (`docs/architecture/Sticks.md`).
**`InstallSdl2.ps1` (repo root)** downloads SDL 2.32.10's `SDL2-2.32.10-win32-x64.zip` from the
libsdl-org GitHub release, checks it against a pinned SHA-256, and writes three files into
`tools/sdl2/`: `SDL2.dll`, the zip's `README-SDL.txt`, and SDL's zlib `LICENSE.txt`, which the
runtime zip does not carry and which is read from the release's own commit. Every file is hashed
against its pin in a staging folder before any installed file is replaced, and a run over an
install that already matches downloads nothing. `-Root <checkout>` installs into another tree,
`-Force` re-downloads, and `-Verify` installs nothing: it throws unless the three files match their
pins and otherwise returns the version, commit and DLL hash. The pins live in that script alone.
⚠ Moving the version means repeating the stick-detection check on real hardware, because 2.32.10
is the build that check passed on; a new hash alone says nothing about whether the sticks still
enumerate.

One install serves every worktree. Run it once in the primary checkout; a worktree finds the DLL
through `CSVM_DATA_ROOT` like it finds Godot, and needs no copy of its own.

**Nothing puts the DLL on `PATH`.** No launch script changes the environment or the DLL search
path for it; the game loads it by absolute path, taking the first of these that exists:

1. `SDL2.dll` in the running executable's own folder. This is the exported build, where
   `ExportRelease.ps1` puts it beside `CSVM.exe`.
2. `<repo root>/tools/sdl2/SDL2.dll`, the repo root being `res://`'s parent on disk (the
   `Launcher` repo root of an editor-hosted run).
3. `$CSVM_DATA_ROOT/tools/sdl2/SDL2.dll`, the fallback a worktree uses.
4. `tools/sdl2/SDL2.dll` of the checkout that supplied the running Godot, found two folders above
   the executable (`tools/godot/<build>/`), so a worktree launched without `CSVM_DATA_ROOT` still
   finds it.

The system's own DLL search is never consulted, since any `SDL2.dll` on `PATH` is an unpinned
build of unknown version. When no candidate exists, or the load fails, the game runs without
sticks and logs one line naming the paths it tried; a missing DLL never stops a launch, and
`InstallSdl2.ps1` is not called by any launch script. `ExportRelease.ps1` does require it: the
export runs `InstallSdl2.ps1 -Verify` before building, ships `SDL2.dll` and `README-SDL.txt`
beside the exe with the licence as `LICENSE-SDL2.txt`, and records the SDL version, commit and DLL
hash in `BUILD-INFO.txt`. With `-ToolsRoot <checkout>` a worktree's export takes the SDL2 files
from that checkout's `tools/sdl2/`, as it does Godot.

**Linux.** The bridge is SDL2's joystick API alone. `Sdl2Sticks` uses no `DllImport`: it loads
one library through `NativeLibrary` and binds every export by name with `TryGetExport`, and
the 24 functions it calls exist unchanged in every SDL2 build, sdl2-compat included. The roster,
profiles, bindings, capture, prompts and glyphs never see the library. What differs off Windows:

- **The library and where it comes from.** `Sdl2Sticks.ForPlatform` picks the list. Off Windows it
  is `libSDL2-2.0.so.0` beside the executable, then the bare soname, which `Load` hands to the
  system loader (`dlopen`'s search: `LD_LIBRARY_PATH`, the loader cache, `/usr/lib`). The system
  search is what the Windows rule above forbids, and Linux relies on it: libsdl-org publishes no
  Linux binary to pin, and a distribution's SDL2 is built against that system's libraries. SteamOS
  ships `/usr/lib/libSDL2-2.0.so.0` from sdl2-compat (SDL2's API over the system SDL3). The tarball
  ships no SDL2, and its `BUILD-INFO.txt` has no SDL block. No library found is the same one
  `sticks: off, no libSDL2-2.0.so.0 (tried ...)` line and a launch without sticks as a missing
  `SDL2.dll`. A library that is present but cannot load carries the loader's reason instead,
  `sticks: off, libSDL2-2.0.so.0 failed to load: libdep.so: cannot open shared object file: ...`,
  read from `dlopen`'s errors in the load exception's message; an error naming any file but the
  soname is a missing dependency, not absence. A loaded one logs the file the loader chose, read from
  `/proc/self/maps`: `sticks: SDL 2.32.4 from libSDL2-2.0.so.0 (system: /usr/lib/...)`.
  macOS ships no SDL2 either. Its list is Apple Silicon Homebrew's
  `/opt/homebrew/lib/libSDL2-2.0.0.dylib` by path, since `dyld` does not search that folder, then
  the bare `libSDL2-2.0.0.dylib`, which `dyld` finds in Intel Homebrew's `/usr/local/lib`. The
  player installs it with `brew install sdl2`.
- **The hints in `Sdl2Sticks.Load`** are set on both platforms. `SDL_JOYSTICK_HIDAPI=0` matters on
  Linux too: it keeps SDL2 off the hidraw nodes, where it would handshake with the Deck's built-in
  controls and with pads Steam or Godot's SDL3 are driving. RawInput, WGI and XInput are Windows
  backends, and their hints do nothing elsewhere. `SDL_NO_SIGNAL_HANDLERS=1` keeps SDL2's SIGINT
  and SIGTERM handlers out of Godot's process. On Linux SDL2 reads evdev, where a second reader
  shares a device rather than taking it.
- **The gap-filler's Linux rules.** Godot's SDL3 on Linux lists every joystick, flight sticks and
  throttles included, so the model match would hand every stick to Godot as a raw pad, its axes
  and buttons named as a gamepad's and every unit merged onto the one pad placeholder (issue #130).
  `StickRoster` is built with `godotReadsGamepads` off Windows and decides by kind instead: it
  skips a listing SDL2 maps as a gamepad (`SDL_IsGameController`) and any device of Valve's vendor
  id `28DE` (the Deck's built-in controls, a Steam Controller and Steam Input's virtual pad), and
  opens every other device whether or not Godot lists it. Each skip logs its reason on a
  `stick skipped:` line. Windows keeps the model match alone, over the models Godot maps as
  gamepads (`Input.IsJoyKnown`). A shipped build does not set `SDL_JOYSTICK_DIRECTINPUT=0`, so
  Godot's SDL3 lists DirectInput flight sticks there as raw pads it has no mapping for; their
  model must not keep SDL2 off them (issue #248). Godot's controller database also maps two
  flight-stick models as gamepads, the Thrustmaster T.16000M (`044F/B10A`) and TWCS Throttle
  (`044F/B687`). Such a mapping passes only the controls it names, which leaves out the throttle
  lever and most buttons, so `StickRoster.MappedFlightSticks` opens those models whatever Godot
  says (issue #437).
- **Godot's view of an opened stick.** `StickPump` hands the opened models to
  `Pads.ClaimForSticks`, and `Pads.Connected` leaves every Godot pad of a claimed model out of the
  pad roster, so the stick is read once, through its stick profile. A raw `InputEventJoypadButton`
  handler that does not ask `Pads` still sees its presses: the cutscene and cinema skips, and the
  source screen's picker.
- **Device GUIDs** are SDL's 16 bytes printed in memory order on both platforms. Their content
  differs (a Linux GUID carries the bus type, vendor, product and version), and only the log
  prints them; bindings and profiles key on the model.
- **Windows only:** `InstallSdl2.ps1`, which pins the `win32-x64` zip; the three SDL2 files
  `ExportRelease.ps1` ships in the zip, with the DLL's hash in `BUILD-INFO.txt`; and
  `SDL_JOYSTICK_DIRECTINPUT=0` in the launch scripts, a workaround for Godot's SDL3.

## The WebRTC library and the master server

**`InstallWebRtc.ps1` (repo root)** downloads webrtc-native 1.2.2's
`godot-extension-webrtc_native.zip` from the godotengine release, checks its SHA-256 against the pin
(GitHub's published digest), and unpacks the extension manifest, its licences and the Windows and
Linux x86_64 libraries (debug and release) into `CSVM/addons/webrtc_native/`, which is git-ignored.
It also adds the manifest to `CSVM/.godot/extension_list.cfg`, where a run that never opened the
editor finds extensions; an editor import writes the same line. Unlike SDL2 the extension must sit
inside the project folder Godot opens, so each checkout or worktree that should play over the
internet runs it once. Each installed file is pinned by SHA-256 too, so a run reinstalls over a file
that differs from its pin, and `-Verify` checks every file against its pin without installing.

The game needs it only for internet play through a master server (`--master-server=`,
`docs/cli.md`): `Net/WebRtcTransport.cs` reports `Available` false without it, the launcher logs that
at startup, and LAN and direct play are unchanged. `ExportRelease.ps1` runs it into the exported
tree before every export, because Godot's export carries the platform's library only when the
extension is installed, and a build without it would list master-server games but never host or join
one. The export then throws unless the library sits beside the executable, ships the release's
licence files as `LICENSE-webrtc/`, and records the release and the library's SHA-256 in
`BUILD-INFO.txt`. The `webrtc-transport` suite skips without it.

**`server/`** is the master server itself, a .NET 8 minimal API (`server/MasterServer/`) with its
xUnit project (`server/MasterServer.Tests/`), both in `CSVM.sln`, so `dotnet build` and the units
stage cover them. It compiles the game's `CSVM/src/Net/MasterProtocol.cs` rather than a copy. The
Dockerfile, `docker-compose.yml` (master, coturn, Caddy), the coturn configuration, a systemd unit
and the step-by-step deployment are in `server/README.md`.

## Developing on Linux (Steam Deck)

**`./scripts/SetupLinux.sh` sets a Linux machine up once**, SteamOS included: PowerShell 7 to
`~/.local/opt/powershell`, the .NET 8 SDK to `~/.dotnet` (both linked into `~/.local/bin`), the
Godot 4.7 .NET Linux build into `tools/godot/`, SHA-512 checked as CI does, then the build, the
one-time headless import and the pre-push hook. It installs nothing system-wide, since SteamOS's
root is read-only and an OS update wipes it, and a rerun only fills what is missing. The game
files are the player's own, as on Windows: `CrimsonSkiesGame/` in the tree or `CSVM_DATA_ROOT`.

What runs and how it differs from Windows:

- **The whole development loop**: `dotnet build`/`dotnet test`, `RunTests.ps1 -Quick`, `-Suite`,
  `-SkipGoldens`, `RunProbe.ps1`, `RunGame.ps1`/`RunDev.ps1`, `RunCiSuites.ps1`, and the
  pre-tool hooks.
- **Windowed launches run inside a headless gamescope** (`gamescope --backend headless`, SteamOS
  ships it), the Linux stand-in for the hidden desktop: rendered on the GPU, never on screen.
  gamescope exits 0 whatever its child did, so `HeadlessCompositorChild.sh` leaves the child's
  code for the runner. Without gamescope, or with `CSVM_VISIBLE=1`, the window opens on the
  desktop. Godot needs `--display-driver x11` there, which the runner adds.
- **No job object.** The runner kills the children it started at its summary, so only a runner
  killed outright (SIGKILL) leaves one behind; `Stop-StrayGodots` is the backstop as on Windows.
- **The memory ledger admits on `/proc/meminfo`** and holds its files by the holder's pid
  (`HeldFile.ps1`), but learns no peaks, so every kind stays at its seed. On a 16 GB Deck that
  floor and those seeds run launches one at a time.
- **The goldens do not match** on any GPU but the one `analysis/goldens/manifest.json` names, so
  the complete battery, and with it the green stamp a push to main needs, stays the Windows
  workstation's job, and the pre-push hook refuses every push to `main` from Linux.
- **Work done on Linux lands through a pull request.** Commit on a branch, push it and open a PR
  (`gh pr create`); `checks.yml` runs the format, unit and CI engine checks on it. Land it from the
  Windows workstation: fetch, check the branch out in a worktree
  (`git worktree add .claude/worktrees/<branch> <branch>`), run
  `.\scripts\Land.ps1 -Worktree <that path> -Message "Merge <branch>: ..."`, and push `main`;
  GitHub marks the PR merged once `main` holds its commits. Never merge it on GitHub: that puts a
  commit on `main` no complete battery passed.
- **Quote a selector with a colon** (`'--run-tests=suite:x'`) from bash too: PowerShell splits a
  `-x:y` token at the colon before the script sees it. `RunProbe.ps1`, `RunGame.ps1` and
  `RunDev.ps1` join the halves again (`Join-SplitArgs`); `RunTests.ps1` does not.

## Scripted launches

How a scripted Godot launch from `RunTests.ps1`, `RunProbe.ps1` or a launch script keeps out of the
way of the desktop, the machine's memory and a game the user is playing.

### Window focus: scripted runs stay out of your way

The game window is **created without focus** (`display/window/size/no_focus` in `project.godot`),
and a scripted session also **hides its window** through `ScriptedWindow.Hide` once
`Launcher._Ready` knows the flags, which leaves rendering untouched where minimizing would stop it
(SHELL-13, SHOT-16). A hand launch still shows a brief flash, because the window exists before
`_Ready` can run, so `RunTests.ps1` instead runs **every launch on a separate Windows desktop**
(`HiddenDesktop.ps1`: `CreateDesktop`, then `CreateProcess` with `STARTUPINFO.lpDesktop`), which a
window can only join through the process that started it, so placement is decided *before* the
process runs. The summary line names the desktop used, and a refused desktop continues
visibly rather than failing; the rejected alternatives are in the retired `analysis/hidden-desktop/`
(`git show analysis-archive:analysis/hidden-desktop/FINDINGS.md`).

`RunGame.ps1` and `RunDev.ps1` hand the foreground to the new window themselves, finding it by pid
via `EnumWindows` (SHELL-13). Every `RunTests.ps1` stage launches through its private
`Invoke-Godot` helper, which uses the non-console binary and redirects both streams to
`<its --log-file>.out` / `.err` (SHELL-10).

**`RunProbe.ps1`, the same launch for ad-hoc runs.** A hand-launched probe would otherwise inherit
both the window flash and the console scribble a bare `& $GodotExe …` sprays over the calling
terminal (SHELL-10): **never invoke the Godot binary directly for a scripted run, go through
`.\scripts\RunProbe.ps1 <user args>`.** It forwards every argument verbatim (no build step, so build
first), runs on its own hidden desktop (`csvm-probe`, falling back to a visible but still
redirected run if the OS refuses one), parks the streams beside the run's `--log-file` or in
`.scratch/logs/probe-<stamp>.out/.err`, and exits with Godot's code. **`-TimeoutSec`** (default
**300**, `0` = wait forever) kills the run and exits **124**, so a probe that never quits cannot
hang a session. **`-Resolution WxH`** is forwarded as Godot's own `--resolution` ahead of the `--`,
which is the only way a scripted capture lands at a size a player runs: the project ships
1280x720, and a saved size cannot raise it because `--screenshot` implies `--det`, which drops
every saved option (DET-8). A resolution-sensitive artefact is invisible at the default size.
**`-EngineArgs`** forwards any other Godot option ahead of the `--`, as a string array:
`-EngineArgs '--render-thread','safe'` A/Bs the project's separate render thread, and
`-EngineArgs '--log-file','<path>'` keeps every native ERROR line in one file.

**`--xr-sim` launches.** `RunTests.ps1`, `RunProbe.ps1` and `RunGame.ps1` give a launch whose user
arguments carry `--xr-sim` the `csvm_xr_sim` feature tag, through `GODOT_EDITOR_CUSTOM_FEATURES`
set around that one process start and put back after it (`Invoke-WithXrSimFeature` in
`XrSimFeature.ps1`, which all three dot-source). The tag is what turns Godot's multiview shader
variants on and the shared shader cache off ([cli.md](cli.md)'s last section, LOG-25), so the golden
workers launched beside an `--xr-sim` shot, and every later launch from the same shell, never see it.

### The run's job object: children die with the runner

`RunTests.ps1` and `RunProbe.ps1` put every process they start into one Windows job object per
run, created with `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE` before the first launch and closed after
the summary (`JobObjectCore.ps1`, dot-sourced through `HiddenDesktop.ps1`; `JobObject.ps1` is its
self-test). The only handle to the job
is the runner's, so the kernel closes it however the runner's process ends (a tool-call cap,
`Stop-Process`, a crash), and every Godot shard, golden shot, `dotnet test`
testhost and MSBuild node of that run dies with it. Killing a runner's PowerShell mid-engine-stage
leaves no Godot from it within 3 s. Without the job nothing else waits on those children, so they
run on beside the next run.

- **Assigned before it runs.** A hidden-desktop launch is created suspended, joined, then resumed.
  `dotnet build` / `dotnet test` and the visible-desktop fallback are started through
  `ProcessStartInfo`, which cannot start a process suspended, so they join straight after the
  start; a child started in that window would run outside the job, and neither Godot nor the
  dotnet host starts one that early. `Invoke-Dotnet` writes dotnet's stdout and stderr lines to the
  runner's output as they arrive, so a caller's pipe or redirection still receives them.
- **Shared build servers stay out (SHELL-22).** The job allows silent breakaway while `dotnet
  build` runs, so only the `dotnet` process is a member and every child of the build (MSBuild
  nodes, the compiler server, any `Exec` task) runs outside the job and outlives the run as usual.
  Gaming mode is the exception: its build uses private nodes and compiler and stays in the job.
  `dotnet test` runs with `MSBUILDDISABLENODEREUSE=1` so its nodes belong to this run alone.
- **The runner itself is never a member**, or the close at the summary would kill the shell it was
  started from. A second run in the same PowerShell session first closes a job an interrupted run
  left open, which kills that run's leftovers.
- **Refused, it runs without it.** A session whose own job forbids nesting gets one yellow line
  and an unprotected run, never a failure; `Stop-StrayGodots` (SHELL-2) remains the backstop.
  Nested assignment works under the job Claude Code runs its shell in, on Windows 11.
- **The seam for other limits** is `[CSVMRunJob]::Handle`: a limit set on the job reaches every
  member, testhosts included. A limit is read, modified and written back, as `SetBreakaway` and
  `SetThrottle` (gaming mode's priority and affinity) do, because a plain write replaces every
  flag, the kill on close among them.
- `.\scripts\JobObject.ps1 -SelfTest` toggles breakaway on and off, starts a child that starts a
  grandchild, closes the job, and checks both are gone.

### The memory ledger: scripted launches queue instead of exhausting RAM

Every scripted Godot launch on the machine is admitted against one machine-wide ledger before it
starts (`MemoryLedgerCore.ps1`, dot-sourced by `RunTests.ps1`, `RunProbe.ps1`, `RunGame.ps1` and
`RunDev.ps1`; `MemoryLedger.ps1` is its command line and self-test), so concurrent sessions queue rather than run the machine out of memory. Always on,
no flag. A free-memory snapshot cannot be the test: an engine shard starts at a few hundred MB and
grows to about 6 GB over its share of the catalog (5.8 to 6.6 GB measured, hence the 7.0 GB
`engine-shard` seed; `analysis/shard-memory/FINDINGS.md`), so seven shards started together all see
enough free.

- **The ledger** is `%TEMP%\csvm-mem\`: one `res-*.json` per live launch, `{pid, kind, estimateGB,
  worktree}`, held open by the launching script (delete-on-close, no delete sharing) for
  the launch's lifetime. The open handle is the claim, as with the net-port slots, so a dead
  holder frees its reservation with its process; a named semaphore would leak its count on a
  crash. A file nobody holds is swept by the next reader. `CleanScratch.ps1` never touches it.
  `HeldFile.ps1` opens, rewrites and reads such files, for the ledger and for gaming mode's lock.
- **The admission rule**, under the short machine-wide mutex `Global\csvm-mem-admission`, held
  across the check and the reservation write only, never across the launch:
  `available now - sum(max(0, estimate - current private bytes) over live reservations) >= own
  estimate + floor`. "Available now" is physical memory available, which already counts
  everything outside CSVM. Current usage is **private bytes**, never the working set, which drops
  whenever Windows trims it. A reservation not yet given its pid owes its whole estimate; one
  whose process has exited owes nothing. The floor is 8 GB, or 16 GB while gaming mode is on. The
  engine checks only that the marker `%TEMP%\csvm-gaming` exists; it agrees with the scripts'
  expiry because the first script to read an expired marker deletes it.
- **Guaranteed progress.** With no other live reservation a launch is admitted whatever its
  estimate, so a grown estimate can never block everything. The floor still holds: below it even
  an empty ledger waits, up to the wait cap.
- **Per launch, not per run.** Each engine shard and each golden shot is admitted on its own, so
  with room for three, three run and the rest start as memory frees. Shard membership
  (`shard:i/n`) never changes, only start times. **The watchdog starts at admission**: waiting
  never counts toward a launch's watchdog (a shard's stall time and ceiling, a shot's wall time) or
  `RunProbe.ps1 -TimeoutSec`.
- **Learned estimates.** Every launch admitted by a script records its peak private bytes (read
  from a handle the ledger holds on the process, after it exits or is killed) under its kind in
  `history.json`; the estimate is the highest of the kind's last 20 peaks plus 10 percent, and
  never below the kind's seed. `engine-shard`, `-Release`'s windowed shard, reads its last 3
  peaks alone: it learns once per release, and an older catalog's peak would hold every headless
  shard back. An `engine-*` kind's peak is recorded only from
  the windowed shard or a headless shard of a complete `RunTests.ps1` run under the default
  shard plan (the default `-Shards`, gaming mode off, no `-RealData`): a filtered shard stays small,
  any other plan hands a shard a different share of the catalog, and the alone shard and the
  synthetic process hold little. A launch the engine refused records nothing. The seed table is
  `$MemSeedGB` in `MemoryLedgerCore.ps1`; the kinds are `engine-shard` (`-Release`'s windowed
  shard), `engine-windowed` (the landing gate's), `engine-headless` (the `RunTests.ps1` engine
  stage names these per launch), `engine-suites` (any other `--run-tests` launch: a selection, an
  alone suite, a probe; never learned, so a full shard's peak cannot reserve its size for one
  suite), `golden-shot`, `perf`, `hitch`, `probe`, `capture-enhanced` (`--graphics=enhanced`, an
  Enhanced golden shot included) and
  `capture-xr` (`--xr*`). `estimates.json` beside it, written from the seeds when the ledger is
  first used, is what the engine reads.
- **DEFERRED.** A launch still waiting after `$MemMaxWaitSec` (1800 s) ends its run
  `DEFERRED: memory, needs X GB, Y GB admissible, held by <worktree> pids ...`, neither PASS nor
  FAIL: `RunTests.ps1` marks the stage DEFERRED, skips the later Godot stages and exits **3**
  (`$MemDeferredExitCode`); `RunProbe.ps1` exits 3 without launching. What did run is still
  judged: the shards and shots that ran are merged and scored, and **a FAIL outranks DEFERRED** in
  both the stage and the run result. Three other waits and stops end a run the same way, exit 3:
  gaming mode's lock wait past its own `maxWaitSec` (also 1800 s by default; Gaming mode, below),
  and a rebuild under the run and a `-WaitQuiet` wait past `-QuietTimeoutSec` (Launch scripts,
  above).
- **The engine's side** (`src/Tooling/MemoryAdmission.cs`, called once from `Launcher._Ready`,
  Windows editor builds only). A non-interactive launch (`--det`, `--run-tests`, `--frames=`,
  `--shots=`, `--screenshot=`) reads physical memory available as the ledger does
  (`GlobalMemoryStatusEx`, never Godot's own "available", which is commit headroom including the
  page file), logs `memory: X GB physical available, floor 8 GB`, and refuses to start below the
  floor: it logs `memory: X GB available is below the 8 GB floor` and exits **75**, which
  `RunTests.ps1` and `RunProbe.ps1` report as DEFERRED. An unreadable figure never refuses. One
  started without `CSVM_MEM_RESERVATION` (the path every admitting script hands its child)
  registers itself, under the same mutex, with its kind's estimate from `estimates.json` (the
  largest seed when none is written yet), and does not wait: it cannot be held, but every other
  admission counts it.
- **Interactive play stays out.** `RunGame.ps1` / `RunDev.ps1` without a scripted flag neither
  waits nor registers; its memory is counted through "available now". Both, and `RunProbe.ps1`,
  admit through one helper, `Request-MemLaunch`.
- **The hook.** `CheckGodotCommand.ps1`, called by all three harnesses' pre-tool hooks, blocks an
  agent shell command that invokes `Godot_v4*.exe` (or the Linux `Godot_v4*.x86_64`) directly
  and points at `RunProbe.ps1`. A
  mention of the name (`Get-Process`, `Test-Path`, a grep) passes, and so does an editor
  `--import`, which builds no session (`CheckUidSidecars.ps1`'s fix). `-SelfTest` runs its cases.
- **`.\scripts\MemoryLedger.ps1 status`** prints the live reservations (pid, kind, current private bytes
  against the estimate, worktree), the waiters, and the estimate per kind. A waiting launch prints
  the same table once, then one line every 30 s. `.\scripts\MemoryLedger.ps1 -SelfTest` checks the
  admission rule, handle-held liveness across a killed holder, the empty-ledger progress rule and
  its floor, the estimate update and its seed floor, and that an `engine-shard` peak is recorded
  only when the caller marks the launch a full shard (`-LearnShardPeak`), against a private ledger
  directory. `.\scripts\RunTests.ps1 -SelfTest` checks which shards of which plans are so marked.
- **Test-only overrides**, for proving admission on a shared machine: `CSVM_MEM_AVAILABLE_GB`
  replaces the machine's available memory with a simulated figure, less the private bytes of
  every live reservation, so the simulated machine fills as launches grow (the engine's floor
  check reads it as is); `CSVM_MEM_MAX_WAIT_SEC` shortens the wait cap. With the `engine-shard`
  seed of 7 GB, `CSVM_MEM_AVAILABLE_GB=20` fits one shard at a time.

### Gaming mode: batteries wait and small runs throttle while you play

With several sessions testing at once the machine is unusable for a game. Gaming mode defers a run
of the whole engine catalog or the goldens outright, and makes smaller test runs from every
worktree queue behind one machine-wide lock and run throttled on a few CPU threads, slower than
budget, leaving the rest of the machine to the game.

- **The deferral.** A `RunTests.ps1` run that holds the whole engine catalog (no `-Suite`,
  `-Filter` or `-Quick`) or the goldens ends `DEFERRED: gaming mode (on until hh:mm), ...`, exit 3,
  before it builds, and at that stage when the mode came on mid-run (`Get-GamingDeferral`). Such a
  run would hold the lock for a battery's length and its windowed launches share the GPU with the
  game. Each deferred run is noted once per worktree and command in `%TEMP%\csvm-gaming.owed`;
  `status` prints the list, and the first `status` or `off` that finds the mode off prints it and
  clears it. `-Quick`, and a `-Suite`/`-Filter` run with `-SkipGoldens`, queue and throttle as
  below. Of the tunables, `shards` still caps an explicit `-Shards` on a selection, and
  `goldenWorkers` has nothing left to cap, since no golden stage starts while the mode is on.
- **Off, every run still sits at below-normal priority.** `Sync-GamingStage` sets the run's job to
  `BelowNormal` on every thread, and the format gate sets its own process the same, so a test run
  yields the CPU to anything the user is doing and loses nothing on an idle machine. It does not
  limit memory or the GPU.

- **The switch** is the marker file `%TEMP%\csvm-gaming`, outside every worktree, written by
  `.\GamingMode.ps1 on` (4 hours; `-Hours N`, or `-Forever`) and deleted by `.\GamingMode.ps1 off`.
  It is a file, not an environment variable, because a running agent session never sees a variable
  set after it started. An expired marker reads as off everywhere, and the first script to read one
  deletes it, unless it was rewritten since that read; a marker deleted mid-read reads as off.
  `.\GamingMode.ps1 status` prints the time left, the tunables, the lock holder and the waiters.
  The code is `GamingModeCore.ps1`, which takes no parameters so that dot-sourcing it binds nothing
  in the caller; `GamingMode.ps1` is the command line over it.
- **The tunables live in the marker** (JSON), with these defaults: `shards` 2 (shared engine
  shards, with the alone shard beside them), `goldenWorkers` 1, `dotnetCpus` 2
  (`dotnet build`/`test -m:2` and the test runner's
  `RunConfiguration.MaxCpuCount`), `priority` `BelowNormal` (`Idle` can starve a run under a
  CPU-heavy game), `threads` 4 (the affinity: the last N logical processors, 12-15 on the 16-thread
  development machine), `watchdogFactor` 3 (a shard's 120 s stall time becomes 360 s and its
  ceiling 3600 s, a golden shot's 300 s watchdog 900 s) and `maxWaitSec` 1800. Edit the file to
  change one; a missing or invalid field takes its default, and `on` again keeps the edits. An explicit `-Shards`/`-GoldenWorkers` above the tunable is capped.
  `-Shards 1` is not the throttled setting: one shared shard with all but the alone suite at low
  priority beside a game can outrun even the scaled ceiling.
- **The lock**, only while gaming mode is on. `RunTests.ps1` and `RunProbe.ps1` take it before
  their first heavy stage and hold it to the summary: an exclusive delete-on-close file
  `%TEMP%\csvm-gaming.lock` that records the holder's worktree, pid and start time and is released
  with its process, as the net-port slots and the memory ledger are; a `finally` in each runner
  also releases it when the script throws in a shell that lives on. A waiter prints `waiting for
  gaming-mode lock, held by <worktree> (pid N) since hh:mm`, registers a `csvm-gaming.wait-*` file
  for `status`, and polls every 1 to 3 s with jitter; there is no strict FIFO.
- **Stage boundaries.** The marker is read before every stage. Switched on mid-run, the next heavy
  stage queues for the lock and runs throttled, or defers the run when it is the whole engine
  catalog or the goldens; a stage in flight finishes at full speed. Switched
  off, the holder releases the lock and runs its remaining stages unthrottled, and a waiter stops
  waiting at its next poll.
- **Throttling goes through the run's job object** (`Set-RunJobThrottle`, which sets
  `JOB_OBJECT_LIMIT_PRIORITY_CLASS` and `JOB_OBJECT_LIMIT_AFFINITY` by read, modify and write), so
  every Godot, `dotnet` and testhost of the run, and every child they start, runs at the priority on
  the threads. A child that breaks away from the job keeps the priority but not the affinity, so a
  throttled build stage turns breakaway off and builds with `-nodeReuse:false
  -p:UseSharedCompilation=false`: its MSBuild nodes and compiler are its own children, and the job's
  close kills nothing shared.
- **DEFERRED.** A lock wait past `maxWaitSec` ends the run `DEFERRED: gaming mode, lock held by
  ...`, exit 3, the memory ledger's code and path: before the build the run stops there, and later
  the stage reads DEFERRED and the Godot stages after it are skipped.
- **Wall time is not judged.** Budgets are not compared (`budgets: not compared (gaming mode)`),
  and `-Perf` and `-Hitch` report `DEFERRED (gaming mode)` instead of running, so no throttled
  record reaches `perf-history.jsonl` and no clean hitch run is judged beside a game; the rest of
  the run still passes or fails on its own stages.
- **The summary line**: `gaming mode: ON (until hh:mm), waited m:ss, shards 2, workers 1, threads
  12-15`, or `gaming mode: off`.
- **The format gate passes at once on a tree it already passed.** `FormatBeforeTests.ps1`, which
  `Land.ps1` runs on the merged tree (no hook runs it), writes a `format` stamp on a clean pass,
  keyed on `CSVM/`, `.editorconfig` and `Directory.Build.props` (`TreeStampCore.ps1`), and a tree
  with that key, in any worktree, neither formats nor builds. The key is taken after the run, since
  `dotnet format` writes, and only when the Rebuild exited 0.
- **The format gate throttles but never waits.** It runs `dotnet format` and its Rebuild under the
  same priority, affinity and build arguments, without the lock, since `Land.ps1` already holds
  the landing queue and its battery takes the lock after it. A throttled gate measured 170 s on a
  busy machine against 69 s unthrottled.
- **Not covered:** `RunGame.ps1` and `RunDev.ps1` (the user plays through them), and `ExportRelease.ps1`.
  `-WaitQuiet` is separate: it waits for scripted Godots whatever the mode.
- **Goldens that move under the game's GPU load are a determinism defect**, owned by #210; gaming
  mode reduces contention between test runs and is not a fix for one. How the goldens stage reports
  such a move is in the goldens stage's own paragraph above.
- **Off Windows** it is a no-op and says so once.
- `.\GamingMode.ps1 -SelfTest` checks expiry, tunable parsing and the lock across processes
  (waiting, naming the holder, DEFERRED past `maxWaitSec`, switching off mid-wait, a killed
  holder) against a private marker. `CSVM_GAMING_MARKER` (test-only) moves the marker, the lock and
  the waiter files, so a test never switches the machine into gaming mode; the engine's floor reads
  only the fixed path.
