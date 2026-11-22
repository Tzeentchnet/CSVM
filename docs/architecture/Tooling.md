# Tooling

The runtime and editor tooling over CSVM's readers: the `--dump-*` probes and their wrappers,
captures, golden-image hash, glTF export, synthetic-data tree and campaign mission editor. The game
and `CSVM.Testing` both depend on this namespace; the one call from here into the harness is
`--run-tests`' dispatch in `ProbeRunner.cs`.

One `## src/...` entry per module, body at most 8 lines, 12 for the highest-traffic modules.

Traps do not live here; the rule is in `docs/architecture.md`.

## src/Tooling/Probes.cs
The assertion cores behind the `--dump-markers` / `--dump-weapons` / `--dump-loadout` /
`--dump-flight` / `--dump-mips` / `--dump-ai` / `--dump-moonlit` / `--damage-test` / `--effects-test` reports. Each
probe does the work once and returns both halves: the report text a flag prints and writes, and the
structured verdict a `--run-tests` suite asserts on, so a dump and the suite reading it cannot
disagree. The envelope, effects, damage and debris-shading sweeps each carry their thresholds, row
order and sources at their own members. The reachability half of a flight row is
`EnvelopeMargins.cs`, the suites asserting on these verdicts are the `Testing/*Suites.cs` modules,
and the branch vocabulary is [../org/flightModel.md](../org/flightModel.md).

## src/Tooling/EnvelopeMargins.cs
The reachability half of the flight-envelope report. `Sample` reads one completed `FlightModel`
step's public state and keeps, per scenario, the distance to each term that could have bounded it
(the G clamp, the C_L ceiling, the AOA window, the stall speed, the altitude band, the dive cap);
`Take` formats that as the row's `margins:` line, and across an airframe it also records which of
`Branches` the scenarios reached. Nothing here feeds a force. Read `Probes.cs` for the report it
lands in; the branch names and which instrument drives each unreached one are in
[../org/flightModel.md](../org/flightModel.md), "Parity ledger".

## src/Tooling/GoldenShot.cs
The engine half of the golden-image tripwire: `PixelHash(Image)` (md5, lower-case hex) and
`Adapter()` (`"<gpu> / <api>"`). Called at the `--screenshot` save site, which prints
`[core] shot pixmd5=… size=… gpu=…` on every capture; `RunTests.ps1`'s `goldens` stage parses that
line and compares against `analysis/goldens/manifest.json`. The Launcher's `[perf] gpu=` line
reads `Adapter()` too.

## src/Tooling/MemoryAdmission.cs
The engine's side of the machine-wide memory ledger `MemoryLedgerCore.ps1` keeps in
`%TEMP%\csvm-mem` (docs/tooling.md, "The memory ledger"). `Refuses`, called once from
`Launcher._Ready` after the log opens (editor builds on Windows only), judges a non-interactive
launch: below the floor it logs the reason and the Launcher quits with `TripwireExitCode` (75);
started without `CSVM_MEM_RESERVATION` it holds a delete-on-close reservation file for the process
lifetime. `Kind`, `IsNonInteractive` and the floor mirror the script's rules.

## src/Tooling/ProbeRunner.cs
The `--dump-markers`/`--dump-weapons`/`--dump-flight`/`--dump-loadout`/`--dump-mips`/`--run-tests`/
`--effects-test`/`--damage-test`/`--destroy=` probe wrappers, constructed once in `Launcher._Ready`
after the base paths settle: the Launcher dispatches the early quits itself and hands the runner to
each session node. Each method reads a `SessionSpec` passed per call rather than storing one. It
also holds `TriggerDestroy` (`--destroy=`) and `ForceObjective` (`--debug-objective=`), the two
scripted world forces belonging to no session. `RunTestSuites` is the one call into `CSVM.Testing`
from outside it. Read `Probes.cs` for the work each wrapper calls into.

## src/Tooling/ShaderDiagnostics.cs
`--debug-shaders`: a census of the distinct shaders the running tree draws, by `SceneBuilder`
family or owning node type, at sim frame 240 and after every live switch; the wall time and
pipeline compilations of the twelve frames after a switch; and every frame over 33 ms with the
pipelines it compiled. The pipeline counts are published from the render thread, since reading
them on the main thread waits for the previous draw. Off unless the flag is given.

## src/Tooling/CaptureDirector.cs
The `--screenshot=`/`--shots=`/`--frames=`/`--poses=` capture state machine plus F11's pose print
and F12's ad-hoc save, built in `Launcher._Ready` and `Tick()`ed from its `_Process`, so `--menu
--screenshot` captures the launchscreen with no session alive. That capture reads synchronously,
since the process exits on its file; under `--xr-sim` it reads each eye's layer. `--poses=` stands
`GameSession.Freecam` at each pure `ParsePoses` row in turn, `--frames` apart. `SaveScreenshot`, the
F12 save, writes `PaneReadback`'s frame into `ShotDir()` (`ShotDirFor`: the repo's `Screenshots/`,
or one beside an export's executable). F11 reads each pane's camera through the pure
`PlacementLines`: a `--freecam` line, `--fov=` off the external base, each aircraft's `--fly` line.

## src/Tooling/ControlChannel.cs
`--control=<port>`: a loopback line protocol an agent drives a live run through, built in
`Launcher._Ready` and `Tick()`ed from its `_Process` after the capture. A worker thread owns the
socket and queues each line; the main thread runs one command per frame and answers it, so nothing
touches the tree off it. It holds the sim through `GameClock.ScriptHeld` from the first frame a
clock exists, skips or fast-forwards the session's cutscene, and parks a camera of its own as the
viewport's current one, drawing the layers of the camera it stood down. `scripts/Control.ps1` is the client and lists the verbs.

## src/Tooling/GltfExporter.cs
Exports any `Node3D` subtree to glTF: mesh, live material state, no animation and no emitters.
`Export(node, path)` works on a throwaway `Utils/SceneCopy`, frees hidden `Node3D`s (damage is baked by
`Visible`) and the point-sprite `"lights"`, and converts every shader skin to a `StandardMaterial3D` over
reversed winding (`docs/formats/gotchas.md`: unreversed, this data exports inside out). File nodes and
materials take their gamez and texture names past the writer's renaming, so a model pack matches back.
`allStates` (the `--node=` one-shot) keeps hidden gamez nodes, written hidden, and shows the subject, so a
destructible's states reach the file. `.glb` by default. `ExportSet` writes several subtrees under one root at world transforms; `Export*ToExports` names a timestamped `Exports/` GLB, the writer `--export-gltf=`, F10 and NodeLab's export actions share.
A plane's mounted `cockpit1` (`PlaneBuilder`'s direct child) never rides in its file; given `cockpitPath`, it is written there all states, root at identity, in interior units (`CockpitPathBeside`; F10 suffixes `_cockpit1`). An untextured `lighting: false` skin (`DrawsUnlit`) is written `KHR_materials_unlit`.

## src/Tooling/CampaignRawList.cs
The shared exact-index lookup over raw alternating reader lists. It mirrors `ZrdrDict`'s
last-duplicate and bare-key behavior while retaining selected value indexes for typed editors. It
also locates first-valid immediate finite scalars and vectors, and first immediate list values,
for readers that use raw walkers. `CampaignPlayerInit.cs`, `CampaignWeatherCloudBand.cs`,
`CampaignWeatherWind.cs` and `CampaignWeatherFog.cs` are its consumers.

## src/Tooling/CampaignMissionDocument.cs
One story mission's complete raw `ZrdrFile` set as an editable document. It deep-copies the source,
permits type-preserving string and float leaf edits, and exports every reader in source order to
the canonical external-mod ZIP. Export writes beside neither the retail source nor the checkout,
refuses a preferred unpacked sibling, reopens the temporary ZIP and compares names, trees, nulls
and float bits before replacing the destination. Read `CampaignMissionEditorPlugin.cs` next.

## src/Tooling/CampaignPlayerInit.cs
The typed view over `objectives.zrd`'s complete `PLAYER_INIT` record. It follows `ZrdrDict`'s
last-duplicate rule, retains each field's exact raw-list index, and writes through
`CampaignMissionDocument` only. Position and authored attitude remain floats, throttle is a
fraction, and speed is exposed in metres per second through `SpawnPoints.SpeedScale`. The pending
flag is read-only.

## src/Tooling/CampaignRosterStarts.cs
Exact-index typed views over the complete spawn prefix of every variable-width `aiv.zrd` roster
block. Position, yaw, team and mission-logic group write through `CampaignMissionDocument`;
enabled/template state, names, net ids and every trailing field remain raw. The human `player`
block is identified separately because campaign placement reads `PLAYER_INIT`. Read
`Mech3/AiSkills.cs` for the runtime interpretation.

## src/Tooling/CampaignWeatherColor.cs
The shared authored-color rule for typed weather editors. It identifies normalized versus 0–255
triples with the runtime's strict component-above-1 test and validates edits without silently
changing that encoding. `CampaignWeatherCloudBand.cs` and `CampaignWeatherFog.cs` use it.

## src/Tooling/CampaignWeatherCloudBand.cs
The exact-index typed view over `weather.zrd`'s `CLOUD_COVER` geometry and optional colors. It
follows the outer alternating dictionary's last-list selection, the first valid immediate
geometry scalars, and the first immediate top/bottom color lists, matching `Effects/Weather.cs`.
It validates the band, opaque core, and each existing color before writing. Missing colors,
duplicate and unknown fields, and every other weather block stay in the raw mission document.

## src/Tooling/CampaignWeatherWind.cs
The exact-index typed view over `weather.zrd`'s bare-scalar `WIND` block. It follows the outer
alternating dictionary's last-duplicate selection, then binds the first complete immediate value
for static velocity, random maximum speed, random acceleration and random turn rate, matching
`Effects/Weather.cs`. Writes preserve duplicate and unknown fields and every other weather block.

## src/Tooling/CampaignWeatherFog.cs
Dynamic exact-index views over `weather.zrd`'s runtime `ZONE<digit>` fog blocks, in file order and
without their `SW_*` twins. Each view edits fog color, distance range and altitude range while
retaining the source's normalized or 0–255 color encoding. Unknown and duplicate values remain in
the raw mission document. Read `Effects/Weather.cs` for the runtime interpretation.

## src/Tooling/CampaignMissionEditorPlugin.cs
The enabled Godot editor dock over `CampaignMissionDocument`: source and mod-folder pickers, the 24
campaign rows, one reader's raw tree, editable scalar cells, and typed player-start, roster-start
and weather cloud-band/wind/fog tabs. It opens folders and disc images through `GameFileSource`, so
the editor and a flight decode the same bytes. Structure, nulls, other typed panels and world
preview remain outside this dock.
Format and workflow:
[../formats/missions/campaign-authoring.md](../formats/missions/campaign-authoring.md).

## src/Tooling/SyntheticData.cs
`--synthetic-data`'s tree: an `extracted/` written into `.scratch/synthetic-data/<pid>/`, which
`Launcher._Ready` then reads as the data root. Engine-free, so `CSVM.Tests/SyntheticDataTests.cs`
builds the same tree. Every other synthetic model is built in memory (`SyntheticGameData.cs`), so
the one record family left is the Original shell's, `UI/Menu/Original/SyntheticShell.cs`'s
`TreeFamilies`, the list `Build` is handed. Its records are `CSVM.Tests/fixtures/` files read from
the checkout, so an export has none and refuses the switch. The stamp carries `schema` and a
`synthetic` field, which `Marks` reads for the log and `test-report.json`'s `syntheticData`.
Read `SyntheticGameData.cs` for the models, `Extraction/PngWriter.cs` and `WavWriter.cs` for the encoders.

## src/Tooling/SyntheticTextures.cs
The synthetic run's C1 texture archive, built in memory as a `TextureSet` that
`SyntheticGameData`'s chapter loader hands C1 (every other chapter gets none): one opaque checker
record per `Entries` row at that row's size, so a texture is added by adding a row. Every name is
`probe_*` except `smoke101`..`103`, the exhaust trail's pool, which `ExhaustSmoke` names in code.
The tree writes no texture file.

## src/Tooling/SyntheticPlane.cs
The synthetic tree's stand-in aircraft, every record invented: `probe_plane`, the default, and nine under
shipped airframe names the suites fly (`player_pfighter`, the lobby door's starter, the custom-plane
pair and six more), each carrying what the code keys on (`is_autogyro`, a turret mount). `Gamez`
builds their archive in memory from `SyntheticPlaneRecords.cs`, one outward-wound box per entry,
for `SyntheticGameData`'s `Planes`. Their `vehicle`, `engines` and `player` readers, the maneuver library,
the weapons, the `ai` turret table and `shakes` are `SyntheticZrdr.cs`'s; the names are in `SyntheticMessages.cs`. `Launcher`
sets the fits as `StockLoadouts.Supplement` and the probe as `AircraftSpec.DefaultPlane` under the switch.
Shapes: [gamez](../formats/gamez.md), [markers](../formats/markers.md), [vehicle](../formats/vehicle.md), [weapons](../formats/weapons.md), [turrets](../formats/turrets.md).

## src/Tooling/SyntheticPlaneRecords.cs
The stand-in aircraft archive as code: `Nodes`, every node in flat order (children by flat index,
rotations zero, no flags), and `Boxes`, one box per mesh index with its material. Each airframe has
`geometry` → `healthy` → one LOD, the `markers` rig (eight firepoints in mirror pairs, eight pylons
odd to port, `target`, `cockpit_camera`, two exhausts), `dontmove` props, `destroyed` pieces, `pdpN`
panels and a `cockpit1` interior; the autogyro adds a `rotor1` blade, the kestrel and the fbrand a
turret rig. Shapes: [gamez](../formats/gamez.md), [markers](../formats/markers.md).

## src/Tooling/SyntheticGameData.cs
The game data (`Spec/GameData.cs`) `BasePaths.Resolve` hands a `--synthetic-data` run: every model
built in memory from records written in code, with no game-file source, so nothing in the run can
reach an install. A format switched to `GameData` adds its builder here and drops its tree family
and fixture. Engine-free, so the units build the same models. Read `SyntheticMessages.cs` and
`SyntheticZrdr.cs`.

## src/Tooling/SyntheticMessages.cs
The synthetic run's message table: the `MSG_*` keys the stand-in records name and the ones the HUD,
the match lines and the dock prompt read directly, every value invented, built through
`Messages.Of`.

## src/Tooling/SyntheticImages.cs
The synthetic tree's JPEG and TGA writers, for menu art a layout or a script names by those
extensions, since a loader picks its decoder by the name: a baseline greyscale JPEG whose 8x8
blocks are flat, so each is one DC term, and an uncompressed top-down 24-bit TGA. Both draw a
checker shaded from the name. PNGs stay with `Extraction/PngWriter.cs`.

## src/Tooling/SyntheticSounds.cs
The synthetic run's sounds. The definitions are `SyntheticZrdr.cs`'s `sounds` reader, its `SETS`
and `SOUND_GROUPS`. `Zbd()` builds the WAVs in memory for
`SyntheticGameData`'s `Sounds`: one generated mono MS ADPCM WAV at 22050 Hz per `Wavs` row (a
length and a tone, or seeded noise), packed into the `ZbdArchive` container and opened with
`SoundZbd.Read`, the install's reader. `SyntheticSoundsTests` fails when the rows and the `SETS` WAV
names differ, so a sound is added by a definition and a row together. Every definition is `snd_probe_*` except the music cues `MusicPlayer` looks up, the propeller start the spawn suite reads, and the voice sets, named `snd_id<N>_*` as `CombatVoice` builds them for the ids `PilotVoices` seats.
The `voice` reader is the accent table dealing those ids. Shapes:
[../formats/sounds.md](../formats/sounds.md), [../formats/combat-voice.md](../formats/combat-voice.md).

## src/Tooling/SyntheticMission.cs
The synthetic run's invented mission addresses, `C1/PROBE1` (the weather, sun and net-table
suites' mission) and `C1/M09` (the campaign's one story position), whose readers are
`SyntheticZrdr.cs`'s.

## src/Tooling/SyntheticZrdr.cs
The synthetic run's reader scopes, built in code for `SyntheticGameData`: `Root()` holds the
stand-in aircraft, armament, effect, sound, voice, campaign and briefing records; `Chapter("C1")`
is an existing empty scope, the speed cue's; `Mission` gives `C1/PROBE1` its `weather` (two zones
with different sun bearings under a cloud band) and `net` (one 16-entry block), `C1/M09` its
`objectives`, and the `IA1` of C1B, C3, C4 and C5 the `ia` record, C1 having none since a suite
reads `C1/IA1` as an install's spawn lists. Every other scope is `ZrdrSet.None`, so a suite gated on
a shipped mission skips. What each record exercises: `CSVM.Tests/fixtures/README.md`. Shapes are in
[../formats/](../formats/README.md).

## src/Tooling/SyntheticEffects.cs
The synthetic run's effect models. `Gamez` builds the template gamez in memory, one node per
template root and child with a box per meshed node. `Anims` builds the compiled archive in memory (label `probe_effects`,
`AnimArchive.FromDecoded`, a fresh one per call): 25 OnCall definitions as the property trees `AnimDefinition.Parse` reads, no SI
scripts. They cover the HE burst, a gun hit, the seeker's flare, the sonic rings, the panel tears' flakes, the water crash's
`wait_for_completion` call, a two-sequence building death, a call in a first-person `If`/`Else`, the propeller and autogyro spins
and the torpedo's folded `reset_state`. The reader destructibles, `flame_ball` and `pufftrails` are `SyntheticZrdr.cs`'s.
No session loader reads any of it; `Testing/EffectStageSuiteHelper.cs` does, under the switch. Names the engine or a
suite looks up are kept over invented content.

## src/Tooling/WavWriter.cs
Encodes mono 16-bit samples as a RIFF/WAVE file, plain PCM or MS ADPCM (the seven standard
coefficient pairs, 256-byte blocks, a `fact` chunk with the true length), the layout
`Mech3/WavFile.cs` decodes. Each ADPCM block is encoded under every coefficient pair and the closest
kept. Engine-free, so `CSVM.Tests/SyntheticSoundsTests.cs` round-trips it through the reader.

## src/Tooling/DumpGameFiles.cs
`--dump`: `strings.dll` and every `ZbdManifest` archive (one chapter's with `--chapter=`) through
the readers, each where `extracted/` kept it: `messages.json`, `interp.json`, `zrdr/<key>.json` (the
root list as `Zrdr` reads it), `<C>/gamez/{nodes,meshes,materials,textures}.json`, `cam_anim/`
and `mis_anim/` as `definitions.json` plus `scripts.json` in pool order, a texture archive as
`<key>.png` plus `manifest.json`, a sound archive as `<key>` WAVs. JSON is the models' own field
names; a Godot vector, colour or quaternion is an array, a `Transform3D` twelve floats (basis
columns, then origin), NaN the string `"NaN"`. ⚠ The engine never reads a dump; nothing falls back onto one.
