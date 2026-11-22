# Spec

The `CSVM.Spec` family (`src/Spec/`, the launch args as one value) and the enhanced graphics mode, a rendering divergence that spans every namespace.

One `## src/...` entry per module, body at most 8 lines, 12 for the highest-traffic modules.

Traps do not live here; the rule is in `docs/architecture.md`.

## Rendering: the enhanced graphics mode (a documented divergence)

Enhanced graphics mode is an opt-in divergence: a deliberate, recorded departure from the original,
never presented as the original's own behaviour. It is gated by the saved `graphicsMode` option both
Options screens write, under it the `graphics.mode` config key (`original`/`enhanced`, default
`original`, `src/Utils/GraphicsMode.cs`), and over both an explicit `--graphics=` flag
([../cli.md](../cli.md)) that survives `--det`, so a golden or a deterministic capture can ask for
the enhanced path on purpose while every ordinary `--det` run, including the full golden sweep,
stays on `original`.

Original mode's rendering does not move under this mode: enhanced mode replaces the fullbright
world with real Godot lighting. The world shades under decoded, pre-negated vertex normals as a
matte material (`SceneBuilder.cs`'s lit-world arm); a `DirectionalLight3D` and the Environment's
ambient are driven from the mission's authored `SUNLIGHT_DIFFUSE`/`SUNLIGHT_AMBIENT` values and
colours instead of the launcher's hardcoded numbers (`WeatherRig.cs`); the sun casts PSSM shadow
maps, with each day zone's authored fog pushed out 2x (a night zone keeps its own) and the
shadow's max distance following that pushed far so shadows never end in clear air; the clutter's
far fade takes the same 2x in every zone, night zones included, and
the View Distance option (`Utils/ViewDistance.cs`) pushes that fade alone further, up to no fade,
leaving the fog where it is; `LIGHT_STATE` point lights are mirrored onto real
`OmniLight3D` nodes that light the world and the aircraft, not only the per-vertex point term's data texture
(`WorldLights.cs`); the light-source class of glow-arm sprites (flares, beacons, signal lamps)
scales its colour above 1.0 to feed an Environment glow pass, and an AgX tonemap rolls the
resulting HDR scene off instead of clipping it; SSAO adds contact shading in ambient light, and
SSR reflects the shoreline off water surfaces the engine already classifies as `"water"`
(`Launch/EnhancedLook.cs`); the sky those water surfaces reflect where SSR finds nothing is
the flown zone's own `FOG_COLOR`, painted flat over Godot's procedural placeholder as a `Sky`
resource (`EnhancedLook.ApplyEnvironment`, `WeatherRig.WriteSkyColor`). The cockpit interior pass
and every splitscreen pane pick up the same settings and the same per-zone updates, since both
duplicate or share the session's own sun and Environment (`CockpitOverlay.cs`, `SplitScreen.cs`).
The spyglass disc is the one view lit without the sun's shadow: it draws a shadowless copy of the
sun in its place, so it renders no shadow pass of its own (`Flight/Camera/SpyglassSun.cs`).

One drawing runs in **original mode alone**, the only difference in that direction: the aircraft's
projected ground shadow (`Flight/Airframe/GroundShadowPass.cs`, decoded in `../org/shadows.md`). It is the
original's own substitute for shadow mapping, so under enhanced mode, where the sun casts real
shadow maps, the pass is not built at all and the aircraft's own shadow is the mapped one.

The energy mapping from authored SUNLIGHT units to Godot light energies, the 2x fog-range push and
the shadow distance following it, the View Distance reaches, the night key read off `FOG_COLOR` luminance with its 0.25
separator and its 0.6 / 0.15 energy cap, and how far SSR smears on wave-less water planes are TUNE:
judged at the controls against captures, not derived from a decoded rule. The night key in
particular is a proxy the original never uses, which lights from SUNLIGHT and darkens from
FOG_COLOR independently.

Both Options screens expose the mode as a two-way row saved into the menu plan's options store
([../menu-presentations.md](../menu-presentations.md)); every reader in this codebase consults the
resolved `GraphicsMode.Enhanced` boolean only, so neither the store nor the screens reach any of
them. An Apply switches the running world, over a paused flight as well, and the Toggle Graphics
Mode flight action (`G` by default) flips it and saves it the same way; `--debug-graphics-switch=`
is the scripted twin. The sequence is `EnhancedLook.Switch`, and a world switched away and back reads
as a fresh session in that mode (the `graphics-live-switch` suite). The world is not rebuilt: each
cached shader keeps a compiled twin per mode, and `SceneBuilder.RegenerateShaders` moves every
material onto the standing mode's twin, so no text changes and Godot compiles nothing again. A twin
not yet made costs its compile on the switch that first needs it; a load after the process has
switched once compiles them ahead (`--shader-warmup=`, the `graphics-shader-twins` suite).

What follows the switch, and how:

- Moved onto the other mode's compiled twin: every `SceneBuilder`, `Clutter` and puffer shader,
  their fade twins, the cloud field's card shaders (`FogVolumeClutter.FollowGraphicsMode`) and the
  sky sprites' keyed copies. The puffer fire gain and smoke grade are read per particle.
- Swapped onto the rendered cloud puffs and back: the deck cards' pool, tint, rim depth and cull
  margin, and the placed clouds' billboards (`SceneBuilder`'s pooled swap). The first switch to
  Enhanced reads each mask's tint and loads the pools, which a faithful session never touches.
- Re-dressed: the sun (shadows at the `ShadowQualitySetting` level, the atlas and filter, its
  specular and colour), the Environment's SSAO, SSR, glow, tonemap and sky, each cockpit
  pass's copy of both, and the weather zone, written again last (fog push, energies, shadow distance).
- Re-resolved: the clutter fade scale, the anti-aliasing method whose default follows the mode, and
  the render scale, on every live 3D viewport (`ViewportQuality.ReapplyAll`).
- Built or freed: the ground shadow, the scorch field, the heat shimmer pool,
  the world lights' omni pool and burst lights, and the clutter's cells (`ClutterInstances.Recut`).
  A flat session's sun flare swaps rigs (`SkyStage.FollowGraphicsMode`): the screen rig in
  Original, the world rig in Enhanced unless `--screen-flare`. A seat's wind streak field leaves the tree and comes back, still stepped, so its drift carries over.
- Hidden or shown: the original's painted shadow decals (`SceneBuilder.ShadowDecalTextures`), hidden
  while the mode is Enhanced and Shadow Quality casts, a Shadow Quality apply included. A standing
  wave ocean is rebuilt over them, its shore mask baked once per decal state (`GameSession.FollowShadowDecals`).
- Uploaded again, first of all: a texture's alpha depth. The faithful path uploads an alpha-plane
  texture at the original's 16 alpha levels and Enhanced keeps 256. `EnhancedLook.FollowAlphaDepth`
  decodes each one the archive handed out again from the archive and updates it in place, then
  bakes the puffer atlases and paints the plane skins and decals made from them again. Decoding
  again costs 60 to 110 ms a switch; keeping the 8-bit chains instead would hold 7 to 8 MB for the
  whole session. ⚠ Never cut the depth in a shader: cutting after filtering changes the pixels.
- Read per use already: the chase camera's speed widening, the rocket ring's orientation,
  the muzzle flash's point term and the spyglass picture's minimum size.

Nothing waits for the next mission load.

## src/Spec/SessionSpec.cs
Everything the command line settles about a session as one immutable, engine-free record:
`Parse(args)` parses **and** resolves, so a consumer reads an answer instead of re-deriving one, and
the pure arg parsers (`ParseVec3`, `ParseView`, `ParseLook`, …) are public so they are testable.
`SessionMode` is closed (Menu/Fly/Viewer/Freecam/AnimLab), with the `Kind.Stunt`, `Kind.Versus` and `Match.Coop` modifiers, the one lobby type `Match.MissionType` (`DogfightMissionType`, the Type box's four), and `SessionProbe` beside it. `FromMenu` and `FromCampaign` are the launchscreen's and the
campaign cabin's counterparts to a command line, each carrying its own no-re-resolve rule on itself. `FromCareerGuest` is a co-op guest's career launch in the seat whose `CareerSeatSpec.Guest` names it, keeping its host's `--career-seed=`. `FromMenu` flies every Dogfight on its type's multiplayer map (`DeathmatchMission`, `CtfMission`, `ZvzMission`) and a lobby Stunt Race on the chapter's `StuntRaceMission` whatever `--mission` says, so every machine in one match builds the same mission, and takes `Match.StuntRaceMinutes`, the race window, off the Instant Action def or a Stunt Race's Time box, every other launch keeping 5;
a menu value that a spelled-out flag beats says so in an `*Explicit` field (`World.ScenarioExplicit`, `Placement.ViewModeExplicit` over the opening view, which keeps a `--view=` above the saved Default View even where both name chase, and `Match.VsKillsExplicit`/`Match.VsTimeExplicit` over Dogfight's kill target and time limit). The `WithSaved*` folds are how a saved option reaches a spec, each dropped under `--det`.
`Kind.Course` is `--course=`'s chapter and name, which implies `Kind.Stunt` and settles the chapter and mission IA1. `Kind.CourseRefusal` is why the launch may not fly it (a malformed value, `--vs`, `--net-host`/`--net-join`, which have no lobby to carry the course, or `--stage=empty`; local pilots, race bots and a lobby's Stunt Race each fly a run of it); the spec only records it, and `Launch/GameSession.cs` refuses the launch. `FromMenu`'s `course` settles a menu pick by the same `ResolveCourse`; `fromLobby` (the lobby's exit alone) lifts the network refusal, and a command line's own `--course=` never rides a menu launch. A course more than one pilot races is a Stunt Race (`Match.MissionType`), its match clock the race window, as Instant Action's exit names it.
`Resolve` carries its step order and the type's purity contract (DET-9). Per-rule coverage lives in `CSVM.Tests/SessionSpec*Tests`. The flags of one concern live in a sub-record the spec composes as a property (`Aircraft`, `AircraftSpec.cs`; `Host`, `HostSpec.cs`; `Kind`, `ModeSpec.cs`; `Labs`, `LabSpec.cs`; `Look`, `LookSpec.cs`; `Match`, `MatchSpec.cs`; `Placement`, `PlacementSpec.cs`; `Probes`, `ProbeSpec.cs`; `World`, `WorldSpec.cs`). `Parse` offers each arg to the sub-records first, and its own chain holds the rest; the rules that cross concerns stay in `Resolve`.

## src/Spec/HostSpec.cs
The part of a `SessionSpec` about the process rather than the session, read as `spec.Host`: the data root and `--synthetic-data`, `--copy-game-files=`, the HD texture, model and sound packs, `--mods=` and `--mod-folder=`, audio (`--mute`, `--volume=`, `--sound-range-scale=`), vsync and focus, the `--control=` port, the `--log=` specs, the perf and memory probes and `--hitch-inject=` (`ParseHitchInject`).
`Take(arg, notes)` claims this record's flags inside `SessionSpec.Parse`, last flag wins, and `Resolve(notes)` runs its one rule (`--mute` beside `--volume=`) at the point `SessionSpec.Resolve` reaches it, so the warnings keep their order.
Every setter is private: a spec derived with `with` shares this record by reference, so a change goes through a `With...` method that returns a copy. Engine-free. Coverage lives in `CSVM.Tests/SessionSpec*Tests`.

## src/Spec/LookSpec.cs
The part of a `SessionSpec` about how the world is rendered, not which world, read as `spec.Look`: `--sky-zone=`, `--no-fog`, `--no-cockpit-pass`, the clutter switches (`--no-clutter`, `--clutter-templates=`, `--debug-clutterflag`, `--hide-alpha=`), `--canopy-clumps=`, the enhanced passes left out (`--no-ssao` and its siblings, `SkippedPasses`), the ocean and terrain shadow flags, `--no-zone-cull`, `--no-flare`/`--screen-flare`, `--mips=`, `--anim-lod=`, the map-edge fold (`--map-edge-block=`, `--map-edge-mode=`), `--graphics=`, `--msaa=`, `--tex-override=`, `--cloud-jitter=` and `--city-ground=`.
`Take(arg, notes)` claims this record's flags inside `SessionSpec.Parse`, last flag wins. It has no rule of its own; `LensFlareRig` and `WorldFlareRig` take it in place of the whole spec.
Every setter is private, for the same sharing reason as `HostSpec`. Engine-free. Coverage lives in `CSVM.Tests/SessionSpec*Tests`.

## src/Spec/ProbeSpec.cs
The part of a `SessionSpec` that captures a session or drives and ends it by itself, read as `spec.Probes`: `--screenshot=` with `--frames=`/`--shots=`, `--export-gltf=`, the `--dump*` reports, `--damage-test[=]` with `--damage-hd=`, `--effects-test`, `--weapon-test`, `--run-tests[=]`, `--hud-font-test[=]` and `--tex-census[=]`.
`Take(arg, notes)` claims this record's flags inside `SessionSpec.Parse`, last flag wins; the flags that ask for content also set `SessionSpec.HasContentArg`. It has no rule of its own: what these flags mean beside other groups' (the mode votes, `Probe`, `ScriptedBy`, `IsScripted`, `ModeName`, `BuildsCollision`) stays on `SessionSpec`.
Every setter is private, for the same sharing reason as `HostSpec`. Engine-free. Coverage lives in `CSVM.Tests/SessionSpec*Tests`.

## src/Spec/LabSpec.cs
The part of a `SessionSpec` that opens an inspection overlay or a lab, read as `spec.Labs`: the `--debug-*` readouts and scripted key twins, the anim lab's `--play-anim=` and `--debug-anim-ui`, the marker overlay, the weapon lab's `--weapon-*` flags, `--sound-lab`, `--shader-warmup=`, `--debug-crops=` (a generated biome's crop look, `Launch/VegetationStage.cs`), and the collision views (`--collision`, `--debug-colliders`, `--debug-classoverlay`, `--debug-tilegrid`, `--debug-collision`). The lab grammars `ParseNodeLabSpec`, `ParseDamageScript` and `FilterBiomeScript` (the biome lab's `--debug-biome` tokens over `BiomeProfile.Numbers`) and the readers `ParseDebugPointer` and `ParseDebugWake` live here.
`Take(arg, notes)` claims this record's flags inside `SessionSpec.Parse`, and `IsContentArg` says which of them bypass the launchscreen. Three resolve steps run where `SessionSpec.Resolve` reaches them, so the warnings keep their order: `ResolveWeaponLab(notes, fly)` (an unknown `--weapon-surface=`, the lab outside flight), `ResolveObservers(notes, mode)` (the freecam and anim-lab tools dropped in other modes) and `Resolve(notes)` (each lab value filtered to its grammar).
The mode votes (`--markers`, `--play-anim=`) and `BuildsCollision` read this record from `SessionSpec`. Every setter is private, for `HostSpec`'s reason. Engine-free except `ParseDebugWake`, which logs its own refusal. Coverage lives in `CSVM.Tests/SessionSpec*Tests`.

## src/Spec/PlacementSpec.cs
The part of a `SessionSpec` that says where the subject and camera start and how they are seated, as written on the command line, read as `spec.Placement`: `--seed=`, `--spawn=`, `--no-pads`, `--no-det`, `--jitter=`, the placement pair `--pos=`/`--direction=` with `--lookat=` and the deprecated `--spawn-at=`/`--spawn-dir=`/`--campos=` (`Deprecation`), `--yaw=`/`--pitch=`/`--fov=`, `--view=`, `--look=`, and the headset's `--xr-*` flags.
`Take(arg, notes)` claims this record's flags inside `SessionSpec.Parse`. Three resolve steps run where `SessionSpec.Resolve` reaches them, so the warnings keep their order: `ResolveViews(notes, mode)` (the flight views and the free-camera angle dropped in other modes), `ResolveDet(det, burst)` (the spawn and jitter the `--det` bundle pins) and `ResolveRouting(notes, fly, versus, emptyStage)` (the pair routed to the spawn in flight and to the camera elsewhere, and the empty stage's default).
`Det`, `SeedPinned`, `PinnedSeed` and `PadsDisabled` read this record from `SessionSpec`. Every setter is private, for `HostSpec`'s reason; `WithViewMode` and `WithAutoHeadTurn` return the copies `SessionSpec`'s `WithSavedDefaultView`, `WithHeadsetView` and `WithSavedAutoHeadTurn` fold in. Engine-free. Coverage lives in `CSVM.Tests/SessionSpec*Tests`.

## src/Spec/MatchSpec.cs
The part of a `SessionSpec` that holds the rules of a multiplayer or versus match and where its network endpoints are, read as `spec.Match`: `--coop`, `--vs-kills=`, `--vs-time=`, `--vs-lives=`, `--vs-no-respawn`, `--vs-bots=`/`--vs-bot=` (`VsBots`), the lobby type `MissionType` with `FlagHomeToCapture`, the race window `StuntRaceMinutes`, the co-op guests an authored mission's enemy aircraft are scaled for (`CoopGuests`, set by `SessionSpec.WithCoopGuests` off the session's roster), `--net-host[=]`, `--net-join=`, `--net-shape=`, `--net-port-base=` and `--master-server=`. `ParseHost`, `ParseJoin` and `BotCallsign` live here.
`Take(arg, notes)` claims this record's flags inside `SessionSpec.Parse`; `--ctf`, `--ctf=home` and `--zvz` are `ModeSpec`'s votes, and `Parse` writes `--ctf=home`'s half here through `TakeFlagHome`. `ResolveJoins(notes)` runs after the loop (the host value split against `--net-port-base`, the shaping note, the bot field). Two resolve steps run where `SessionSpec.Resolve` reaches them, so the warnings keep their order: `ResolveRules(notes, versus, ctf, zvz, campaign)` (`--coop` beside `--vs`, the lobby type, a campaign's co-op) and `ResolveBots(notes, versus, stunt, players)`.
`VsBots` is kept only for a Dogfight or stunt race and cut to the seats left; a null plane is Random and an empty callsign a draw, both the host's at launch (`Session/Roster/BotSeats.cs`). A named plane is kept as written, since plane mods register after the parse, and checked when the field is seated.
Every setter is private, for `HostSpec`'s reason; `WithMenu`, `WithCoop` and `WithStuntRace` return the copies `FromMenu`, `FromCampaign` and `ResolveCourse` fold in, and `WithCoopGuests` the one `GameSession` builds its roster from. Engine-free. Coverage lives in `CSVM.Tests/SessionSpec*Tests` and `VsBotFlagTests`.

## src/Spec/AircraftSpec.cs
The part of a `SessionSpec` about the aircraft flown and fought, read as `spec.Aircraft`: `--plane=` (`ParsePlanes`) and `--players=`, the menu's fits and custom planes, `--loadout=`/`--rocket=`, the ammo and fire flags, `--gun-select=`, `--target=`, `--headlight`, `--incoming[=]`, the AI opposition (`--ai=`, `--ai-damage=`, `--ai-attack[=]`, `--ai-targeting=`, `--no-assist`), `--canopy-holes[=]`, `--difficulty=`, the aim and HUD assists, `--hold=` (`ParseHold`), `--lever=` (`ParseLever`), the `--damage=` preset (`ParseDamagePreset`) and the `--paint*` liveries (`ParsePaintColors`, `ParsePaintDecals`). The static `DefaultPlane` is the plane a spec flies when none is named.
`Take(arg, notes)` claims this record's flags inside `SessionSpec.Parse`, and `IsContentArg` says `--plane=` bypasses the launchscreen. `--damage=` is `ModeSpec`'s, since it also votes for the damage lab, and `Parse` hands its value to `TakeDamagePreset`. Three resolve steps run where `SessionSpec` reaches them, so the warnings keep their order: `ResolveSyntheticPlane(syntheticData)`, `ResolveStaging(notes, flown)` (`--ai-damage=` without `--ai=`, `--canopy-holes` outside flight) and `ResolvePlayers(notes, fly)` (the pane count from the plane list, clamped, and 1 outside flight).
Every setter is private, for `HostSpec`'s reason; `WithPlanes`, `WithOneSeat` and the `With<Option>` copies return what `SessionSpec`'s `FromMenu`, `FromCampaign`, `WithSeatedAircraft`, `WithOneSeat` and `WithSaved*` folds build. `LiveryResolver` and `HumanFieldPlanes.PlaneFor` take it in place of the whole spec. Engine-free. Coverage lives in `CSVM.Tests/SessionSpec*Tests`.

## src/Spec/WorldSpec.cs
The part of a `SessionSpec` that says which world and mission a session loads and what populates it, read as `spec.World`: `--chapter[=]`, `--mission=`, `--scenario=`, `--ia=`, `--campaign=` with the cabin's wingman, the menu's Instant Action def and wingmen's fit, `--profiles=`, `--scores=`, `--no-crash-loss`, `--stage=` (`EmptyStage`), `--sky=` (`SkyAsked`), `--node=`, `--destroy=`, `--crash[=]`, `--zep=`, `--craters`, `--generators[=]`, `--zeppelins`, `--wake-turrets` and `--wake-generators`.
`Take(arg, notes)` claims this record's flags inside `SessionSpec.Parse`; the flags that ask for content also set `SessionSpec.HasContentArg`. Two resolve steps run where `SessionSpec.Resolve` reaches them, so the warnings keep their order: `ResolveScenario(stunt, vs)` (the scenario a mode vote asks for) and `ResolveStage(notes, mode)` (`--stage=empty` outside the viewer and anim lab, and `--zep=` taking its chapter and mission). The arbitration that forces the viewer for `--node=` marks the chapter given through `TakeNodeChapter`.
`Sky` is the generated biome's own weather state the launch flies: the one `--sky=` names, else a career sortie's roll on its contract seed (`Mech3.BiomeProfile.SkyTune.Roll`, every state as likely), else the profile's first. It is null over a chapter and over a biome naming no state. Because the roll is a function of the sortie's seed, a co-op guest and every reader of the spec (the sky step, the lighting tune's `SkyMission`) see the same state with nothing saved.
`ScoresThrowaway` reads this record from `SessionSpec`, and `ModeSpec`'s arbitration and world build take what they need of it. Every setter is private, for `HostSpec`'s reason; `WithMenu`, `WithCampaign`, `WithMission` and `WithCampaignZeppelins` return the copies `FromMenu`, `FromCampaign`, `WithCampaignMission`, `WithCampaignZeppelins` and the two course steps fold in. `CampaignDirector.TryCreate`, `HumanFieldPlanes.InstantActionOverride` and `GltfExporter.Tick` take it in place of the whole spec. Engine-free. Coverage lives in `CSVM.Tests/SessionSpec*Tests`.

## src/Spec/ModeSpec.cs
The part of a `SessionSpec` that says what kind of session this is and how it starts, read as `spec.Kind` (`spec.Mode` would read as the `SessionMode` value it holds): the arbitrated `Mode` with its `Fly`/`Viewer`/`Freecam`/`AnimLab` shorthands, the `Stunt`, `Versus` and `DamageLab` modifiers, `Course`/`CourseRefusal` and `CourseEdit`, `WorldMode`, and the start flags `--menu[=]`, `--movie=`, `--presentation=`, `--skip-intro` and `--intro`. The mode votes (`--fly`, `--viewer`, `--freecam`, `--anim-lab`, `--stunt`, `--vs`, `--damage[=]`, `--course=`, `--course-edit=`, `--ctf[=home]`, `--zvz`) are private fields.
`Take(arg, notes)` claims this record's flags inside `SessionSpec.Parse`; the flags that ask for content also set `SessionSpec.HasContentArg`, and `Parse` hands `--damage=`'s preset to `AircraftSpec` and `--ctf=home`'s half to `MatchSpec`. `Arbitrate(notes, hasContentArg, viewerVote, freecamVote, animLabVote, world)` turns the votes into the mode, given the other records' votes (the probes, the marker overlay, the anim lab's flags); it settles the world's scenario and `--node=`'s chapter through `WorldSpec`'s own steps. The other steps run where `SessionSpec.Resolve` reaches them, so the warnings keep their order: `ResolveMatchRules` (the `--ctf`/`--zvz` votes into `MatchSpec.ResolveRules`), `ResolveWorldMode(emptyStage, chapterGiven)`, `ResolveCourse(notes, netCommandLine, emptyStage, fromLobby)`, `ResolveCourseEdit(notes)` and `Resolve(notes)` (the damage lab dropped from a world build). A course or course lab that is settled points `spec.World` at its chapter's IA1 from `SessionSpec`, which also makes a raced course a Stunt Race.
Every setter is private, for `HostSpec`'s reason; `WithFlight` and `WithMenu` return the copies `FromCampaign` and `FromMenu` fold in. `SeatFields.CourseRules` and `VersusDirector.SeatTeams` take it in place of the whole spec. Engine-free. Coverage lives in `CSVM.Tests/SessionSpec*Tests`.

## src/Spec/XrSimSpec.cs
The stand-in headset a `--xr-sim[=spec]` launch asks for, as one engine-free value parsed from the
flag's tokens ([../cli.md](../cli.md)): the pinned head's yaw, pitch, roll and offset, the IPD, each
eye's pixel size and field of view, and whether a screenshot saves both eyes side by side or one.
A token that does not parse keeps its default and becomes a spec warning. `PlacementSpec.XrSim`
carries it; `Launch/XrSimInterface.cs` draws through it and `Tooling/CaptureDirector.cs` reads its
shot choice. Read `Flight/Camera/XrSimEyes.cs` for the pose law.

## src/Spec/BasePaths.cs
The chapter-independent places a launch reads, as one value: the repo root, the data root, `Game`, the session's game-file source (`Extraction/GameFileSource.cs`, null without an install), and `Data`, the models read through it (`GameData.cs`). `Resolve` is the one place they are derived; a `--det` run leaves the remembered install out of the source's lookup, and a `--synthetic-data` run has no source at all. The launcher resolves them once `_Ready` has settled both roots, and the source screen's hand-back rebinds `Game` and `Data` after a pick or a copy. Every session takes them through `Launch/LauncherContext`'s `Paths`, and `Tooling/ProbeRunner.cs` and `Launch/LaunchBoards.cs` hold the same value. Engine-free. Read `Launch/GameSession.cs` next.

## src/Spec/GameData.cs
The models a launch reads from the original's files, one value handed down in place of extracted
paths. The chapter-independent part (`Interp`, `Messages`, the `Rimage` HUD and menu art, the `Planes` aircraft, the `Sounds` of `soundsh.zbd`, the root reader scope `Zrdr` of `zrdr.zbd`) loads once in `BasePaths.Resolve`:
`GameData.Load(game)` from the install, or `Tooling/SyntheticGameData.cs` in memory under `--synthetic-data`, whose run has no source. `LoadChapter` builds the per-chapter part,
`ChapterData`, once per session into `Launch/BuildState.cs`: the chapter's `Textures` (its top `rtextureN` tier), `Gamez` world and `ChapterZrdr` reader scope, each decoded on first read, the mission's `MissionZrdr` scope, and the compiled anims, the chapter's `ChapterAnim` (`cam_anim.zbd`) and the mission's `MissionAnim` (`mis_anim.zbd`, null for a mission without one), each decoded on first read under the label `AnimProgram` knows it by. The install's loader holds the last chapter's textures, world and reader scope, so a rebuilt session or a
suite decodes a chapter once, and the last mission's two anim archives and reader scope only. A reader scope (`Mech3/ZrdrSet.cs`) hands out a fresh copy on every read, so sharing one is safe. The anim archives are held per mission because `AnimProgram.Load` writes onto the compiled defs it is handed (`Mech3/DecodeCache.cs`), so one archive object must not serve two missions. `ReadChapterGamez` and `ReadChapterTextures` read another chapter's world or texture archive afresh without moving the held chapter, for a generated world borrowing its nodes and textures. `LoadMissionZrdr` and `LoadMissionAnim` read another mission's readers or compiled anims afresh on each call without moving the held mission (a career sortie's site harvest, and its hookup at the gang's zeppelin). Suites reach them through `TestContext.ChapterTextures`, `ChapterGamez`, `Planes`, `Zrdr`, `ChapterZrdr`, `MissionZrdr` and `Data.LoadChapter`. Sessions read it through `LauncherContext.Paths.Data` and `BuildState.Data`, the
probes and `TestContext.Data` through the same `BasePaths`, and the Original menu through `OriginalPresentation` to `IOriginalScreenHost.Data` and `CampaignFeature.Data`.
`Sounds` stays open for the launch and nothing disposes it: each session, the score (`Launch/LaunchAudio.cs`) and each suite wrap it in their own
`Mech3/SoundArchive.cs`, whose dispose leaves it open, and the briefing reads its narration's cue points from it. `Rof` is the UI half (`Extraction/RofFiles.cs`), opened in `Load` and read on first lookup; the launcher binds it to the data root for the consumers that hold only a root (`RofFiles.For`), and the synthetic data takes the Original shell's view. `Load(game, modFolder)` reads each archive a modding folder holds through the modding path's readers instead, falling back to the game file when that output does not read (`ModdingFolder.cs`); `ModFolder` keeps the folder for the source screen's re-load. `LoadCampaignEditor(game)` keeps only the campaign editor's authoring subset and the lazy chapter models.

## src/Spec/ModdingFolder.cs
A folder of unzbd output a modder names, read archive by archive in place of the game files: `Find(installPath)` maps `ZBD/C1/gamez.zbd` to `C1/gamez/` or `C1/gamez.zip` (folders upper case, file names lower case, through `Extraction/ZbdTree.cs` and `SessionPaths.PreferUnzipped`), `strings.dll` to `messages.json` and `interp.zbd` to `interp.json`, and answers null where the folder holds none. `Choose` is the launch's rule: `--mod-folder=` beats the saved `modFolder` option, which a `--det` or synthetic run never reads; nothing else names one, so an old `extracted/` is read only when chosen. `Offered` lists the folders Game Options' Modding Folder row shows, and `HoldsAny` is that row's light check on a folder its dialog chose (a warning, never a refusal). Engine-free. The modder's page is [../mods/modding.md](../mods/modding.md).
