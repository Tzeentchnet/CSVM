# PROJECT_CONTEXT.md

Tool-neutral project brief for CSVM. Any coding agent working in this repo should read this
file first, `CLAUDE.md` and `AGENTS.md` are thin, tool-specific pointers into it.

## ⚠ Keep the index files + `docs/` up to date

**This file is the compact, authoritative index of project context; deep detail lives in
`docs/`.** Update documentation in the same turn as the change it describes:

- Module purpose → the module's `## src/...` entry in `docs/architecture/<Namespace>.md`, reached through the index in `docs/architecture.md`. **An entry orients a reader: what the module is for, what it owns, and which other module to look at next. Nothing else.** Body at most 8 lines, 12 for the named highest-traffic modules; `CheckDocEntries.ps1` enforces the caps and the coverage in the commit gate. **`⚠` traps do not belong there.** A trap that constrains a future edit goes in the code, at the member it binds, under the comment caps below; a trap that is really format or decode knowledge goes in `docs/formats/` or `docs/org/`; a way a measurement misleads goes in `docs/verification.md`. **Read a module's entry there before modifying that module**, then read the code. Diagnosis narratives go in the landing commit's message body.
- A new, renamed or deleted module → its one-line bullet in `docs/architecture.md`'s Module index and its `##` entry in the namespace file, in the same edit. This file carries the namespace map, never a per-module list.
- Format / reverse-engineering knowledge → `docs/formats/`, or `docs/org/` when the page's claims come from the retail executable wholesale.
- The game files, the launch scripts, or the release scripts → `docs/tooling.md`.
- A way a MEASUREMENT can mislead (non-determinism, an instrument that manufactures its own answer, a masked effect) → `docs/verification.md`, as a transferable rule. A commit message alone buries it, nobody reads the log before starting work. Shape: a bold 1–2-line imperative + at most one sentence of measured evidence, no narrative.
- Landed work → the commit message body, what landed, how verified, outcome, plus tick the active plan's checklist and **swap** the "Current status" next-step pointer. The status section must be no longer after the landing edit than before it; the description of what landed lives in the commit and the plan, never here.
- Pure refactors with no external effect → usually no update needed. When in doubt, update.

**Budget and shape, this file is an index, not a narrative.** `CLAUDE.md` once grew to 162 KB because every session appended while nobody owned the total; three rules keep that from happening again:

- **Budget: this file stays under ~35 KB.** If a change would push it over, the content belongs in `docs/` and this file gets a *pointer* instead. Check with `(Get-Item PROJECT_CONTEXT.md).Length` before adding a paragraph, not after.
- **Shape: never restate a list another file already indexes, point at that file.** If a section here starts growing one line per *thing*, that list belongs in `docs/` with a pointer in its place.
- **"Current status" holds pointers and item IDs, never a description of landed work, in any tense.** The tripwire is size, over ~15 lines / ~2 KB means history crept in.

**Standing rule, AI-assistance disclosure.** Every outward-facing communication about this work discloses that it was done with the help of an AI coding agent: PR bodies, issues, discussion posts, comments, and any community writeup, not only an initial submission. Commits carry a `Co-Authored-By:` trailer naming the acting agent and model (e.g. `Co-Authored-By: Claude Sonnet 5 <noreply@anthropic.com>`), whichever agent actually did the work, not a fixed name. The user owns all upstream/community communication, so this is a constraint on what gets *drafted* for them, not an instruction to post anything.

## Project Description

An XWVM-style remake of **Crimson Skies** (2000, Zipper Interactive, Microsoft): a modern engine that plays the original game using the player's own legally-owned game files.

**Public home: <https://github.com/Laeresh/CSVM>** (`origin`, branch `main`). The repo is named **CSVM**; use that name in outward-facing text and as the CC-BY attribution target for `docs/formats/`.

## 🚫 Hard rule: no game assets in version control, ever

Public open-source project under the **XWVM legal model**: the repo ships **code and documentation only**. Game files, extracted assets, ZBD contents, screenshots of hexdumps containing bulk asset data, reproduced game code or decompiler output, none of it gets committed or published. The importer reads the player's own install at runtime. `.gitignore` enforces this for `CrimsonSkiesGame/`, `extracted/`, and `tools/`; keep it that way when adding directories.

**Licensing.** Code is **GPL-3.0-or-later** (root `LICENSE`); `docs/formats/` is **CC BY 4.0** (`docs/formats/LICENSE`) so the format knowledge is reusable by permissively-licensed projects. New code files need no per-file header, the root `LICENSE` plus the `README.md` notice covers the repo. Releases ship no third-party extractor: CSVM's own C# readers read the game files, and `README.md`, `packaging/README*.md` and the third-party notices credit [TerranMechworks/mech3ax](https://github.com/TerranMechworks/mech3ax) in one linked line. Do not relicense any part permissively without checking the licences of what the release links. `README.md` also carries the not-affiliated-with-Microsoft disclaimer and the AI-assistance disclosure.

## Scratch / probe output

When generating temporary artifacts, probe images, screenshots, rendered
previews, debug dumps, golden-test captures, etc., always write them into
`./.scratch/` inside this workspace. Create the folder if it doesn't exist.

- Do NOT write scratch output to the OS temp directory
  (e.g. AppData\Local\Temp\claude\...). Files there aren't reachable from
  VS Code's Explorer and clickable links to them don't resolve.
- Use descriptive filenames (e.g. `probe_full.png`, `zbd_texture_dump_01.png`)
  rather than UUIDs, so they're easy to find in the sidebar.
- When you produce such a file, print its workspace-relative path
  (e.g. `./.scratch/probe_full.png`) so it can be opened directly.
- `./.scratch/` is a tmp folder. If anything needs to stay as evidence move it into `./analyis`

## Architecture & key decisions

- **Engine:** Godot 4 .NET (C#). Reads the game files in place, from an install, a drive, an `.iso` or a `.cue`/`.img`, through its own C# readers (`CSVM/src/Extraction/` for the sources, the containers and the ROF half, `CSVM/src/Mech3/*Zbd.cs` and their siblings for the ZBD formats), no Mech3DotNet or other package dependency and no extraction step. unzbd's output (mech3ax's extractor, the build v0.4.0 bundled) is read only from an opt-in modding folder a modder names.
- **Format reverse engineering:** recorded in `docs/formats/`, checked by model diffs of the C# readers against unzbd's output (`CSVM.Tests/ModelDiff.cs`) and by the goldens. CSVM's readers build on the format research of [TerranMechworks/mech3ax](https://github.com/TerranMechworks/mech3ax). The local, git-ignored `tools/mech3ax/` checkout is a read-only reference for edge cases; nothing from it is pushed, mirrored or shipped.
- **Flight model:** parameterized by plane stats from the zrdr reader files, over the model decoded from the retail executable in [`docs/org/flightModel.md`](docs/org/flightModel.md), which is the authority for every flight quantity.
- **Division of labor:** the AI agent writes the C# readers, Godot code, and docs; the user reviews, playtests flight feel, and owns upstream/community communication.
- **Git: commit to `main`.** This is a single-developer repo with no internal PR workflow, so **do not create a branch** when asked to commit, commit straight to `main`. The user will say so explicitly if a particular change should go on its own branch. Pushing is still never automatic: commit when asked, push only when asked. On Linux, a branch and a PR instead (`docs/tooling.md`, "Developing on Linux").

## Coding conventions
- Comments state what and why, briefly, never provenance (dates, plan/milestone/item references), never history, never instructions to a reviewer. If a comment's only content is where a change came from, it should not exist.
- **Use the terms in [`CONTEXT.md`](CONTEXT.md)**, and never a word that file lists under `_Avoid_`.
- **Comment length is capped, in `CSVM/src` and `CSVM.Tests`.** A comment block over its cap fails the commit; [`CheckCommentCaps.ps1`](scripts/CheckCommentCaps.ps1) is what the hook runs, and what you run yourself while editing.

  | comment | cap |
  |---|---|
  | `///` on a type | 12 lines |
  | `///` on a member | 6 lines |
  | `//` above a declaration | 6 lines |
  | `//` above a statement | 3 lines |

  Sentences are ≤ 25 words; a block is ≤ 6 sentences and covers one topic. A warning states the
  prohibition first and the reason second: `⚠ Do not remove the seen dedup; C1 and C4 still need it.`
- **What a comment holds depends on what it is attached to.** Above a statement, the code says the
  what, so the comment says only why. Above a `const`, field or member, the value itself is
  unrecoverable from the code, so the comment holds the binding rule and a pointer to the decode:
  `docs/org/<module>.md` or `docs/formats/<format>.md`.
- **Evidence lives in `docs/`, not in a comment.** Measurement tables, refuted hypotheses and how a
  value was arrived at go on the module's docs page. Before cutting a block, check that page
  actually covers the claim, and write it there in the same commit if it does not. The removed
  prose goes in the commit message body, as diagnosis narratives already do.
- **No XML doc on private members**, and no `<para>`, `<b>`, `<i>`, `<list>` or `<item>` anywhere:
  the build generates no documentation file (`.editorconfig` silences SA0001 for that reason), so
  they render for nobody. `<see cref>` and `<c>` stay; the IDE reads them.
- **Inspection labs are opt-in.** A lab builds no UI and changes no pixel until its key or its
  `--debug-*` flag is used, so an ordinary run and the pinned golden sweep never see it.
- **Every formatted number uses `CultureInfo.InvariantCulture`.** A German-locale machine
  otherwise renders `0,5` and corrupts logs, reports and parsed round-trips.
- **UI text is labels, figures, and refusals.** A refusal stands only where the player would otherwise try
  and fail. No sentence explains a feature, a rule, a side effect or what is missing; the
  [`stop-describing-ui`](.claude/skills/stop-describing-ui/SKILL.md) skill applies this rule to a screen.
- **A player-facing line of the remake's own lives in `CSVM/data/text/<language>/<area>.json`**, read
  through `Lines`, never as a literal in C#. `en` holds every key; a line added there gets its `de` and `ja` too.
- **Log through `Log`, never `GD.Print`, `GD.PushWarning` or `GD.PushError`.** Only `Log` reaches
  the file sink and the `--log=` filter, so a line printed or pushed past it is invisible to every
  scripted run and suite. Report a failure with `Log.Warn` or `Log.Error`.

## Repo layout

One line each, **the game files, the launch scripts and the release scripts are in `docs/tooling.md`**; none of it is needed to write engine code.

- `CSVM/`, the Godot 4 .NET project (the actual remake; committed). See "Godot project" below.
- `CSVM/shaders/`, shared `.gdshaderinc` blocks `#include`d by the generated shaders (instance-uniform order, sRGB, fog, lights, clock).
- `CSVM/data/`, **committed** hand-authored engine config (not extracted assets), loaded via `res://`. Holds `stock_loadouts.json` (the 11 planes' stock weapon fit; see `docs/formats/loadouts.md`) and `effect_pools.json` (per-root effect-template pool sizes; see `docs/architecture/Utils.md` on `EffectPools`), and `vr_cockpits.json` (per-plane VR interior scale and seated eye offset; see `docs/architecture/Flight.md` on `VrCockpits`).
- `CSVM.Tests/`, the xUnit project (`dotnet test`): reader units on hand-authored fixtures + `extracted/` golden counts, skipped when absent.
- `CrimsonSkiesGame/`, the user's retail install (git-ignored): ZBD archives in `CrimsonSkiesGame/ZBD/` as chapters `C1`–`C5`, each with `IA1` / `M0x` / `MP1`–`3`; cutscenes are plain MPGs in `CrimsonSkiesGame/GOSDATA/ASSETS/GRAPHICS/MPG/`.
- `extracted/`, a developer's unzbd output (git-ignored), the model diffs' oracle and an example modding folder; nothing reads it unless named. Layout: `docs/tooling.md`.
- `RunGame.ps1` / `RunDev.ps1`, play and dev launch scripts (build + Godot; dev one prompts). Details: `docs/tooling.md`.
- `scripts/`, every other tooling script below; the root keeps only `RunGame.ps1`, `RunDev.ps1` and `GamingMode.ps1`. Run them as `.\scripts\<name>.ps1` from the repo root.
- `RunTests.ps1`, one command, one exit code: build → `dotnet test` → `--run-tests` (`-Shards`, default 6 shared shards, plus one per alone suite) → goldens (`-GoldenWorkers`, default 4) → perf (`-Perf`, A/B'd via the git-ignored `perf-history.jsonl`) → hitch (`-Hitch`, opt-in and last). The complete run is the landing gate; `-Release`, the battery before a release, adds the suites of `SuiteCatalog.ReleaseTier`, the windowed shader-text check and the golden shots marked `"release": true`. Details: `docs/tooling.md`.
- `SetupLinux.sh`, one-time Linux / Steam Deck setup. Details: `docs/tooling.md`, "Developing on Linux".
- `RunCiSuites.ps1`, CI's engine stage, runnable on Linux or macOS: `--run-tests=tier:ci` headless over the `--synthetic-data` tree, judged from the report. Details: `docs/tooling.md`.
- `ExportRelease.ps1`, builds, headless-imports, and exports the "Windows Desktop" release preset to `.scratch/export/CSVM.exe`; checks the export templates are installed and creates `.scratch/export/` if missing before starting. Details: `docs/tooling.md`.
- `PublishRelease.ps1`, the publish in one run: version, `ExportRelease.ps1 -Linux`, `sandbox/LinuxRelease.ps1` on the tarball, both archives' SHA-256s, the annotated tag on the commit that was built, and the GitHub release carrying the zip and the tarball (`-NotesFile` for the prose above the generated sections, `-DryRun`, `-TagSuffix` for a rehearsal run). Refuses a dirty tree or an existing tag, and never re-points one. Details: `docs/tooling.md`.
- `RunSandbox.ps1`, runs a release zip in a clean Windows Sandbox and collects what happened (`-NoVGpu` is the below-the-renderer-floor machine, `-Driver` chooses what runs inside, `-MapReadOnly` adds host folders the zip does not carry). Details: `docs/tooling.md`.
- `sandbox/`, the driver scripts `RunSandbox.ps1` runs inside the sandbox; `RendererFloor.ps1` launches the build, records the windows, dialogs, screenshots and logs, and flies a chapter when an install is mapped. `LinuxRelease.ps1` is the host-run Linux sibling: the tarball unpacked in WSL, the install copied in with its own `--copy-game-files`, and the in-engine suites run headless from it over that copy (`-NoSuites` for the copy alone). Details: `docs/tooling.md`.
- `RunProbe.ps1`, **every ad-hoc scripted Godot launch goes through this** (`--screenshot=`, `--dump-*`, one-off `--run-tests=`): hidden desktop + streams redirected to files, so nothing flashes on screen or prints over the calling terminal. Never invoke the Godot exe directly for a probe. Details: `docs/tooling.md`.
- `HiddenDesktop.ps1`, dot-sourced by `RunTests.ps1`: runs every launch on a separate Windows desktop so no test window ever appears on screen. Details: `docs/tooling.md`.
- `XrSimFeature.ps1`, dot-sourced by `RunTests.ps1`, `RunProbe.ps1` and `RunGame.ps1`: sets the `csvm_xr_sim` feature tag around a launch that asks for `--xr-sim`. Details: `docs/tooling.md`.
- `JobObjectCore.ps1`, dot-sourced through `HiddenDesktop.ps1`: one kill-on-close job object per `RunTests.ps1`/`RunProbe.ps1` run, so a killed runner takes its children with it (`JobObject.ps1 -SelfTest`). Details: `docs/tooling.md`.
- `MemoryLedger.ps1` over `MemoryLedgerCore.ps1`, the machine-wide memory ledger admitting every scripted Godot launch (`RunTests.ps1`, `RunProbe.ps1`, a scripted `RunGame.ps1`/`RunDev.ps1`), so concurrent sessions queue instead of exhausting RAM; `status` prints it, `-SelfTest` checks it, and `CheckGodotCommand.ps1` blocks a direct Godot launch from an agent shell. Details: `docs/tooling.md`.
- `GamingMode.ps1 on|off|status`, the command line over `GamingModeCore.ps1` (which the runners dot-source), gaming mode: while the user plays, a `RunTests.ps1` run of the whole engine catalog or the goldens is deferred at once and listed as owed, smaller `RunTests.ps1` and `RunProbe.ps1` runs from every worktree queue behind one machine-wide lock and run throttled (priority, CPU threads), and the format gate throttles without waiting; `-SelfTest` checks it. Details: `docs/tooling.md`.
- `TreeStampCore.ps1`, dot-sourced by `RunTests.ps1`, `FormatBeforeTests.ps1` and `CheckPushGreen.ps1`: a key over chosen paths as a working tree or a commit holds them, and the stamps (in the common git directory, shared by every worktree) that record a complete battery PASS or a clean format gate on a key. `CheckPushGreen.ps1` is the pre-push check over the green stamp (`-Install` copies `scripts/hooks/pre-push` into the git directory, `-SelfTest` checks keys, stamps and the hook).
- `GoldenLedger.ps1` over `GoldenLedgerCore.ps1`, the goldens ledger: every goldens run and every golden move (an Enhanced `FLAKE`, a move that stayed, a re-render with no hash or one a deferral stopped, a Faithful red) appended by any worktree's goldens stage to the main checkout's git-ignored `goldens-ledger.jsonl`, which outlives the run tree; bare prints it grouped by shot, `-SelfTest` checks it. Details: `docs/tooling.md`.
- `CleanScratch.ps1`, sweeps `.scratch/` artifacts, finished `.claude/worktrees/` agent worktrees **and the unit suite's `%TEMP%\csvm-tests` scratch** (`-?` lists its switches). Spares backups, dirty worktrees and a temp root a live test run owns; leaves branches alone by default.
- `CheckCommentCaps.ps1`, the comment-length caps above, over `CSVM/src` and `CSVM.Tests`. Bare for the file:line list, `-Summary` for one line per file worst-first, or with paths for just those files. The line caps cover the whole scope; the 25-word sentence cap and the six-sentence block cap cover only the comment blocks the working tree has changed against HEAD (every block of a file named on the command line), since the tree carries older debt and a block is fixed by whoever next edits it. Scans the worktree the script file itself lives in, not the caller's working directory, so it is correct from any worktree regardless of where it is invoked. A pre-commit hook runs it; run it yourself while editing.
- `New-ItemId.ps1`, mints the next `CAP-`/`PT-` item ID (`-Kind PT`, optional `-Count n` to reserve a block). The counter sits in `.git/item-id-counters.json`, shared by all worktrees, incremented under an exclusive lock, so concurrent sessions can't mint the same number. **Never assign an item ID any other way, and run it for EVERY id rather than once per session**, deriving the next id by adding 1 (or reusing one it handed you earlier) leaves the counter behind the file, so the invented number is handed out again on the next call. Use `-Count n` when you need several at once. A pre-commit hook fails the commit if `playtest.md` defines an ID twice.
- `MakeVegetationModel.ps1 -Species <name>`, regenerates one vegetation model headless in Blender 5.2, with renders beside its card in `.scratch/vegetation/`. Details: `docs/tooling.md`.
- `ConvertCareerNations.ps1 -Kmz <path>`, rewrites `CSVM/data/career_nations.json`, the career map's nation polygons, from the local fan atlas KMZ (never committed); the same KMZ gives a byte-identical file. Details: `docs/career-mode.md`, "The strategic map".
- `python PaintCareerChart.py <tmp>`, repaints the career chart's sheet, `CSVM/data/career_map_chart.jpg.bin`, as a printed political map with the nations' names, from Natural Earth's 1:10m vectors and relief raster under `<tmp>` (public domain, kept local, never committed); the same inputs give byte-identical files. Details: its header, `docs/architecture/UI.md`.
- `RenderLogbookPlaceholders.ps1`, rewrites the career logbook's placeholder art, `CSVM/data/logbook/*.png.bin` and `slots.json` (the slot list), by drawing each object of the career UI prototype (`analysis/career-ui-prototype/`) in headless Edge or Chrome at twice its authored size on a transparent ground; a contact sheet goes to `.scratch/logbook-placeholders/`. The pixels follow the browser's version. Details: the script's header.
- `RenderLogbookArt.ps1 [-Slots a,b]`, renders the career logbook's final art over the placeholders from the Blender scene `CSVM/data/logbook/blender/logbook_scene.py`, headless in Blender 5.3, and saves the built scene as `logbook_scene.blend` beside it; a slot the scene does not draw keeps its placeholder. Details: the script's header.
- `InstallSdl2.ps1`, downloads the pinned SDL2 runtime the game reads flight sticks through into `tools/sdl2/`, SHA-256 checked; run once in the primary checkout (`-Verify` checks without installing). Details: `docs/tooling.md`.
- `server/`, the master server for internet play (games list, join codes, WebRTC signalling, TURN credentials) and its deployment; `InstallWebRtc.ps1` fetches the WebRTC library the game needs for it. Details: `server/README.md`, `docs/tooling.md`.
- `tools/`, downloaded binaries (git-ignored): the Godot 4.7 .NET editor, the SDL2 runtime, and the local `tools/mech3ax/` checkout, a read-only reference that nothing builds, ships or pushes. The Linux release (`ExportRelease.ps1 -Linux`) also needs WSL Debian with `tar`. Details: `docs/tooling.md` (`-Linux`).
- `analysis/`, **committed** read-only analysis scripts + their `FINDINGS.md`, one dir per question. For instruments whose result `docs/` cites, because `.scratch/` is swept. No game data in them, ever. A directory no live file cites is deleted; the tag `analysis-archive` marks the tree before the bulk retirement, so `git show analysis-archive:analysis/<dir>/FINDINGS.md` recovers a retired one.
- `analysis/goldens/manifest.json`, the golden-image tripwire: the pinned `--det` shots as command line + raw-pixel md5. Hashes only, never pixels.
- `analysis/verification-budgets.json`, `RunTests.ps1`'s per-stage and total wall-time budgets ("Development verification loop" below has the awareness-only rule that reads them).
- `analysis/engine-suite-weights.json`, the measured per-suite engine weights the shard planner divides the catalog by, so one tree shards the same way every run.
- `docs/tooling.md`, the game files read in place, the launch scripts, and the export and publish scripts.
- `docs/architecture.md`, the Module index, one line per `CSVM/src` module, routing to `docs/architecture/<Namespace>.md`, where each module has one `##` entry (purpose, what it owns, what to read next). **Read a module's entry before changing it.**
- `docs/formats/`, the public reader-format reference, one page per format family; `README.md` is the index + shared reader conventions.
- `docs/cli.md`, the full per-flag CLI reference (this file keeps only the day-to-day table).
- `docs/verification.md`, how to verify a change here, and how the instruments lie. Read before measuring anything.
- `docs/menu-presentations.md`, the menu presentation contract read end to end (registration, lifecycle, features, seats, options, audio, launch, return, assets, the namespace seam) and the checklist a further presentation follows.
- `docs/PLAN-<name>.md`, the live plan, scheduled work as a checklist; "Current status" names the active one. **A completed plan is deleted in its closing commit, not archived**: the commit message records that it completed and what its last item was. Landed work is recorded in commit messages (`git log --grep=<ID>`). Live prose cites a completed plan by name and item (`PLAN-cockpit-panel C20`), never by path, and cites the pre-commit-message development log as "the archived development log". Both are read back from git: `git log --all --oneline -- docs/PLAN-<name>.md docs/plans/PLAN-<name>.md` finds the deleting commit `<sha>`, and `git show <sha>^:<path>` prints the file. The tag `docs-archive` marks the tree before the bulk removal: `git show docs-archive:docs/HISTORY.md` is the archived development log, `git show docs-archive:docs/plans/plans.md` the index of every plan completed up to it. The plan skeleton is `docs/agents/plan-template.md`; `/new-plan` scaffolds from it.
- `playtest.md`, the at-the-controls checklist filed before the issue tracker, holding **only what is actionable today** (`PT-nn`) plus one consolidated list of owed captures of the original (`CAP-nn`), each naming the item it unblocks. IDs are permanent. A test blocked on an unlanded fix does not live here, it rides its issue as a *Playtest after fix* note and comes back when the fix does. A `BL-NNN` cited anywhere is a closed item of the retired backlog file, read back with `git log --grep=BL-NNN`.
- `playtest/`, captures staged for a `playtest.md` item, one subfolder per ID (`playtest/PT-03/`). Git-ignored, and unlike `.scratch/` **not swept by `CleanScratch.ps1`**, they survive until the item closes, then the folder goes with it.
- `OriginalScreenshots/`, user-captured reference shots + videos from the original game (git-ignored). `docs/` cites these by filename as evidence, so those citations resolve only in the user's local tree, **ask the user if a referenced capture is missing.**

### Development verification loop

- **During an edit, run the smallest red/green surface.** For one engine suite use
  `.\scripts\RunTests.ps1 -Suite <suite> -SkipUnits -SkipGoldens` (exact name; `-Filter` is still the
  substring form); for a unit use
  `dotnet test CSVM.Tests/CSVM.Tests.csproj --no-build --filter "FullyQualifiedName~<test>"`, or
  `.\scripts\RunTests.ps1 -UnitFilter "FullyQualifiedName~<test>" -SkipEngine -SkipGoldens` for the same
  filter with the summary block. Both loops measure about 3 seconds warm. The hitch check is opt-in
  (`-Hitch`), so nothing has to be passed to keep it out of them.
- **Broad development confidence is `.\scripts\RunTests.ps1 -Quick`:** build, the checked-in quick unit
  tier and quick engine tier, no goldens and no hitch, with every omitted surface printed as a
  `not checked:` line. A selector or filter matching nothing fails its stage rather than passing
  empty.
- **A commit on a worktree branch needs its targeted surface and `-Quick` green; the complete
  `.\scripts\RunTests.ps1` runs once per merge into main, on the merged tree.** `.\scripts\Land.ps1
  -Worktree <wt> -Message "Merge <branch>: ..."` does all of it (merge main in, the format gate, the
  complete run, a `Verification:` commit, the `--no-ff` merge into main) under one machine-wide lock, so concurrent
  landings queue instead of each invalidating the last one's run; land every branch through it, and
  its header lists the exit codes. Targeted and quick runs are partial by
  design and never satisfy that landing gate, with one exception: a landing with others queued
  behind it lands on `-Quick` and owes the complete run to the last of the queue, which runs it on
  main plus every such landing (a failure names them as suspects). `CSVM.Tests/`-only,
  documentation, and tooling changes do not require the full run to land.
- **Formatting and StyleCop are checked once, at the landing.** `Land.ps1` runs
  `FormatBeforeTests.ps1` (`dotnet format`, then a Rebuild that blocks on StyleCop warnings) on the
  merged tree when `CSVM/`, `.editorconfig` or `Directory.Build.props` differ from main's, commits
  what it reformats on the branch as a `Format:` commit before the battery, and stops with exit 6
  on a warning it cannot fix. No hook runs it before `dotnet test`, a commit or `RunTests.ps1`;
  run `.\scripts\FormatBeforeTests.ps1 -Root <wt>` by hand for an early verdict.
- **A complete PASS writes a green stamp** keyed on the content of `CSVM/`, `CSVM.Tests/` and
  `analysis/goldens/`, shared by every worktree. The plain complete run on stamped content prints
  `already green` and exits 0 without running (`-Force` runs it), so main after a merge of a
  stamped tree costs nothing. The pre-push hook (`CheckPushGreen.ps1`) refuses a push to main whose
  tip carries no stamp or whose new lines fail the content checks; `-Commit <rev>` asks about one commit.
- **A landing over a red battery carries a waiver in its own commit body**, one line per failing
  suite: `Waiver: <suite> (owned by #N): <why the landing does not wait for it>`. The
  owner is the open issue that tracks the failure, filed before the landing if nothing tracks it
  yet. The waiver is a record, not a permission: a known red suite still makes every later battery
  ambiguous, so its owner keeps its priority and a waiver is never the way past fixing it. The
  content gate (`CheckWaiver.ps1`, reached from `CheckCommitContent.ps1`) checks only the form of a
  `Waiver:` line in a message given by `-m` or `-F`. It cannot know whether the battery was red, so a red landing with no waiver line
  passes it; whoever lands the change (the orchestrator, for a run) checks the reported battery
  result and refuses a red one without a waiver.
- **`result: DEFERRED` (exit 3) is neither pass nor fail**: a launch waited past the memory ledger's cap
  or met the memory floor, `CSVM.dll` was rebuilt under the run, `-WaitQuiet` ran past its cap,
  or the gaming-mode lock wait did (`docs/tooling.md`); re-run it, and never land on it.
- **Start `RunTests.ps1` with `run_in_background` and wait until it exits**; a subagent waits with
  Monitor and never ends its turn while a run is live. Gaming mode (`GamingMode.ps1 status`) can
  switch on at any time. A run that holds the whole engine catalog or the goldens then ends
  `DEFERRED` at once: go on with `-Quick` and targeted runs, report the complete run as owed, and
  run it once `status` reads off. A smaller run queues behind one machine-wide lock and runs
  throttled, so it can pass the 10-minute foreground cap.
- **To start on a quiet machine, pass `-WaitQuiet`**, which waits for every scripted CSVM Godot to
  end (never the user's own play) and names each one; write no wait loop of your own. A red that matches `docs/verification.md`'s
  known environmental reds is rerun alone with the command given there.
- **Every test stage prints its wall time against a budget from `analysis/verification-budgets.json`.**
  An `over budget` marker is awareness only and never changes the exit code, because a busy
  workstation must not fail correct code; `docs/tooling.md` holds the rule that set the numbers.

## Godot project (`CSVM/`)

Godot 4.7 .NET, C# / net8.0. Build & run:

```
dotnet build CSVM/CSVM.sln
GODOT --path CSVM res://scenes/Main.tscn -- --plane=player_bhawk
```

(First time only: run with `--headless --import` once before running scenes.)

**Module map, the index at [`docs/architecture.md`](docs/architecture.md) routes to the per-namespace file `docs/architecture/<Namespace>.md`.** Find the module in that index, then read only its `##` entry: `Grep "## src/Flight/Airframe/FlightModel.cs" -A 12 docs/architecture/` returns the whole entry. Read a module's entry before changing it.

- `src/Mech3/`, extraction readers, the GameZ→Godot builders, and the animation runtime: install → live world.
- `src/Flight/`, the aircraft as a flying, shooting, damageable thing, plus its HUD and stunt mode, in eight sub-namespaces, one folder each: `Airframe/` (`FlightController.cs`, the flying node, and `FlightModel.cs`, its physics, with collision and damage), `Weapons/` (fire control, the projectile pool, targeting, turrets), `Ai/` (the AI pilot and the surface hulls), `Camera/`, `Hud/`, `Modes/` (stunt, Dogfight, pause), `Hangar/` (the custom plane) and `Audio/`.
- `src/Effects/`, particle systems: puffers, the ambient cloud field, precipitation, the world wind.
- `src/UI/`, the menu screens, splitscreen rig, and the inspection labs (each with a scripted `--debug-*` twin), in six sub-namespaces, one folder each: `Boards/` (the widget library: the composed board and its view, the board menu and menu input, the splitscreen rig, the layer order), `Campaign/` (the campaign pages and the scrapbook), `Screens/` (the seat input, boot, cinema, load, pause and results boards), `Hangar/` (the plane-picking tables), `Overlays/` (debug and HUD overlays) and `Labs/`, beside `Menu/`, the presentation seam (`docs/menu-presentations.md`).
- `src/Video/`, the managed MPEG-1 decoder for the install's `.mpg` cinemas: system-stream demux, video decode, frames as pixel buffers. Holds no engine type.
- `src/Utils/`, session-wide services: clock, log, seed, shader time, config, startup profile, options, graphics mode. Determinism lives here.
- `src/Testing/`, the in-engine assertion harness behind `--run-tests`: the suites, their registry and fixtures. Nothing outside it depends on it except the `--run-tests` dispatch.
- `src/Tooling/`, runtime and editor tooling: scripted probes, captures, glTF export, synthetic data and the campaign mission editor.
- `src/Bindings/`, the input binding model and the named-action seam: device identity, the tagged control, the binding list an action resolves through, the registry that resolves a device identity to a live pad, the seat device state a polling site reads its pad set through, a player's action map resolved once per tick, and the shipped default keymap with its versioned per-player file.
- `src/Sticks/`, flight sticks Godot does not enumerate, read through the pinned `SDL2.dll`: the gap-filling stick roster, its hot-plug and input gate, the per-frame pump, the per-model profile files and the generic single-stick default.
- `src/Launch/`, the composition root: `Launcher.cs`, the Main.tscn root, and `GameSession.cs`, the per-launch session node it instantiates.
- `src/Session/`, five sub-namespaces, one folder each: `InstantAction/`, `Campaign/` (the campaign director and the profile), `Roster/` (the aircraft aggregate, livery and spawn resolution, the AI generators), `World/` (the simulation step, weather, effects, zeppelins, turrets, cutscenes) and `Objectives/` (the mission script and its rules).
- `src/Net/`, the network seam: the transport interface a session sends byte payloads through, the in-process loopback carrier with its injected latency, jitter and loss model, the ENet carrier a match ships over, and the seat, handshake, clock and remote-pose records around them. Only the carriers name an engine type.
- `src/Spec/`, the launch args as one immutable value (`SessionSpec.cs`) and the enums beside it.
- `CSVM.Tests/`, the xUnit project: engine-free reader units. Anything reaching `GD.*` or a live `Node` belongs in `src/Testing/` instead.

Highest-traffic modules, so the common cases skip the index: `GameSession.cs` (session build), `FlightController.cs` (the flying node), `FlightModel.cs` (physics), `SceneBuilder.cs` (every mesh), `WorldBuilder.cs` (chapter worlds), `AnimRuntime.cs` (world animation), `Projectile.cs` (weapon fire), `Suites.cs` (golden counts).

### User args (after `--`)

**Flight is the default.** Any content arg builds a *flight* unless `--viewer` is present: `--plane=player_fury` flies the Fury and `--chapter=C4` flies over C4. `--viewer` gives the static inspection view, where the livery / mesh labs live. The damage lab now lives in both, F19 in `--viewer` drives a parked plane's visuals, F19 in `--fly` drives the flown plane's real HP, so `--fly` is redundant except with `--damage=`, which picks the parked viewer unless flight was asked for by name. A bare launch (no content arg) shows the launchscreen.

Every flag is in [`docs/cli.md`](docs/cli.md), which opens with an index of every flag, grouped. Look a flag up there by name (`Grep "--screenshot" docs/cli.md`) rather than reading the file whole. The flags a scripted check leans on most are `--screenshot=`/`--frames=`/`--shots=` (frames are a sim coordinate, not a wall-clock delay), `--det` (implied by every flag that ends a session by itself), `--run-tests[=filter]`, `--pos=`/`--direction=` (quote comma args in PowerShell), `--no-pads` and `--log=`.

Every run writes every `Log` line to `.scratch/logs/<mode>-<stamp>.log`, whatever `--log=` sets for the console, and that includes a debug line for each discrete flight command a player presses (`press P1 Respawn`). Tools beside the repo: ffmpeg comes with Python's `imageio_ffmpeg` (`python -c "import imageio_ffmpeg; print(imageio_ffmpeg.get_ffmpeg_exe())"`), and Godot is under `tools/godot/` in the main checkout.

the player controls during development are in `docs/controls.md`. **change them if the player input changes**

### Format gotchas

**The cross-cutting gotchas that bite constantly live in [`docs/formats/gotchas.md`](docs/formats/gotchas.md)**,  **Read it before writing any reader, transform, or shader code.**

**Never work out which campaign mission `CM17` is: [`docs/formats/campaign-missions.md`](docs/formats/campaign-missions.md) is the `CM01`-`CM24` ↔ `C<n>/M0<n>` ↔ `seq` lookup, both directions.**

Full validated format documentation lives in **`docs/formats/`**, one page per format family. **`README.md` there is the index + the shared reader conventions; start there** rather than duplicating its table here. **Rule: new decodes land with their docs page in the same change.**

## Agent skills

- Issue tracker: GitHub Issues on `Laeresh/CSVM` via `gh`, with `backlog`/`playtest`/`capture` labels in place of new `PT-`/`CAP-` ids. `playtest.md` holds only the entries filed before the switch, until each closes; `docs/PLAN-*.md` is still the live plan. See [`docs/agents/issue-tracker.md`](docs/agents/issue-tracker.md).
- Triage labels: the five canonical roles, unrenamed, created on the repo. See [`docs/agents/triage-labels.md`](docs/agents/triage-labels.md).
- Domain docs: single-context; glossary in `CONTEXT.md`, structural decisions in `docs/adr/`, the rest in `docs/` and git history. See [`docs/agents/domain.md`](docs/agents/domain.md).

## Current status / next step

Use the targeted/quick development loop above, then verify landed code with the complete
**`.\scripts\RunTests.ps1`**;

Generated worlds: the desert, island and plains biomes live on the genworld branch, which the career branch merges; [`docs/generated-biomes.md`](docs/generated-biomes.md) is how to add a biome, from a chapter or from a look brief. The active plan there is [`docs/PLAN-appalachia-biome.md`](docs/PLAN-appalachia-biome.md), the ridge-and-valley biome; its brief is signed, its ground pictures, tree models, ridge field, river course, inland water, rail line, coal-town models, forest cover, set-piece models and farm, lumber-camp and hideout models are in (`--stage=generated:appalachia,<seed>`), the Plains and the desert lay a rail on about two worlds in three, every biome reads its light and clouds from its own files, this one has its own hazy-afternoon sky and its models die with effects of our own, a morning valley mist lies in its valleys (D10, `--sky=mist`), its coal towns and spoil heaps stand at the rail's sidings, a sortie over it places a flak battery and supply dump of its own (E21), the forest's edge along a creek is drawn per pixel (C26), the ground's edge strips no longer streak in any biome (C27), a creek narrows down a slope and runs under the trees (C28), Bluefield is a port on the career's chart with Coal as a trade good (G19, first part), patrols fly down the valleys and through the water gaps (G18, first part), farms with strip fields lie along the valley floors (F15, the build time open), lumber camps stand below the cut-overs and pirate hideouts with a dirt strip lie on remote valley floors, a struck hideout's reserve taking off from the strip (F16), the rail crosses the river on a stone viaduct and runs through a ridge in a tunnel a plane can fly (F17, the dam parked), and its next items are F17's open notes.

Career mode phases 1 to 5 are closed (PLAN-career-loop, PLAN-career-wingmen-market, PLAN-career-zeppelin-travel, PLAN-career-full-board and PLAN-career-living-sky); their at-the-controls checks are PLAN-career-logbook E54's batch. In progress: [`docs/PLAN-career-logbook.md`](docs/PLAN-career-logbook.md), the career's screens redrawn at 16:9 in the chart-table design. Next: [`docs/PLAN-career-legends-coop.md`](docs/PLAN-career-legends-coop.md), career mode phase 6 (the Legends acts, co-op guests, the career options and Ironman), written and not started. Trains on the generated rails (#496, PLAN-trains) are closed: the train defence and train attack jobs on the railed biomes; the train rescue job is #604. Authored scenarios are in: [`docs/guides/scenario-editor.md`](docs/guides/scenario-editor.md) is how to make one (`--scenario-editor`).

Campaign mission editing (`feature/campaign-mission-editor`), active plan: [`EDITORPLAN.md`](EDITORPLAN.md), D33 in progress; C21–C28 and D31–D33 verification pending.
Run the complete **`.\scripts\RunTests.ps1`** before merging the editor branch.
