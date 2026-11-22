# Flight

The plane as a flying, shooting, damageable thing, plus its HUD and stunt mode. Reads plane stats from the extracted zrdr; owns the arcade physics and everything drawn over the pilot's view. Eight sub-namespaces, one folder each, and one page for all of them: `Flight.Airframe` (the flying node, its physics, collision and damage), `Flight.Weapons` (fire control, the projectile pool, targeting, turrets), `Flight.Ai` (the AI pilot and the surface hulls), `Flight.Camera`, `Flight.Hud`, `Flight.Modes` (stunt, Dogfight and the pause state), `Flight.Hangar` (the custom plane and its economy) and `Flight.Audio`. `Airframe`, `Weapons` and `Ai` name each other, since the controller owns the pilot and the pool that both drive it back; `Camera` names only `Airframe`, and nothing else in `Flight` names `Hangar`; `CSVM.Tests/FamilyOrderTests.cs` holds both rules. The module index in `docs/architecture.md` groups the entries by sub-namespace.

One `## src/...` entry per module, body at most 8 lines, 12 for the highest-traffic modules.

Traps do not live here; the rule is in `docs/architecture.md`.

## src/Flight/Weapons/WeaponDefs.cs
Typed reader over the shared `weapons.zrd.json` `BALLISTICS` block: 48 `WeaponDef`s (guns, rockets,
ordnance) keyed by `wep_*`, plus the `NO_AMMO_WARNING` empty-clip sound. It owns ballistics, damage,
allotment, the class flags, the specials and the `FIRE`/`FLYOUT`/`IMPACT` bindings, `IMPACT` keyed by
`SurfaceRegistry` id and `DESC` resolved through `Messages`. Modelled on `PlaneStats`. `RANGE`,
`DETONATION_DISTANCE` and `IMPACT_PROXIMITY` are each exposed twice, authored and squared, and the
rule for comparing them sits at the fields themselves; `ImpactHook` is the per-weapon detonation hook
`ProjectilePool.RunImpactHook` dispatches. Schema: [../formats/weapons.md](../formats/weapons.md);
behaviour: [../org/ordnanceTypes.md](../org/ordnanceTypes.md). Inspect with `--dump-weapons`.

## src/Flight/Weapons/Loadout.cs
Two layers over `CSVM/data/stock_loadouts.json`. `StockLoadouts.Load` parses the file into per-plane
`LoadoutDef`s; `Loadout.Bind(def, builtPlane, WeaponDefs)` resolves each gun slot's markers to live
muzzle `Node3D`s and its caliber plus ammo, or its named `weapon`, to a `WeaponDef`, and each hardpoint to its `pylon`,
yielding `GunGroup`s with their own ammo counters and `Hardpoint`s. Turret slots bind but stay inert.
`Loadout.ForRig` synthesizes a lab loadout covering the airframe's whole rig rather than only what
stock names (its node-free `RigDef` keeps a slot's named `weapon`), and runs it through the same `Bind`, so there is exactly one bind path; `BindAi` (an AI def's `weapons`) and `BindWingman` (a wingman's pick, [../org/aiPilot/aiWeapons.md](../org/aiPilot/aiWeapons.md)) end in it too. `StockLoadouts.Overlay` lays the `Supplement` file over the committed one, a supplement plane replacing any committed def on its model. `Hangs`, `WingPylons`, `WingCounts` and `PylonForCell` read a fit the other way, which pylons it carries, how many each wing hangs and which one a saved ordnance cell names, off the rig's odd-to-port split rather than a count heuristic, so the flight check, the ammo screen and a fresh hangar build all bound their cells alike. `ApplyRocketOverride` is the `--rocket=` hook, every pylon re-armed with one named weapon, which the human assembly and the weapon lab both call. Inspect with
`--dump-loadout`. Slot-to-firepoint binding: [../formats/markers.md](../formats/markers.md); schema:
[../formats/loadouts.md](../formats/loadouts.md). Read `LoadoutChoice.cs` next.

## src/Flight/Weapons/LoadoutChoice.cs
One pilot's edits to a fit, and the rosters the Ammo Selection screen offers. `LoadoutOptions` holds
the two dropdowns parsed from the same file's `selectable` block, authored in the original's own
order and neither derived nor sorted. `LoadoutChoice` keys its picks by slot identity rather than by
position in a def's arrays, and `ApplyTo` lays them over a base handed in rather than looked up, so a
custom plane's saved fit takes the same path and a pick for a slot the base lacks is dropped. Guns
are slots 1 to 4; ordnance is either a physical pylon, which the loadout screens read off the fit,
or a saved record's wing cell naming a pylon only against a fit (`Loadout.PylonForCell`). `None` is
an explicit empty mount taking no pick, a null entry no choice at all. Fills: `Session/Campaign/CampaignLoadout.cs`.

## src/Flight/Weapons/WeaponBench.cs
The world-less "do all 48 weapons mount and fire without throwing" pass check behind `--weapon-test`
and the `weapons-fire` in-engine suite: one static `Run(plane, Loadout, WeaponDefs, ProjectilePool)`
over a parked plane that spawns straight into the caller's pool and returns the report plus the
counts a suite asserts on. It needs no world, no colliders and no frame, since `Spawn` does the
muzzle math and the pool insert synchronously. Both callers hand it `Loadout.ForRig`'s loadout, so
every weapon fires from every mount of its class rather than only from what stock names. Read
`Loadout.cs` for the rig it binds and `Projectile.cs` for the pool it fills.

## src/Flight/Weapons/FireControl.cs
The fire-control state machine, a plain engine-free class: trigger edges, per-group `FIRE_RATE`
accumulators and muzzle rotation, ammo draw-down, both weapon selectors in either direction with
their on-empty auto-advance, the rocket pull and cooldown gate, and the two once-only dry cues.
`Step(dt, FireInputs)` takes raw held booleans, detects every edge inside, splits the pad's one
button per class into a tap forward and a hold back, and returns decisions in one reused `FireOutcome`; `FlightController.ApplyFireOutcome` performs them against muzzle
transforms, `ProjectilePool` and `FlightAudio`. Ammo mutates through the node-free
`IGunSlot`/`IPylonSlot` views, so `Loadout` stays the single store the gauges read and a decision
cannot diverge from the counters mid-tick. The slot index math is `WeaponCursor.cs`; read it next.

## src/Flight/Weapons/AimAssist.cs
The gun aim assist, decoded in [../org/aim-assist.md](../org/aim-assist.md). `GunAimSlot` is one gun barrel's
plane-local state and `Tick` the per-frame forget and catch-up pass over it; `TryIntercept` is the constant-velocity
lead solver every other module in the namespace consumes rather than re-deriving; `Scan` picks the target the original
would pick out of an `AimCandidateSet`, whose four lists are kept separately and filled by `ProjectilePool` and
`DestructibleRegistry`, the structure one whole through `AddStructures` for the player and narrowed to the flagged
mission-structure nodes through `AddMissionStructures` for an AI pilot; `FireDirection` is the whole fire call in one
place and `Scatter` its launch cone; `Hostile`, `TeamOfPilot` and `LobbyTeam` (a team Dogfight's band) own the team space. A static, engine-free class that reads no clock of its own, so it unit-tests
without a `FlightController`, which owns one `GunAimSlot[]` per firable gun group. Read `FireControl.cs` next.

## src/Flight/Weapons/TargetRef.cs
The one abstraction over everything the player can select: an enemy Fury, a zeppelin engine and a
turret emplacement are three unrelated C# types, and every consumer downstream reads this and never
the underlying type. It wraps an `AimCandidate` rather than restating it, adding what the aim assist
has no use for: `Kind`, `Class` and `Objective`, the display names and labels, and optional health
and armor. `Classify` is the decoded class model, `CategoryLine` composes the marker's first line,
and `SortsFirst` is the pair of overrides that put an objective or a hostile round in flight ahead of
every sector. Pure data, no Godot node; pinned by the `target-ref` suite. Decode:
[../org/targeting.md](../org/targeting.md). Read `TargetPool.cs` next.

## src/Flight/Weapons/TargetPool.cs
The player's classed candidate pool: three lists of `TargetRef` (`Enemy`, `Ally`, `NonAircraft`, reached through
`Of(TargetClass)`), rebuilt from scratch on every `Rebuild`, the original's own contract and why a spawn appears and a
death disappears with no extra plumbing. It walks the aim assist's aeroplanes and live ordnance only; the mission's
sites arrive through `objectives` under their record's flag, `objective` on the Enemy cycle and `other_target` on the
Non-Aircraft, a site marked `AlsoObjective` on both, and a roster block's own flag marks its aeroplane's candidate. Sub-parts arrive through `subParts` only
while `selectedWeapon` carries `LOCK_ON`; a gun emplacement is on no cycle. The gamez ancestor chain `CollectOwners`
hands the `rating_biases` match, and a pool's own anchor name `NameOf` returns, are cached per destructible instance:
each name read allocates a finalizable `StringName`. A human aircraft carrying the race flag is on no cycle; `AircraftDisplayName` is the marker's name line. A stunt zone with no label pair, a course's sequence entry, gets a blank line 1 and its `Gate n` name. `TryTargetGeometry`, `TryRenderPosition` and `TargetLabel` read any target source's sim geometry, drawn position and log name for the AI's weapons, its acquisition and the HUD markers. Read `TargetSelection.cs`; decode: [../org/targeting.md](../org/targeting.md).

## src/Flight/Weapons/TargetSelection.cs
One pilot's target selection: the sticky choice, the eleven actions and the lifecycle. One instance
per pane, and it owns its `TargetPool`. The split between the action handlers, which only mutate the
class and the selection identity, and `Resolve`, the per-frame pass that re-sorts and re-finds the
selection by entity before falling back to the list head, is the original's, and that fallback is
the whole decoded lifecycle: auto-acquire, switch-on-death and drop-on-class-change are all the same failed re-find. The two remake-only rules are `NearestAfterKill` (a setting, off by default, that moves the lost-selection re-resolve alone onto the nearest entry by distance, leaving the acquire and every class change on the head) and `ZoneFirst` (set on a race run's seats alone: Next Enemy pressed off the next zone (a course gate or a Danger Zone) and a zone's passing both select it). `SectorKey` is the cycle comparator, and `Select`/`ApplyInitial` are `--target=`'s seam. No
Godot node dependency; pinned by the `target-selection`, `target-flag` and `stunt-race-zone-first` suites. Decode:
[../org/targeting.md](../org/targeting.md). Read `TargetHud.cs` for what draws the result.

## src/Flight/Weapons/SeatTargeting.cs
One human seat's targeting input, stepped on the rendered frame: the per-frame candidate scan into
the pilot's `TargetSelection` (`Selection`; aircraft, surface vehicles, fused ordnance, and the `SubParts` and
`Objectives` feeds a session binds), the attacker queue's death prune, `InitialTarget`
(`--target=`, spent once on the first non-empty pool), then, only while `InPlay`, the eleven
targeting rows (`RowDown`), the pad's tap/hold splitter (`SplitterDown`) and the spyglass toggle.
It also holds the seat's aim options, the `AimAssistLevel` its rounds fire with and the remake-only `LeadMarker`.
`TargetingFrame` is what it reads off the aircraft each frame. `FlightController` owns one as
`Targeting`. Decode: [../org/targeting.md](../org/targeting.md). Read `TargetSelection.cs` next.

## src/Flight/Weapons/TurretDefs.cs
Typed reader over the shared `ai.zrd`'s `TURRET` section, 42 `TurretDef`s: the carried/standalone
split (`CREATE_STANDALONE` present and zero means carried, looked up by `TITLE` from a host, while
`NODES` patterns mean world emplacements), the `PARTS` kinematic chain, the `WEAPON` sub-block whose
`NAME` is a BALLISTICS id, the arcs, the attack and bored duty-cycle windows, and `SOUNDS.CANNON`. It
tolerates the eight engine-accepted keys nothing authors, and `FindByTitle` mirrors the engine's
lookup, where a titleless entry matches unconditionally. `TeamId` carries the decoded loader default.
Schema: [../formats/turrets.md](../formats/turrets.md); the team space:
[../org/targeting.md](../org/targeting.md). Read `TurretController.cs` next.

## src/Flight/Weapons/TurretController.cs
One `ai.zrd` turret gunner, both families: carried (`BuildCarried` off the vehicle def's
`TurretMount`s, ticked by `FlightController.SimStep`) and world emplacement (`BuildEmplacements` per
matched `NODES` node, ticked by `Session/TurretEmplacementRuntime`). Per tick it takes the cheapest
hostile by `Cost` over the vehicle list, the world emplacements, the mission structures and the
`TARGETABLE` rounds, solves the lead (`AimAssist.TryIntercept`), slews the PARTS nodes inside the
arcs and runs the fire gates, renewing its `GunVoice` per round. A carried gunner reports its rounds
to its host rig, the network path; an acquired human goes once per episode to `ProjectilePool`.
Decode: [../org/targeting.md](../org/targeting.md), [../formats/turrets.md](../formats/turrets.md).

## src/Flight/Ai/SurfaceVehicle.cs
One built hull: no pilot, no flight model, no `FlightController`. Its movement is the scripted-path
follower's law (`PathFollower.cs`, [../org/flightModel.md](../org/flightModel.md)) over an
unbounded route, the generator's take-off run then a lazy walk of the patrol net's edges, height
pinned to the water. `Patrol` is the roster and `SET_AI_NET` assignment, `Launch` the generator's,
`Wake` the `WAKEUP_ENEMIES` arm a block's `deactivated` waits on. Damage is the chapter's pool on
the root, a rung of the injure ladder playing as it falls, the death leaving the parts to the death
sequence. Its gun is `SurfaceGunner.cs`, stepped for a woken, undestroyed hull; `Session/World/SurfaceVehicleRuntime.cs`
builds one. A replicated hull chases the host's `TryReadPatrol` samples under `Airframe/ZeppelinReplica.cs`'s law.

## src/Flight/Ai/SurfaceGunner.cs
One hull's gun ([../org/aiPilot.md](../org/aiPilot.md) "What a `mode ship` vehicle runs"): the
acquisition, mount and fire decision a patrol boat runs, built from the def's own `weapons` tuple
and the model's `turret` > `gun` > `firepoint` chain, or not built when any input is missing. It
sweeps the pool's three candidate lists under the team gate, ranks with the non-`jet` scorer and the
defs' class biases, holds a target for a hardcoded 20 s, aims through `SurfaceGunMount` and
fires on the authored window, interval and magazine, dropping non-aircraft candidates so a boat does
not shoot a boat, which is why the aircraft-first preference is not spent here. No pursue gate and no
quick draw, neither reaching a hull. `AttackRadius` is the hull's own ATTACK volume, the one both decoded scorers admit on, never its activation ([../org/aiPilot.md](../org/aiPilot.md)). Its `GunVoice` is renewed per tick from the hull origin ([../org/weaponFire.md](../org/weaponFire.md)). Suites: `surface-vehicle-guns`, `surface-gun-voices`.

## src/Flight/Weapons/ISurfaceVehicles.cs
What a plane and its projectile pool read of a mission's surface hulls: `Vessels`, the list the
proximity fuse measures against, and `CollectVehicles`, which puts every hull on the aim assist's
and the target scan's vehicle list. `FlightController.SurfaceVehicles` and
`ProjectilePool.SurfaceVehicles` hold it. The session builds and steps the hulls, so its
`Session/World/SurfaceVehicleRuntime.cs` is the one implementation and `Flight` never names it.

## src/Flight/Hud/WeaponCursor.cs
`FireControl`'s internal ammo-slot index math, an `internal` class nothing else may call: `NextArmed`
is the firing cursor, the selected slot while it has rounds and otherwise the next armed slot
forward-wrapping, and `NextSelectable`/`PrevSelectable` are where a manual selector press lands, the
nearest armed slot either side of the cursor with empties skipped. Both are one private walk taken in
two directions, so the skipping and the wrap cannot drift apart. Each slot is its own selectable
position whatever it carries, so the selector steps across slots rather than ordnance types and
cycles even a uniform loadout, the per-hardpoint reading the original gives at the controls.
Stateless, proven through `FireControl`'s own interface. Read `FireControl.cs` next.

## src/Flight/Airframe/FlightReentryLatch.cs
Flight's consumed-input latch. A cutscene skip or a pause-sheet dismiss hands input back on the
frame the control that confirmed it is still down, and one control serves both sides: gamepad B is
`MenuBack` and `FireGuns`, gamepad A is `MenuAccept` and `FireRockets`, and a cutscene takes any key.
`Arm` runs where input comes back and `Read` is each latched action's own read after it, released
until that control lets go; `Latched` names the discrete commands covered and
`SeatControls.Command` is the one read site they share. The arm takes no button reading: a
re-entry point can run inside an input handler whose snapshot predates the press this exists to
swallow. The rule itself is `Bindings/HandoverLatch.cs`, which the load gate shares. Pure state, public so its own unit tests drive it. Read `FireControl.cs` next.

## src/Flight/Weapons/Ballistics.cs
The VELOCITY/ACCELERATION/GRAVITY integration every round steps with: a static, Godot-`Node`-free
class holding `Step`, one round's per-frame advance mutating position and velocity in place, and
`March`, the reticle's capped walk. Extracted so the pool and the pipper cannot silently diverge,
while each caller keeps its own step size and loop. `BombStep` and `BombImpact`, a released bomb's
fall and its first meeting with the ground, are shared by the pool and the bomb ring. `LaunchSpeed` is the seed pair both take, and the motor rule and the prohibition
on ever reducing a speed are stated at the members that hold them. Behaviour:
[../org/ordnanceTypes.md](../org/ordnanceTypes.md); the census behind a fixed `dt` for `March`:
[../formats/weapons.md](../formats/weapons.md). Read `Projectile.cs` for the pool that steps it.

## src/Flight/Airframe/DisablingIntensity.cs
The shared `SONIC`/`FLASH` intensity, decoded in
[../org/ordnanceTypes.md](../org/ordnanceTypes.md): a static, Godot-`Node`-free `TryResolve`
returning the wash weight and the stun duration, plus `FacingDot` for the `FLASH` direction
convention. The curve is a plateau that fades over the last quarter of the radius, so both distance
inputs are squares, the engine's own distance routine returning a square and this path never taking a
root. `FLASH` adds the facing test and `SONIC` does not, which is the only behavioural difference
between the two flags. The consumers are the player's screen wash, the AI stun and the smoke screen,
and this module knows about none of them. Read `SmokeScreens.cs` next.

## src/Flight/Hangar/Difficulty.cs
The difficulty setting, as the engine's own 0/1/2, and the two things one integer `k` does at spawn:
multiply a hostile vehicle's armour and health maxima
([../org/vehicleDamage.md](../org/vehicleDamage.md)), and shift that pilot's nine skill ratings
before they interpolate ([../org/aiControlLaw.md](../org/aiControlLaw.md)). `AppliesTo` owns the one
gate both stand behind, which is hostility, so a neutral takes neither; `FactorForSpawn` and
`SkillRatingForSpawn` are the two answers, the second exempting an `ace` block. `FactorForSpawn` also multiplies in `CoopGuestFactor`, a remake-only rule of half again per co-op guest, behind the same gate. `Parse` takes both
shipped vocabularies, which name the same three tiers. Read `PlaneStats.cs` next.

## src/Flight/Weapons/TanglerChoke.cs
The choker's engine-dead duration, decoded in
[../org/ordnanceTypes.md](../org/ordnanceTypes.md) "The choker, settled": a static,
Godot-`Node`-free `Duration`, plus `EngineDeadBounds`, which resolves the bounds the way the original
does, as a pair of globals every `TANGLER` parse overwrites so the last entry carrying one wins for
every choker in the install. The curve's numerator is squared while its radius is raw, an authentic
unit mismatch the floor covers, and whether an aircraft is caught at all is the cloud's own
squared-radius test in `ProjectilePool.StepTanglerClouds`. The seconds go to
`FlightController.TryChokeEngine`; this module knows nothing about aircraft. Read `Projectile.cs`.

## src/Flight/Airframe/SmokeScreens.cs
The `SMOKE_SCREEN` mechanism, decoded in [../org/ordnanceTypes.md](../org/ordnanceTypes.md)
"SMOKE_SCREEN is a stun trap", as three types in one file. `SmokeScreenRule` is static and
Godot-`Node`-free, holding the catch test and the human wash's cadence; `SmokeScreenTunables` reads
the three `player.json` keys with the loader's own image defaults; `SmokeScreens` is the world
registry, where `Lay` is the fire path's entry on every machine (such a weapon spawns no round) and
`SimStep` runs the timer down and stuns or washes every other in-play aircraft flown on this machine
inside the cone about the layer's live pose. It is not an occluder: no collision, no visibility and no targeting role. Each screen drives
its own emitter over the `ISmokeEmitter` seam, whose engine side is `SmokeScreenEmitters`.

## src/Flight/Airframe/BeeperTags.cs
The `BEEPER` and `BEEPER_SEEKER` pair, decoded in
[../org/ordnanceTypes.md](../org/ordnanceTypes.md) "The beeper and the seeker, which are one weapon
in two halves", as three types in one file. `IBeeperSubject` is the three facts a tag reads off its
aircraft, implemented by `FlightController` through a partial declaration here so the registry and
its tests run without an engine. `BeeperTagRule` is the static arithmetic: the countdown with its
dead-aircraft slam, the inverted alignment dot, and the running-best comparison with its four
literals. `BeeperTags<TAircraft>` is the world registry holding every creation gate, the per-step
list with its tail, and the seeker's per-frame `PickTarget`. Read `Projectile.cs` next.

## src/Flight/Camera/CamParams.cs
One aircraft's camera tuning out of `camparam.json`
([../formats/camparam.md](../formats/camparam.md)): the `default` block with the plane's own block
layered on top. Seven of the eleven airframes carry one; the other four take the 13.0 default.
Mirrors `PlaneStats.Load`'s shape (the same `Load(zrdrPath, planeNodeName)`, the same nearest-wins
resolution) and like it is loaded once per distinct plane and cached by `GameSession`. `FromData`
says whether the values came out of the file, so a partial extraction still flies and the log
distinguishes a value the data states from the built-in fallback. Read `CameraController.cs` next.

## src/Flight/Camera/PilotViewMode.cs
The three views a pilot can SELECT, valued as the engine's own camera modes (Chase 0, Cockpit 6,
Nose 7), and `PilotView`, the pure rules over them: the cycle key's three-stop order, the
first-person test the anim data's `PLAYER_1ST_PERSON` condition is answered with, the view in force
this frame (a held look-behind is an external pose outside first person and a head look-back inside
it), and the `--view=` spelling. It also holds the selectable list, the label and the step both Options screens draw the Default View row from, so one vocabulary serves the camera and the menus.
Engine-free, so the decisions unit-test without a camera, while
`CameraController` holds the state and the `Camera3D` they act on. Decode:
[../org/cameraViews.md](../org/cameraViews.md).

## src/Flight/Camera/CameraController.cs
The flown aircraft's camera: the roll-following chase pose and the head that swings it, the
look-behind, the right-stick look-around, the weapon lab's held-airframe orbit, the three static
cameras through `Statics`, and the pilot's selected view mode (`PilotViewMode` decides, this class
holds the state and the camera, `StepViewKeys` takes the selection controls' press edges, and `ResetToChase` is the player's own destroy callback). The chase
radius is per plane and dynamic, `Dist + DistFactor` times speed plus `DistTransient`'s authored
throttle term; `ExternalRadius` bounds it and carries the numpad zoom outward from the near bound. The zoom's three resets apply only with `Utils/CameraZoomMemory.cs`'s option off, and `RememberZoom` seeds and saves the remembering pilot's zoom.
The settled chase pose is `AuthoredRig`, the decoded rig off camparam's `thirdp_*` pair, turned by two aircraft frames `EaseFrame` eases at the `*_catch_up` rates times `CatchUpScale`, frames the look-behind shares (on an Assisted seat those frames ease toward `LevelChase`'s bankless frame instead of the attitude, held per `Shot` in `_levelHold`); `ChaseSwing` turns its offset and aim together by `Head`'s angles, so the snap cluster and the mouse orbit the camera while a settled head returns the exact identity; `PadSwing` then turns the finished chase pose rigidly about the aircraft for the look stick's absolute aim outside free-look, and `StepHead` is where the placing view hands the head its elevation floor. Cockpit and Nose mount rigidly at the
authored `cockpit_camera` marker with `Head`'s angles and their own FOV, the angles turning in the level frame on a flat Assisted seat; `HeadFrame` is the frame the head turns in, which padlock's offset and autohead's aim (`ToHeadFrame`) are taken in; every other pose restores `ExternalFovDeg`, the decoded 60 degree horizontal base the whole port draws the world at, which `GameSession` and `Launcher` also read when they build a camera, and the three static cuts take that angle undecorated. `StepEnhancedCues` is the enhanced presentation's whole arm, a speed widening of that external FOV, inert on the faithful path; both presentations ride the same two eased frames. Under a headset (`Headset`) the head reads no input and the look-behind is off, the chase is `XrMount.Chase` at `VrChaseOffset`, the static cuts hold the level heading they cut to, each write names its `XrAnchor` and `Shot` counts the cuts; with the rig's `Fade` the view keys wait for black (`XrFade.Cover`) and land together on it. Steers a `Camera3D` it does not own, `FlightController` its only host. Decode: [../org/cameraViews.md](../org/cameraViews.md).

## src/Flight/Camera/StaticCameras.cs
The three cameras that hold a WORLD point and re-aim at the aeroplane: the crash cut, the death camera the pilot's
own destruction enters, and the flyby. One placement shape serves both random ones, a circle about the flight axis
carried `speed · interval + z` along the nose, and one clearance serves all three, a vertical probe that never lets
a spot sit closer than `crash_elev` above the terrain under it. The flyby adds its own bookkeeping: a drawn watch
deadline in sim time and a drawn switch distance, the re-site landing on the step after both are past. A headset's
flyby takes the same draws but sits `VrBehindM` behind the tail and watches `VrExtraWatchS` longer. Placement and
clearance are static and engine-free but for the `IWorldQuery` probe; `CameraController` owns one and does the
aiming. Decode: [../formats/camparam.md](../formats/camparam.md).

## src/Flight/Camera/HeadLook.cs
The pilot's head, decoded from the original's shared look controller and shared by every view: it
aims the two first-person views and swings the chase camera, floored per frame by whoever places
the frame (level in first person, straight down on the chase camera, the original's own two literals). It holds the TARGET angles the input sets and the SHOWN angles chasing them exponentially, 3.0/s in elevation and 5.0/s in azimuth, and `Step` picks this frame's target before always chasing it, so
the snap, free-look, padlock, the centre key and autohead all reach the eye through one law. The four input paths are the original's: a snap-mode numpad direction mapped through `SnapTargets`, a free-look numpad direction or mouse pan integrating the targets at a fixed 2 rad/s along the normalised input direction, the centre key zeroing both, and padlock taking the whole bearing of whatever `TargetOffset` offers through `PadlockTargets`, with no clamp of its own and no azimuth limit at all.
`LookMode` is the original's own mode byte (0 snap, 1 free-look, 2 padlock) and `SelectMode` writes it exactly once a frame: the `K`, `L` and `J` selectors on their press edge, then `HeadLookInput.ForceSnap` (the cockpit look-back); no device writes it, so both the numpad and the mouse obey the mode the keys chose, and padlock is left only by its own exit scan, which `Step` runs after the frame's bearing so the frame a direction arrives on still aims at the target and the snap state owns the next one.
A snap frame with no direction and no held pan zeroes the targets, and it and a padlock frame with nothing offered are the only kinds that consult `IdleAim`, the no-input hook `AutoheadTarget` fills; a free-look frame holds the pose the pan reached until a selector, a further pan or the centre key moves it.
`HeadLookInput.Looking` claims the pan with no motion on it, in either mode, so a held control over a still mouse holds the pose. `Nearest` wraps the padlock target onto the near side of the shown angle, the original's own crossing of the tail, and is scoped to that arm alone so the clamped relative paths still swing back through the front. `Reframe` moves an aim between two frames along the same world direction, the level frame's autohead.
`StickLookFilter` is this file's other type, the centre band and 40 ms lag the raw look stick passes through before it aims anything, one instance inside the head, where snap aims by it and free-look turns at the 2 rad/s pan rate times it while `Active` (`PadRates`), snap down to the aim's lower edge and free-look to the view's floor, and one in `SeatLook` for the chase swing, which eases its released pair home at the head's rates; ask its `Active` whether the stick is claiming a view, never its filtered pair. Engine-free apart from `Mathf`; owned by `CameraController` as `Head`, stepped by `FlightController` on the sim clock.

## src/Flight/Camera/SeatLook.cs
One flight seat's look controls, read once a frame into `HeadLookInput`: the snap cluster, the mouse
pan under the held free-look control (`SeatMouse.LookTravel`), the look stick through the pad curve,
the centre key and the three mode selectors, with `PinnedView` (`--view=` digits) and `PinnedLook`
(`--look=`) behind the live controls. `StepChase` is the chase view's own absolute swing of the stick
through a `StickLookFilter` that eases home, released while `HeadLook.PadRates` hands the stick to the
head, and cut back to centre by `CutAway`. `Autohead` answers the head's idle aim under `AutoHeadTurn`. Every read takes `muted`
while a network pause's sheet is up. `FlightController` owns one as `Look`; read `HeadLook.cs` next.
The cockpit read (not the chase) carries `OpentrackReceiver.SharedAim` as `HeadLookInput.Tracked`.

## src/Flight/Camera/OpentrackReceiver.cs
Opentrack's "UDP over network" output on a loopback port: a 48-byte datagram of six native-order
doubles (x, y, z, yaw, pitch, roll), of which `Parse` keeps yaw and pitch as the head's azimuth and
elevation in radians. `Poll` drains the socket and answers the newest pose, null once none is fresher
than `StaleSeconds`. `SharedAim` opens one process-wide receiver on `headLook.trackingPort` (4242)
while `HeadTrackingSetting.Active`; `HeadLook.Step` sets the targets from it in snap and free-look,
under a held snap direction, Look Back and padlock.

## src/Flight/Hud/CockpitVisibility.cs
The per-mode hiding the original applies to the pilot's OWN aircraft in a first-person view: Cockpit
draws `cockpit1` and hides the `healthy` body, Nose hides the interior, the body, `markers` and
`dontmove`, and every external pose renders the plane as built. `Rules` is the pure decision over
`(PilotViewMode, firstPerson)`; `Apply` writes one frame's answer, keyed to the pose that frame took,
so a held look-behind brings the body back. The interior takes node visibility. The airframe groups
move from the seat's `Display.SplitScreen.OwnAirframeLayer` onto its `FirstPersonLayer`, which only
that pilot's pane and disc leave out, so other panes and the Danger Zone photograph still draw them,
and so do `CockpitReseat.Hidden` and the parts given to `Reseat` (stores, a stereo body's twinned meshes) on the frames the interior or the transplanted panel is drawn. A model pack's body cockpit (`Mech3.RigCockpit.FromBody`, `BodyCockpit`) keeps the body in Cockpit, hides the interior, and moves every airframe node its `hide` list names, found outside `cockpit*`, off the same layer; Nose and the external poses are unchanged. Its transplanted panel (`Mech3/CockpitTransplant.cs`, `Shown.Transplant`) takes `Visible` exactly where the interior would, and on each show is stamped onto `SplitScreen.WorldFlareLayer`, the one layer only that pilot's pane camera draws, since `SeatAirframe` stamps the whole model after the bind. Decode: [../org/cameraViews.md](../org/cameraViews.md).

## src/Flight/Hud/CockpitReseat.cs
The remake-only fix for the Cockpit view's floating wingtip lights and prop discs, in both
presentations. `Bind` copies lights (onto interior fin peaks, `FinPeaks`) and hand-fitted prop
stations (`PropSeats`) onto the interior while it is still a child of the plane model, so the
copies follow it into the cockpit pass, and lists open-air lights (`OpenAirFlares`) to hide. `Sync`
mirrors each original's visibility and spin onto its copy; `FirstPersonDressing` calls it while the
interior is drawn, and `CockpitVisibility` takes `Hidden` out of the pilot's own pane. Copies come
from `Utils.SceneCopy`, unindexed, on `ShaderTwins.Copy` materials. A body cockpit binds none, since
its outside parts are the ones in view, and neither does the stereo path. Rules and the per-airframe outcome: [../org/cameraViews.md](../org/cameraViews.md), "Remake-only" under mode 7.

## src/Flight/Hud/FirstPersonDressing.cs
What one pilot's own aircraft wears in a first-person view: `Visibility` (`CockpitVisibility`),
`Interior`, `Panel` (`CockpitGauges`), `Pass` (`CockpitOverlay`) and, under the stereo path,
`Stereo` (`XrCockpit`), all null on a rig built no interior; `Eye` is the `cockpit_camera` marker the pass stands on; a flat body cockpit's `Interior` is its transplanted panel and `Body` its eye and twins, and `BuildPass` builds `Pass` over either. `Show` applies one frame's rules to the pose the camera took, not the selection, so a
held look-behind brings the body back, and takes the screen-space cluster off while the panel is
on screen: the interior, or a body cockpit's transplanted panel once it carries a dial (`Panel` bound); `Leave` takes everything off for an outside vantage; `DriveNeedles` moves the panel
after the HUD's own feed. `FlightController` owns one as `Dressing`. Decode:
[../org/cameraViews.md](../org/cameraViews.md).

## src/Flight/Hud/CockpitOverlay.cs
The cockpit interior's own render pass, the shipped path `--no-cockpit-pass` opts out of. It re-parents
the built `cockpit1` node into a `SubViewport` with a `World3D` of its own, on the mount
`PlaneBuilder` gave it less the `cockpit_camera` eye (`FirstPersonDressing.Eye`), turned about that eye, and puts the pass camera at that world's origin aimed by
`CameraController.FirstPersonPose` over `CameraController.HeadFrame` with the plane position and `cockpit_camera` offset both zero,
since those cancel between eye and panel, so the projection is the main world's exactly. The
viewport sits on `HudLayers.CockpitPass`, over the flare and whiteout overlays and under the HUD,
lit by a re-aimed copy of the world's sun and a duplicated Environment (enhanced adds shadows). `GameSession.BuildCockpitPasses` builds one per `PlayerRig` where `InteriorInPass` holds, which a stereo session never does, through `FirstPersonDressing.BuildPass`; `Sync` follows
the interior `Visible` and sets each material's `light_origin` to the eye for the point lights. `BuildBody` takes a flat body cockpit's panel instead, placed from its model root's pose less the `cockpit_camera` eye and turned about the shake pivot, and each `Mech3/PlaneBuilder.cs` `FlatBody` twin takes its original's plane-frame pose and visibility per `Sync` (`Mech3/BodyTwins.cs` `Mirror`), the original joining `CockpitVisibility.Reseat`. The pass Environment keeps SDFGI and SSIL off whatever the Global Illumination option says (`Effects/GlobalIllumination.cs`): over a world holding only the interior, SDFGI would replace its colour ambient with near black. `GameSession.FollowGlobalIllumination` moves the world's Environment alone.

## src/Flight/Hud/XrCockpit.cs
The cockpit interior under the stereo path, drawn in the main world the cockpit pass's way: while it
shows it is top level at the world origin, turned to the XR origin's axes and offset from that
origin as the airframe holds it (`InOrigin`, engine-free), so every transform Godot composes for it
is small. Its shader, `Mech3/SceneBuilder.cs`'s stereo interior variant, places each vertex from
its offset to the eye drawing it, read off the render thread by `Launch/XrEyeFeed.cs`. A stereo session always takes it; lifted, each geometry carries `Everywhere`, a box sized through the mount scale so no eye on a map culls it, and a sorting offset that puts it after the world's transparents on top of the one it was built with (the reticle overlay's). Hidden, it goes back under the airframe. `Live` tells a plane build to choose that shader; `EyeOffset` is the
plane's seated eye offset (`VrCockpits.cs`), so `EyeInAircraft` moves with the XR origin; it is the
seat's `IXrInterior`, and `Flight/Camera/XrRig.cs` calls `Follow` each frame. `XrCockpitTuner.cs` sets `EyeOffset`, `SetMountScale` and `PlaceStores` live. `Hang` carries a stereo-built part (a pylon store) at an airframe node's pose placed by the plane's store fields (`Placed`: the lateral distance times the spread, then the offset, in the aircraft's frame; `InInterior`; both engine-free). It keeps each part's airframe pose, so a store change or a rescale re-places them where a rebuild would. It reads only the mount and the eye, so a pack's replaced `cockpit1` and a rig's interior-unit gauge poses take the plane's scale and eye offset as the stock interior does. `Body` follows a body cockpit's panel instead (`Mech3/PlaneBuilder.cs` `CockpitPanel`), at real scale with the eye on `cockpit_camera`, where scale and store fields do nothing; `Mirror` gives each airframe twin its original's pose and visibility on every `Follow`, through `Mech3/BodyTwins.cs` `Mirror`.

## src/Flight/Hud/VrCockpits.cs
The reader of `CSVM/data/vr_cockpits.json`, the per-plane VR cockpit data the author tunes at the
headset: under `planes`, keyed by plane node name (`player_bhawk`), `interiorScaleFactor` multiplies
the `cockpit1` mount's `Mech3/PlaneBuilder.cs` `InteriorScale` (0.25 to 4, default 1), `eyeOffsetZ`
moves the seated eye in metres along the aircraft's Z, positive aft, and `eyeOffsetY` along its Y,
positive up (each at most 1 m, default 0). `storeOffsetZ` (positive aft) and `storeOffsetY` (positive up) move the pylon stores' stereo copies from their true pylon poses (each at most 1 m, default 0), and `storeSpread` multiplies each store's distance from the centreline (0.25 to 4, default 1), since the interior is not the airframe scaled; keys starting `_` are notes. A plane or field left out
takes the default. Read once per session by `Session/Roster/FlightRosterInputs.cs` only when the
stereo path draws the interior; a missing or malformed file or entry warns and falls back.
`Session/Roster/HumanFlightAdapter.cs` applies it; `XrCockpitTuner.cs` writes it.

## src/Flight/Hud/XrCockpitTuner.cs
The `--xr-tune` lab: in a stereo session, live nudges of the flown plane's interior scale and seated
eye offset from the right hand controller with its grip held (F22 to F24 on the keyboard), and of its
pylon stores' placement with the left grip held instead (no keyboard twin), a readout
on `XrHudPanel.cs`' surface, a save of the plane's values into `vr_cockpits.json` on disk, a reset to
the file, and a step to the next plane through the mission airframe swap. `Launch/GameSession.cs`
builds it and hands it the seat (`XrTuneSeat`) and the swap; it acts through `XrCockpit.cs`.
Arithmetic and writer: `VrCockpitTuning.cs`. Controls: docs/controls.md.

## src/Flight/Hud/VrCockpitTuning.cs
The tuning lab's engine-free parts: a step of each field on the file's grid and range (`ScaleStep`
0.025 is a millimetre per unit at the 0.04 mount, so the measured 0.875 alternative is five steps
down; an eye or store offset steps 10 mm, the store spread 0.05), the plane
order, the readout text, the held input's repeat (`VrTuneRepeat`), and `TryRewrite`, which writes one
plane's numbers into the file's own bytes, adding a field or an entry where missing, and refuses a
rewrite that would not read back with every other entry unchanged.

## src/Flight/Hud/XrMarkers.cs
The flight markers of a stereo session, which draws no canvas layer: the pipper (`ImpactReticle`),
`TargetHud`'s `WorldMark`s. Each is drawn by the flat HUD's own code into a
small 2D surface, its card, at `CardScale` texels per reference pixel (in the flat cockpit view a reference pixel spans
about 0.045 degrees, under one headset pixel). A marker within `XrMarkerLaw.RingDeg` of the view axis stands at its world
point (clamped to `MaxDistanceM`), facing the tracked head with the seat's up, a reference pixel spanning the flat view's angle. Past it, an
arrow and label hang on a ring in the head's frame at `RingDistanceM`. Setting the flat controls'
`MarksInWorld` stops their own drawing; `AnswerSpyglass` then answers `TargetHud`'s spyglass gates off the
head's view, and the selection on the ring carries the picture (`XrSpyglassDisc.cs`). In the None HUD mode outside the cockpit (`TargetHud.Textless`, from `Utils/HudModeSetting.cs`'s `Textless`) it places no `WorldMark` card, ring arrow or picture and releases the spyglass. Cards stand on `CullLayers.HeadOverlayLayer`; priorities: `Display/HeadLockedQuads.cs`; `Launch/GameSession.cs` builds it.

## src/Flight/Hud/XrSpyglassDisc.cs
The spyglass picture in a stereo session: `Camera/SpyglassView.cs`'s texture, rendered once at
`XrMarkerLaw.SpyglassSide` texels, on one quad on the head ring one radius inside the selection's arrow,
placed in the head's frame by its shader as the ring cards are, so both eyes see one mono picture at the
ring's 2 m. The shader masks it to a circle and draws the flat disc's rim and drop shadow, mixed in gamma
space as the canvas is. It stands on `CullLayers.HeadOverlayLayer`, which the picture's own
camera leaves out, at `HeadLockedQuads.SpyglassPriority`. `XrMarkers.cs` builds and places it.

## src/Flight/Hud/XrHudPanel.cs
The cockpit-locked HUD panel of a stereo session: the flown pane's chrome (HUD, message stack, held
scores, chat) is parented into its `PanelSurface` through `Camera/PlayerRig.cs`'s `ChromeParent`,
and `HudMetrics.cs` takes that surface as the HUD's window, so the HUD lays out as on a 1440p
screen. A quad in the XR origin's frame shows it, placed from `Launch/XrEyeFeed.cs` as the stereo
cockpit is, so it rides the seat in Cockpit and Nose and the chase pose in Chase, never the head; it
hides while no chrome layer draws. It draws at `Display/HeadLockedQuads.cs`' `HudPanelPriority`,
mixed in gamma space as a canvas layer is. `Launch/GameSession.cs` builds it; geometry is `XrHudPanelLayout.cs`.

## src/Flight/Hud/XrHudPanelLayout.cs
The HUD panel's geometry, engine-free: the 2560x1440 surface (the HUD's reference frame), the pose 2 m
ahead on the original's first-person axis (`PlaneBuilder.HeadPitchOffsetRad`, 4.7 degrees under the
seat's), the flat Nose and Chase view's 46.8 degrees tall, about 31 surface rows per degree, so every
surface pixel lands where the flat first-person view draws it. `Placement` gives the quad's transform
with or without the eye feed. Defaults are TUNE at the headset; coverage is
`CSVM.Tests/XrHudPanelLayoutTests.cs`, and the suite `xr-hud-panel` reads the live panel.

## src/Flight/Hud/XrMarkerLaw.cs
The stereo markers' geometry, engine-free: the tangent one flat HUD reference pixel spans in a view of a given vertical
angle, a point's place in the head's frame and its angle off the view axis, the `RingDeg` cone that sends a marker from
the world to the ring (25 degrees, TUNE: the flat views' 5 percent edge inset sits 29.5 degrees above the cockpit view's
centre and 21.3 above the chase view's), the ring's bearing (dead astern points down, as `EdgeMarker` does), a world
card's facing axes and a label's inward step, and the ring's spyglass disc: `SpyglassScale` 1.5 times the flat disc at the Nose
view's angle in every view (`SpyglassTangentPerRef`; at 21 headset pixels per degree it spans 104 pixels, where the flat
angle gives 69 against a 1440p screen's 96), its texel side at `SpyglassTexelsPerRef` (about 2.8 texels a headset pixel) and
its place inside the arrow. `CSVM.Tests/XrMarkerLawTests.cs` covers it; `XrMarkers.cs` is the user.

## src/Flight/Hud/WorldMark.cs
One marker a flat HUD draws at a world point, as data: its style (`WorldMarkStyle`: the selection's
box and label, or a tag), point, colour, tag, the selection it labels, whether
the gun's reach boxes it, and its edge stagger. `TargetHud.WorldMarks` lists
them; the flat pane projects them through its camera, `XrMarkers.cs` places them in the world.

## src/Flight/Hud/CockpitGauges.cs
The authored instrument panel inside the pilot's own `cockpit1` interior: five needle nodes take an
absolute angle each frame, the artificial-horizon ball and the compass drum take the engine's own
basis, and the belts, damage-zone skins, readouts and two warning lamps take the state their
condition says. All of it reads `GaugeCluster`'s already-computed values rather than re-deriving
them, so the 3D panel and the screen-space dials cannot disagree. `Bind` finds the nodes in one
built interior or a body cockpit's transplanted panel (`Mech3/CockpitTransplant.cs`, preferred by
`Bind(PlaneBuilder)`), null without either; `Apply` is the per-frame write, called only while the
panel is on the screen. Names and rotation rule: [../formats/hud.md](../formats/hud.md).

## src/Flight/Weapons/ImpactOutcome.cs
"What should happen when this weapon hits this surface id" as a value: the effect name and which
`IMPACT` slot it came from, the sound, the stand-in burst, whether the effects runtime is owed the
name (`EffectOwed`, so a struck aircraft, which stands nothing in, still plays its `default` row)
and the damage/blast-radius pair. `Resolve` is the whole decision, with no Godot type, scene or sound
archive behind it; `ImpactSuppression` is the mask a weapon's impact hook returns.
`ProjectilePool.Impact` reads the struck surface id and the `struckAircraft` fact and calls it,
`Apply` performs the answer. The stand-in ladder and `default`-row backfill are decoded at members.
Decode: [../org/weaponImpact.md](../org/weaponImpact.md), [../formats/weapons.md](../formats/weapons.md).

## src/Flight/Airframe/AircraftPresentation.cs
What one aircraft shows and sounds like beyond its model, owned by `FlightController` as
`Presentation`: the own-ship `Audio` or the positional `EngineAudio`/`WeaponAudio` pair, the
`Shake` and its `ShakePivot`, the animated `Props`, `WingLights` and `Surfaces`, the
`ExhaustSmoke`, the per-pane `SpeedCue` and `WindStreaks`, the damage `Visuals`, and the livery
(`Scheme`, `ShippedSkins`, `Painter`), which an airframe swap carries to the rig it rebuilds.
An assembler sets each part once at the build; the aircraft advances and resets them, and none
of them decides flight. Read `DamageVisuals.cs` next.

## src/Flight/Airframe/AircraftWeapons.cs
One aircraft's weapons, owned by `FlightController` as `Weapons`: the `Loadout` and the shared
`ProjectilePool` it fires into, the mounted `Ordnance`, the `SmokeScreens` a pylon lays into, the
carried `Turrets` and the scripted triggers and caps a session or lab sets before the node enters
the tree (`AutoFire`, `AutoFireRockets`, `InfiniteAmmo`, `AmmoCapOverride`, `InitialGunSelect`).
`Fire` is the `FireControl` state machine the aircraft builds in `_Ready` and steps; the weapon
lab drives `SelectGunGroup`/`SelectPylon` through it, and `Restock` tops every slot up on a
respawn or a rearm. The firing step itself stays on the aircraft, which owns the muzzles, the aim
slots and the audio. Read `FireControl.cs` next.

## src/Flight/Airframe/CrashRig.cs
One aircraft's crash rig, owned by `FlightController` as `CrashRig`: the `AnimRuntime` its crash
and destroy defs play on (`Runtime`), their `Anchor`, the surface-indexed def vector (`Defs`, held
on `AircraftLifecycle`, which selects from it), the airframe's `DestroyDef` and whether that def
lands the wreck itself (`DestroyDefFliesWreck`). A spawn may `Arm` a deferred build that a
frame-budgeted pump completes; every reader forces it through `Ensure`, so a kill never finds the
rig unreachable. `Bind` sets the whole rig in one call, and `ResetToRest` is a respawn's undo of
what the death defs played, from the built-state snapshot. Read `AircraftLifecycle.cs` next.

## src/Flight/Airframe/CraterGate.cs
Whether a round's ground strike asks for a crater, as a pure function with no scene behind it.
Two rules meet in `For`: the original's own, the struck node's `CAN_MODIFY` flag over a `CRATER`
weapon, which no shipped node satisfies, and the remake's own carve option, under which any rocket
warhead's ground burst carves. The answer is a `CraterAsk`, not a bool, because only the faithful
rule suppresses the weapon's `ANIMATION` and `SURFACE_ANIMATION` slots: the option adds a bowl under
a burst that still plays. `Enabled` is the run's answer, armed at boot from the saved
`rocketCraters` key (never under `--det`) or from `--craters`, its only two doors since no menu row
offers it, and read by `ProjectilePool.Impact`. Decode: [../org/craters.md](../org/craters.md).

## src/Flight/Weapons/Projectile.cs
`ProjectilePool`, the shared-world weapon-fire subsystem: a fixed pool of rounds integrated off the
weapon data (launch and inherited velocity with its decay, acceleration, gravity, the steering step,
the two fuses and the three end conditions), the swept hit ray over world and aircraft, and the
impact that follows, the struck material's `IMPACT` row for a ray hit and the `default` row for a
self-ended round ([../org/ordnanceTypes.md](../org/ordnanceTypes.md), "Which row a burst reads").
Visuals: tracers and tip discs, the flash triad (none from the firing pilot's Cockpit view), the
muzzle light (via `BindPointLights`, original mode puts both branches into the `WorldLights` point term, and Enhanced
the third-person flash into the pool's own `WorldLights.ForAircraft` set, which it commits itself; none under `Utils/ReduceFlashingSetting`), the `IMPACT` effect, sound ([../formats/sounds.md](../formats/sounds.md#a-weapons-own-sounds)), stand-in burst (none on an aircraft) and water splash. Damage and presentation
leave through the sinks (`DamageSink` behind `WorldDamageGate`, `EffectSink`, `WashSink`, `BeeperTags`, and
`TurretAcquiredPlayer`, the seam both turret families report an acquired player through); a burst gathers
bodies and aircraft nearest-first, cover-tested, never the firing plane. Remake-own rules: the velocity decay
ignores the held target (`InheritedFraction`); the tracer's pixel floor ([../org/tracers.md](../org/tracers.md)); Enhanced's astern burst ring; Enhanced's light on each round in flight (`SubmitInFlight`), a gun round's only from `TracerGlowStart` ahead of its shooter, a rocket's fading in over `RocketGlowFar` ahead of its launcher (a flak rocket leaves its gun slowly), and none under Reduce Flashing. The sprite pools (tracers, tips, muzzle and impact flashes, gun smoke) are `StandardMaterial3D` MultiMeshes. While the volumetric slab stands, each wears a `ShaderMaterial` twin of that material at `Effects/EmitterRenderer.cs`'s `DrawPriority`, its alpha dimmed by `csky_pc_veil_at` as a puffer's is; with no slab it wears its own again.

## src/Flight/Weapons/ProjectileFlyoutAnim.cs
The `FLYOUT` `MODEL_ANIMATION` half of `ProjectilePool`, a partial-class file. Every ordnance round
runs its own `AnimInstance` of the weapon's def (`he_rocket`, `sonic`, `torpedo_trail`) on the real
sequence interpreter with the pool standing in as the `ISequenceHost`: `StartFlyoutAnim` poses
`RESET_STATE` and fires the t=0 events inside `Spawn`, and `AdvanceFlyoutAnim` runs the instance
each sim step once the round has moved. `Dispatch` covers the kinds these defs author (node
visibility and scale, from-to tweens, opacity fades through `OpacityWriter`, spins, puffer trails, sounds, sequence and animation calls)
and logs anything else once. The trail puffers, the sonic's body roll and the torpedo's launch look
all come off this instance; `PoseAtResetState` gives every `BuildFlyoutBody` and `BuildPylonBody` body the reset pose. Decode: [../org/ordnanceTypes.md](../org/ordnanceTypes.md).

## src/Flight/Hud/WarningShotCue.cs
The incoming-fire shield's shipped accumulator (player.json `warning_shot_max` / `_dissipation` /
`_interval`), lifted out of `FlightController` so it unit-tests without a live node. `Absorbs` is the
decoded flag a fresh airframe starts SET: while it stands, a gun round on the pilot's own aeroplane
has its damage discarded and rings `bullet_warning_sg` instead of the ricochet. `Tick` ages the
shipped interval and answers with the hit count the interval closed with, charging the accumulator
by the interval's own elapsed length and dropping the shield at the max, or draining and re-arming
on a quiet one. That answer also drives `CanopyHoleCue`, since the original runs both off this tick.
Decode: [../org/weaponFire.md](../org/weaponFire.md). Read `FlightController.cs` for the hit path.

## src/Flight/Hud/CanopyHoleCue.cs
The decoded cadence behind the canopy-glass cue, engine-free like `WarningShotCue`, whose tick hands
it the intervals. An interval that closed with at least one gun hit on the pilot's own aeroplane
opens one of the five `bullethole_anims` holes when the airframe's health fraction is under the
closed-hole share and the shipped 0.3 draw comes up. A hole opens once per sortie, and `Reset` is
what the `reset_bulletholes` spawn anim does to the ledger. `WindowHitSound` is the group the opened
hole's def sounds, and `ForceOpen` is `--canopy-holes=`'s way into the same ledger, past the gate and
the draw. `FlightController.OpenCanopyHole` runs the def an opened number names.
Decode: [../org/weaponFire.md](../org/weaponFire.md). Read `FlightAudio.cs` for what it plays.

## src/Flight/Ai/AiNetFollower.cs
Walks an `AiNet` patrol graph as a waypoint stream, aircraft-agnostic on purpose: positions in and a
target node out, with `AiPilot.Patrol` and `ZeppelinMotion` its two consumers. Given the vehicle's
nose it is the decoded walk, seating on the nearest node and flying the far end of the edge whose leg
best lines up with that nose, then repeating that pick at every arrival with the edge just flown
excluded, which is what makes a group sharing one net fly in formation. Arrival is measured along the
leg rather than as a capture sphere. It holds the live stop points and dead-end hold (`ObservesStopPoints`).
`Seat` seats a spawn at once, `Reseat` drops the seat for a zone exit, and `Carry` is an activation's trailer move.
Decode: [../org/aiPilot.md](../org/aiPilot.md). Read `AiPilot.cs` next.

## src/Flight/Modes/DangerZoneRibbon.cs
The decoded danger-zone run ([../org/aiPilot.md](../org/aiPilot.md) "The danger-zone run"),
engine-free: `DangerZoneRibbon` is one `dzpathN` route as the original builds it, the polygon's
vertices joined by cubics parameterised in metres plus the lane table (`NearestTo` finds the cursor
abeam a point, `WithLeadIn` adds a stunt race bot's straight before an entry, and `ForEntry` builds a course entry's remake-only line, `IsCourseEntry`, with its `Opening`, moved by its gate's live `Drift`, its exit turned off its lead-in's way where the fit turned it); `DangerZoneRun`
is a pilot's cursor on it, entered from the nearer end, walking the segments either way and `Done`
past the exit; `DangerZoneRail` is the state-5 integrator that writes the pose off the ribbon in
place of the flight model, closing the residual offset, banking into the bend and settling on cruise. On a `KnifeEdge` ribbon, a remake-only course line or a bridge onto one, it holds the wings upright instead (`KnifeFrame`). Every decoded constant is read out of the image and named at its declaration. Pinned by
`DangerZoneRibbonTests`. Read `DangerZoneRibbons.cs` for the set a mission carries.

## src/Flight/Modes/DangerZoneRibbons.cs
A mission's ribbon set read straight off the chapter gamez, independent of `--debug-dzpaths`: every
`dzpathN` node's route polygon by the route-versus-gate-pair material rule
([../formats/missions.md](../formats/missions.md)), never by polygon index, its children as lanes,
the node's own flag word as the zone difficulty, and `dzones.zrd`'s `disable` list as the inactive
flag. `ByIndex` serves a numbered net tag, `NearestEnd` the negative one, and `ProximityPick` the daredevil roll's own walk, the active, free-lane and difficulty admission and then the end inside 500 m whose ribbon leads away best.
One instance per session, shared through `AiPilot.DangerZones`, because lanes are occupancy-counted across pilots; `CampaignDirector.Attach` builds it and hands it to every roster pilot. The authoring projection shares its numeric-index and route-polygon rules. Read `DangerZoneRibbon.cs` for one route's geometry.

## src/Flight/Modes/DangerZonePhotograph.cs
The Danger Zone camera's eye, one per human pilot, the `PaneRequest` `StuntCapture` and
`Session/CampaignSnapshot` are handed. `Pose` is the decoded pose, engine-free: 2.5 `camparam`
`dist` ahead on the nose's level heading, a world-axis scatter of 0.15, 0.25 and 0.15 `dist`, and a
roll-free look back at the aircraft. The node is a `SubViewport` on the pane's world that poses its
camera in `_Process` after the controller's, at the external FOV with no HUD, draws a first-person
pilot's airframe through `PhotoMask` (`Display.SplitScreen.OutsideCullMask` less the headset's layers and the world flare's band), arms the fill light (`csky_photo_eye`) on its pilot's
instances, renders once, and disarms and reads back on the frame after that draw was issued. Decode:
[../formats/campaign-screens.md](../formats/campaign-screens.md), "The danger-zone slot".

## src/Flight/Airframe/ZeppelinBroadside.cs
The pure zeppelin broadside law, engine-free: the decoded 90 degree arc against the moving hull's
lateral axis, where side alternation is geometric and the opposite cones never both bear; the
per-cannon stowed, deploy, ready and fire machine, whose `Step` emits the deploy, retract and ready
lists on durations taken from the authored anim defs, with its own re-fire timer (`FireDelaySeconds`, the record's, which a career base defence shortens by its gun deck); `TryAim`, which
consumes `AimAssist.TryIntercept`; `PickGasbag` and `FirstLiveTarget`, the decoded candidate walk in
authored order with no team or hostility read; and `CannonsEngaged`, the decoded byte the mission
script writes, while clear of which nothing deploys. `Session/World/ZeppelinRuntime.Cannons.cs` wires it.
Chain: [../formats/mission-entities.md](../formats/mission-entities.md).

## src/Flight/Airframe/ZeppelinDamage.cs
The pure zeppelin kill arithmetic, engine-free: `Survivors` and `IsDead` over the record's `healthy`
list, counted literally entry by entry because a shipped chapter names one gasbag twice; the
`AliveEngines` recount; `MayDamageGasbag`, the gasbag-only routing gate; and `CrossedStages` over the
record's stage list, where every crossed threshold fires once. The zone pools live in
`DestructibleRegistry` and `Session/ZeppelinRuntime` supplies the aliveness views. Pinned by
`ZeppelinDamageTests` and the `zeppelin-damage` suite. Read `ZeppelinMotion.cs` next.

## src/Flight/Airframe/ZeppelinMotion.cs
The kinematic zeppelin motion law: flies a `ZeppelinDef` along its net through `AiNetFollower`,
forward-only along the facing, speed by `max_accel` toward `max_speed`, and yaw and pitch through the
decoded per-axis steer law, whose commanded rate eases inside 25 degrees of error and whose angle
advances scaled by the speed fraction the hull is making, so a stopped hull cannot turn. No per-step
pitch band (the record's pair is degrees compared against radians). `Lift` raises its net's nodes
(the career's height rule). Stop points: throttle cut inside the hold distance, then pose decayed
onto the node and the leg's bearing; a seated follower station-keeps. `Follow` takes a replicated
hull's pose. Steering: [../formats/mission-entities.md](../formats/mission-entities.md). Read `ZeppelinReplica.cs` next.

## src/Flight/Airframe/ZeppelinReplica.cs
A network guest's zeppelin, the original's receiver law: each host sample sets a target position,
speed and facing, the target is dead-reckoned along the facing between samples, and the hull closes
on both by `e^(-2 dt)` per step (`ChaseRatePerS`). A sample older than the newest by its per-zeppelin
sequence is dropped; `Reseat` moves the drawn pose when a scripted motion hands the hull back. On a
straight leg the hull trails the target by the speed over the chase rate. Pinned by
`ZeppelinReplicaTests` and the `net-zeppelin-path` suite. Decode:
[../org/multiplayer-messages.md](../org/multiplayer-messages.md). Pure state, no `Node`.

## src/Flight/Ai/AiPilot.cs
The non-player `FlightModel` driver: standing orders in (heading, altitude, throttle, an optional
`Patrol` net follower, an optional `Gunner` whose live target is chased at the decoded lead offset,
an optional `Machine`, an optional `Escort` and a bot's `RearmOrder`), one `FlightInput` per sim step out, read by a
`FlightController` whose `Pilot` is set. A `Machine` is stepped first and picks this step's aim point
and parameter table; an `Escort` whose leader is in play takes the dispatch away from every mode but
stunned and avoid crash, which is the original's own wingman fork. `Stun` is the AI stun's entry,
leaving the throttle lever where it was so the aircraft coasts under power. Both danger-zone entries are here and share one `StartDangerZoneRun`: the reached net node's tag, and the decoded daredevil roll's proximity pick, which is offered only while a combat mode carries the machine's `Evading` flag. A standing rearm run disengages the gunner and replaces patrol in the dispatch. A standing `ObjectiveRun` (a Capture the Flag bot's flag) outranks pursuit and the rearm run with the gunner left engaged, only a stun, avoid crash, a live escort and a maneuver coming first. A `Tether` past its radius (a defender's) takes the quarry away as a rearm run does. `ResetForSpawn` is a seat pilot's one reset on a return: the gunner's quarry, the machine, the launcher, a stun, a rearm run and a danger-zone run are dropped, and the new placement's course and lever taken, while the orders a mission or launch set stay. A standing order added later clears there too. `TorpedoLeadSpeed` carries the bot-seat torpedo lead ([../org/aiPilot/aiWeapons.md](../org/aiPilot/aiWeapons.md)). `Intruder` is the aircraft the host found on the deepest predicted conflict, and `AvoidAim` swings the step's aim point away from it, a remake-only rule.
Pure and seeded, so a fixed-dt run is deterministic. Decode: [../org/aiPilot.md](../org/aiPilot.md).

## src/Flight/Ai/AiRearmOrder.cs
A bot's rearm standing order, engine-free. `Update`, called by `Session/World/RearmRuntime.cs` each
step, starts a run when `RocketsOut` reads every loaded pylon empty or the whole-vehicle health falls to
its TUNE threshold (the guns are not read), plans the bay's open side with the world line probe the seat path hands it (`OpenBearing`), and walks
the legs: the gate out on that side, the level final leg through the node, and clear of the base once
restored. `FlyTo` runs the same approach to a node another objective names, standing while it names one; such a flag run also refuses a bay closed past the node and raises its gate over hills.
`AiPilot` flies `Aim` on the cruise table while the run stands. Approach and the measured
bay: [../org/multiplayer-rearm.md](../org/multiplayer-rearm.md); units `AiRearmOrderTests.cs`, suite
`net-bot-rearm`.

## src/Flight/Ai/AiControlLaw.cs
The original's own AI steering law, documented in
[../org/aiControlLaw.md](../org/aiControlLaw.md); read that page before changing anything here. An
aim point, that point's velocity and one of four parameter tables read out of the image in, one
`FlightInput` out: a desired speed from the aim point's own speed plus range-weighted lead terms, an
intercept solve for the direction, bank-to-turn with the elevator joining once the bank command is
inside a deadband, a wings-level rule, a low-speed unload, and a per-axis scale and limit stage off
`PlaneStats`. The throttle lever has one path, the walk toward the desired speed; the original's
distance-gated open-loop branch is not ported. The aim-altitude band is clamped for every caller but one: the danger-zone approach opens it for its own solve and closes it again, as the original does. `roundLeadSpeed` carries the bot-seat torpedo lead ([../org/aiPilot/aiWeapons.md](../org/aiPilot/aiWeapons.md)). Engine-free and pure over its arguments.

## src/Flight/Ai/AiEscort.cs
The formation-escort law a netless `mode wingman` aircraft flies, which in the shipped data is the
campaign's `wingman_N` and `bswingman_N` roster blocks and nothing else. A leader snapshot and an optional target snapshot in, one station
point and that point's velocity out, over the engine's own five-state machine: close on the leader,
hold the body-frame station, fly a station on the target, and two re-join states nothing enters.
Every constant is decoded, and the separation push makes the hold a weave rather than a tight join.
The career's flight orders add two remake-only knobs: `FreeToEngage` (`Releases` hands a chase back
to `AiPilot`'s mode machine inside the break-off distance, horizontal only for a ground quarry) and
`LeashM`, that distance's override. Engine-free; the driver is `AiPilot.Escort`. Decode: [../org/aiPilot.md](../org/aiPilot.md) "The escort law".

## src/Flight/Ai/AiModeMachine.cs
The nine-mode AI state machine, owned by `AiPilot.Machine` and stepped from its `Next`: the mode list and
vocabulary are the engine's own debug-readout dispatch. It carries the three decoded cylinders as mutable fields: `AttackRange` is the decoded admission volume a picker is handed, `ReturnRange` is the chase leash, tested as a cylinder about `PursuitAnchor` (the pursuer's own pose where the promotion began) and the only geometry that ends a pursuit, and `ActivationRange` is the engine's simulation gate, which nothing in the machine reads.
Decoded and wired are the promotion into pursue on whatever quarry the selection hands over, paced by one dwell stamp (`AttackDwellS`/`NotPursuitDwellS`, 20/15 s for a non-vehicle quarry) that refuses a promotion while it stands, ends a chase when it passes and is lifted for the assigned target (a remake-only `IsBotSeat`, set each step by `FlightController`, holds the non-vehicle dwell while the quarry lies beyond `Loadout.WingmanMaxRangeM`; a remake-only `LeashedToLeader`, set by `AiPilot` while a freed escort leashes the pilot to its leader, does the same and skips the `ReturnRange` cylinder), the steady-hand roll a hit provokes as a power law over the bite it takes of
the pre-hit pools, looping on the leftover (`RollLogged` reports every hit reaching the pilot, rolls taken
and skipped alike, so its line count is the hit count), the `Evading` flag a failed test sets and the
weighted library draw it enters under the natural-touch, injector and predicted-end altitude culls (that last one vetoing a program whose predicted end falls under the floor and sweeping the predicted path below the ceiling, from the position and attitude `Update` was last handed), chaining a fresh maneuver until
the pursuer's nose falls off, the sixth-sense roll and its stun, the `Stun` entry, the rubber-band `lay off` `--no-assist` disables, `avoid crash`'s bands, and `RollDaredevil` with the 5 s stamp every refusal re-arms, which is the danger-zone look's own roll. `Reset` puts a respawned pilot's machine back to a fresh one's patrol with no wait, keeping its clock and maneuver history. Engine-free, inventions marked where declared.
Decode: [../org/aiPilot.md](../org/aiPilot.md), [../org/aiControlLaw.md](../org/aiControlLaw.md).

## src/Flight/Ai/ManeuverExecutor.cs
Plays one library maneuver's timed step program as `FlightInput` values: `Next(model, dt)` each sim step
until `Done`, consumed the way `AiPilot` is, with the state machine holding one per `evasive maneuver` run
and switching back to its own law on `Done`. Steps are target attitudes in degrees rather than stick
deflections or rates, composed onto the entry frame, which is the level entry-heading frame normally and
the full entry attitude for a `relative` maneuver; a positive-duration step is held for its time and a
zero-duration step advances when the attitude is captured. `PredictedPath` composes those same steps onto
that same frame without flying them, one decoded step reach each, which is the estimate the selection-time
altitude veto reads. Pure and engine-free, deterministic on a fixed dt (`ManeuverExecutorTests`).

## src/Flight/Ai/AiGunner.cs
The AI's forward-gun gunnery: per sim tick `AiWeaponsDrive` hands it the fire geometry (`Solve`), it
answers with the trigger (`WantsFire`) and the intercept, and each round leaves along `ShotDirection(muzzlePos)`, the
line from that barrel to the intercept point so wing guns converge, perturbed inside the dead-eye cone by one seeded
draw per shot. Gates in the engine's order: the quick-draw cone off the target's nose-tail axis, the separation inside
the slot's authored engagement window, then the airframe's traverse clamp on the lead with the residual the clamp
leaves gated in turn, so the employable cone is the traverse limit plus that gate. It also carries the standing target:
`TakeTarget` stamps the engine's 20 s `TargetHoldSeconds` and keeps the rank the host re-scores while the hold stands, `OrderTarget` writes a bot objective's target with no rank so the hold keeps it, and `IsPrimaryTarget` says whether a target is the roster's assigned `PrimaryTargetName`. `PlayersPreferred` is the pilot's own switch for the ranking's player weight: on for every campaign, Instant Action and `--ai=` pilot, off for a bot seat's, since a Dogfight ranks every pilot alike. `Disengaged`, set by the pilot each step while a rearm run stands, holds acquisition off.
Engine-free; the live half is the `ai-gunnery` suite. Decode: [../org/aiPilot/aiWeapons.md](../org/aiPilot/aiWeapons.md).

## src/Flight/Weapons/SurfaceGunMount.cs
The gun mount a `mode ship` hull carries, pure and frame-local
([../org/aiPilot/aiWeapons.md](../org/aiPilot/aiWeapons.md) "A `mode ship` vehicle's mount"): the
animated branch of the per-mount aim update, which a boat and a truck take and no aeroplane does.
`Guard` pins the desired elevation into the band while preserving azimuth and unit length, and never
touches yaw. `Slew` closes a fixed FRACTION of the remaining angle per step, over the engine's own
lerp/slerp/opposed three-way, snapping whole once a step covers the turn. `AimQuality` is measured
against the RAW lead, so the guard's give-away is charged to the shot the way an aeroplane's
traverse clamp is. Pinned by `SurfaceGunMountTests`; not the aeroplane's mount.

## src/Flight/Ai/AiRocketeer.cs
The AI's ordnance employment, the gun path's twin: per sim tick `AiWeaponsDrive` ages the
vehicle-wide lockout and hands over the fire geometry (`Solve`), which answers with the trigger, the
hardpoint it chose and the direction the round leaves along, the clamped mount aim rather than the
raw lead. Gates in the engine's order: the quick-draw cone aborting the whole pass, then per pylon
the armed check, the two-way `DAMAGES_ZEPPELIN` match, the squared engagement band and the traverse
clamp's residual against an aim-quality cosine tighter than the gun's. The lead is solved per pylon
in the frame that round flies in, and each unlocked pass leaves a verdict behind, keyed without its
numbers so a host logs a gate change. `Reset` clears both lockouts for a respawned pilot's fresh airframe. A bot seat's launcher takes `UseWingmanRule` (1 to 900 m and 20 s over every pylon's own numbers) and `FiresOnFailedRoll` (the original's `Network` override), and its `IsBotSeat`, set each step by `FlightController`, holds a `DAMAGES_ZEPPELIN` launch until the predicted intercept path lies within `ReachFraction` of the round's `RANGE` (`RocketPylonView.RoundRangeM`, a remake-only rule); every other AI keeps the roll and the decoded gates. `RefireScale` shortens every lockout it stamps, the career's Use rockets order. Engine-free. Decode: [aiWeapons.md](../org/aiPilot/aiWeapons.md).

## src/Flight/Ai/AiWeaponsDrive.cs
One AI aircraft's weapons tick, run on the sim step before the fire step reads the triggers. The
gunner keeps or re-acquires its standing target through `GunnerAcquisition` and solves the selected
gun group's lead off the sim pose; the rocketeer then walks the pylons against that same target and
names the pylon `FireControl` selects. Only Pursue shoots, for both classes. It owns the pylon walk's
list and the per-shooter breadcrumbs and holds no node: `FlightController` hands it one
`AiWeaponsShooter` per tick. Read `AiGunner.cs` and `AiRocketeer.cs` next.

## src/Flight/Ai/AiVoiceDispatcher.cs
The combat-voice trigger dispatch, engine-free
([../formats/combat-voice.md](../formats/combat-voice.md)): events in, speaker, clip and outcome
decisions out, over the talker roll, the hardcoded halving on the bearing ids, the broadcast speaker
election where a failed roll passes to the next candidate, the damage tiers taken most-severe-first,
the death cries with force (their `Bail`/`NoBail` family is the down's own `bailed` fact, never rolled here), and the computed bearing and taunt trigger ids. Availability comes from the injected
resolver rather than from def presence, and the "already talking" test from the `IsTalking` hook the
session answers off the radio channel. A broadcast elects by the team the `LiveTeam` hook says each speaker flies for now, so a plane that changes team mid-flight speaks only for its new side. Pinned by `AiVoiceDispatcherTests` and the `ai-voice` suite.

## src/Flight/Ai/AiTargetRanking.cs
The decoded target-ranking formula ([../org/aiPilot.md](../org/aiPilot.md) "Target acquisition"): a
rank built from a weight, the distance and the bias terms, and MINIMISED, with the player carrying
a lower base weight than everyone else (unless the shooter passes `playersPreferred` false, which weighs a player as any other), a wingman a higher one, a gasbag a lower one, ±0.2 terms for
ahead/behind on a half-metre deadband, altitude sign and closing, and an effectively infinite rank
beyond the scorer's own ATTACK radius, the volume both decoded scorers admit on (the activation volume is the engine's awake test alone and reaches admission nowhere). `AiScorer` names the engine's two implementations and is required
because the wrong one is silent: `Other` drops those three geometry terms. Snapshots in, index and
score out, engine-free. `SelectBest` prefers the best candidate no ally holds; `ObjectiveBiasFor` matches `rating_biases` patterns, first match wins, saturating at always-target and at exclusion; a candidate's `ClassBias` carries the def's `target_bias`/`struct_bias` in raw rank units beside the objective bias, both negative and so both attracting. `KeepsStandingTarget` is the decoded hold's own per-tick test, a standing target kept while it still scores valid. `AircraftFirst`, the launch-scoped switch behind `--ai-targeting=`, is CSVM's departure: while any aircraft ranks, every structure-class candidate is withdrawn except one whose `rating_biases` term attracts (`WithdrawnByAircraftFirst`), so a picker fights a structure only with no aeroplane in reach, and the same withdrawal runs inside the hold so an aeroplane coming into reach takes an ally off a building at once. A gunner opts out of it alone through `AiGunner.StructuresWithAircraft`, off by default and set only on a career ground defence's raiders (`CareerDirector`), so they keep a site's buildings ranked with the gang in reach; every campaign, Instant Action and multiplayer picker reads the switch unchanged.

## src/Flight/Ai/GunnerAcquisition.cs
One AI aircraft's target acquisition, stepped from the sim step before the guns: the decoded hold
that re-scores a standing target until it fails or expires, then the sweep over the whole
VehicleList, the turrets, the structures and the `TARGETABLE` rounds, each carrying its own class
bias, handed with the machine's ATTACK radius, the gunner's `PlayersPreferred` and the aircraft-first switch less the gunner's `StructuresWithAircraft` (the hold's withdrawal reads the same) to `AiTargetRanking.SelectBest`. A gasbag is admitted only past the
ordnance gate. `AcquiringShooter` is the shooter's view the host answers once per tick; `Step`
leaves the pick on `AiGunner.Target`, or drops it for a `Disengaged` gunner, and `RankedSources`/`ScannedStructureCount` expose the last
sweep. `ReadyGasbagPylon` names the pylon that gate passes. `FlightController` owns one as `Acquisition`. Decode: [../org/aiPilot.md](../org/aiPilot.md).

## src/Flight/Ai/ZvzBotObjective.cs
A Zeppelin vs Zeppelin bot's target, a remake-only rule decided each step and engine-free: an enemy
shooting at the bot's own hull, then an enemy on its tail inside its attack radius
(`AiModeMachine.IsPursuedBy`), then the other hull. A bot carrying a torpedo stays on the nearest
live gas bag; otherwise its guns take broadside cannons, then turrets, then engines. `HullPart` and
`EnemyPilot` are the snapshots it reads. `Session/World/ZeppelinVersusRuntime.cs` feeds it on the
host and writes the pick onto `AiGunner.Target`; the career's raiders (`Opposition.StepRaiders`) pass
`pressTorpedo`, which puts a ready torpedo's gas bag ahead of both enemy rules. Read `ZvzBotObjectiveTests.cs`.

## src/Flight/Ai/DeathmatchBotObjective.cs
Where a Deathmatch bot with no target flies, a remake-only rule decided each step and engine-free:
the nearest live hostile aircraft at any range, so a bot started past its attack radius is not left
on its spawn course. `RivalPlane` is the seat snapshot it reads. `Session/World/VersusDirector.cs`
feeds it and writes the heading and altitude orders; the gunner's own sweep takes the aircraft once
it is in reach. Read `DeathmatchBotObjectiveTests.cs`.

## src/Flight/Ai/CtfBotObjective.cs
A Capture the Flag bot's order, a remake-only rule decided each step and engine-free: a carrier
flies home, then a bot chases an enemy carrying its team's flag. On a team of three or more, the bot
nearest its own flag then defends it, tethered there; any other flies for a floating flag of either
team, or attacks the enemy flag at its base. `CtfPilot` is the seat snapshot it reads, `CtfBotOrder` the answer, whose straight roles
fly `AiPilot.ObjectiveRun`. `Session/World/FlagRuntime.cs` feeds it on the host. Rule and limits:
[../org/multiplayer-ctf.md](../org/multiplayer-ctf.md); read `CtfBotObjectiveTests.cs`.

## src/Flight/Ai/StuntBotObjective.cs
One stunt race bot's way round the course, a remake-only rule kept per bot and engine-free: the
nearest open zone first, a steer onto the bot's own line into its nearer ribbon end (`Approach`,
drawn by `Spread`), and in the approach cone the zone handed to `AiPilot.FlyDangerZone`, the campaign racers' approach and rail. Where the rail misses the gates
(`RailClears`) the route gains a straight lead-in (`LeadInFor`), refused where the world blocks
it; `RunsFrom` decides every zone end once for the session's bots. On a course it takes the next
entry alone, one way, its line taking no row, and may join the line at once (`StuntBotStart.Join`). Every bot
flies a full `CruiseThrottle` and rails at its plane's top speed, slowing for bends at its plane's turn (`RailPaceFor`); its tier sets the odds of a fluff. `Session/World/StuntRaceBots.cs` feeds it. Rule and values:
[../org/aiPilot.md](../org/aiPilot.md) "Stunt race bots"; read `StuntBotObjectiveTests.cs`.

## src/Flight/Ai/StuntBotFlyer.cs
A stunt race bot's hands on the stick between gates (#322 prototype, engine-free): a proportional
bank-and-pull law toward a look-ahead point on the objective's bridge, flown on the flight model, the
lever idling inside the turn circle or above the corner speed of the bend after. An optional racer
bubble swings the aim wide through `AiPilot.AvoidAim`. `AiPilot.Hands` carries its stick;
`Session/World/StuntRaceBots.cs` hands the bot back to the rail 250 m short of the opening.

## src/Flight/Ai/PursuitQuarry.cs
The flight law's snapshot of `AiGunner.Target` for one step, whatever its class: position, velocity,
the nose axis of an aircraft or zero for a turret or structure, the aircraft-only facts the merge
rule, the lay-off assist and the sixth-sense trigger read, and the vehicle and assigned-target facts
the pursuit dwell reads. `Of` is the one place a standing target
becomes this shape, so a pilot pursues a zeppelin engine through the same arm it pursues a fighter,
which is the original's `Target` vtable read ([../org/aiPilot.md](../org/aiPilot.md) "What pursue
does with a non-vehicle target").

## src/Flight/Weapons/IncomingFire.cs
`--incoming[=metres[,wep_id]]`, the incoming-fire test rig: a phantom shooter on each player's six,
firing the target's own gun or a named weapon into the shared pool under a shooter identity no
player holds. It exists so the shield and both of its cues are reachable deterministically, since an
AI gunner has to find its shot and a splitscreen pilot needs a second human. It aims along the
target's own nose, so the round overtakes on a parallel track and lands with no lead maths; the
metres argument offsets that track sideways, alternating sides, and a wide one is the rig's own
able-to-fail control. Read `WarningShotCue.cs` for what the rounds meet.

## src/Flight/Airframe/PhysicsConstants.cs
`PhysicsConstants.NomGravity`, the single player.json `nom_gravity` value shared by
`PlaneStats.Gravity`'s default and `ProjectilePool.WorldGravity` so the two cannot drift apart.

## src/Flight/Airframe/PlaneStats.cs
Typed per-plane stats ([../formats/vehicle.md](../formats/vehicle.md)), the one reader every flight
consumer takes its numbers from: vehicle.json `dynamics` resolved through the `kind_of` def chain,
the def's `turrets` block as `TurretMount`s, engines.json stock engine power, and player.json's
globals, which are the flight constants plus the tuning the cue, aim-assist, head-look and damage
paths read. It also carries the `crash` block's restitution ceiling, the engine sound defs and their
curves, `destroyable_parts` as `DestroyablePart` records with the def-level injure anims, and the
`collision` probe list, and `AiTargetBias`/`AiStructBias`, the def's two acquisition rank terms, and `AiAttackDwell`/`AiNotPursuitDwell`, the pursuit timers, and `SpinPropsAnim`/`StopPropsAnim`, the propeller pair, all read off the chain the vehicle spawns as. `Load` resolves down the player chain, `LoadForAi` takes only the damage model off the AI chain, and the `With*` family layers roster, difficulty and hangar overrides on. `OverrideDefField` sets one def field by its vehicle.json name, the hook a plane mod's literal overrides go through, and `TakeEngineSounds` takes another load's engine-slot defs, a plane mod's `sound`. `RemoteEngineZones` is the airframe's `r*` remote-player def's engine zones.

## src/Flight/Airframe/PlaneRoster.cs
Static display-name lookups: `PlaneDisplayName(stats)` and `Humanize(s)`. A plane's display name is
the def's AUTHORED `title` (`PlaneStats.AiTitle`, "Medusa Kestrel") where something has resolved it
through the string table, and the def-name derivation ("Bloodhawk") otherwise, which is what a
player load and a bare rig get. Which plane each human flies reads the launch spec, so it is
`Session/Roster/HumanFieldPlanes.cs`, a family above.

## src/Flight/Modes/SpawnPoints.cs
Reads the flight spawn from a mission's OWN zrdr, a different archive than the shared `--zrdr`, in
three schemas: `LoadIa` for the instant-action `spawn_points` per scenario, which only some folders
carry and the original picks one of at random per launch, `LoadNetFreeForAll` for a multiplayer
mission's `net.zrd` free-for-all block (`LoadNetTable` the whole table, `TeamBlocks` each team seat's opening and block), and `LoadPlayerInit` for the story objectives' `PLAYER_INIT`. The first
two yield `SpawnPoint(Position, HeadingDeg)`, the third a whole `PlayerStart`. A spawn's `Forward`
is the nose axis its heading yaws to, so every placement reads one look-at point rather than
restating the conversion. Schema: [../formats/spawns.md](../formats/spawns.md) and
[../formats/net-spawns.md](../formats/net-spawns.md).

## src/Flight/Weapons/MissionTargets.cs
A mission's `targets.json` as one table: target key to its objective display keys
(`description`, `category_label`, `help_label`, resolved through `Messages`) plus the valueless
`objective`/`other_target` marker flags the mission starts with. A bare node name keys itself and
a nested `[parent, child]` entry keys `parent/child`, the same spelling `ObjectiveTarget` gives
the script's directives, so the two tables meet on one string. `Load(mission, chapter)` walks the
original's reader search path, and `ByNode` exposes the whole table for a consumer that wants the
starting flags rather than one key's labels. `Objectives(keys)` is a table built in code, every key
flagged, for a stage that ships none. Schema: [../formats/missions.md](../formats/missions.md).

## src/Flight/Weapons/ObjectiveTarget.cs
One argument of a target directive (`ADD_`/`REMOVE_OBJECTIVE_TARGET`, `ADD_`/`REMOVE_OTHER_TARGET`,
`SET_HELP_LABEL`): a bare node name, or an authored `[parent, child]` path that is ONE target.
`Key` joins the path with `/` and is the identity every objective store and every site is keyed
by; `Node` is the last segment, what `targets.zrd` is looked up by. The script that reads it is
`Session/Objectives/ObjectiveScript.cs`. Format: [../formats/objectives.md](../formats/objectives.md).

## src/Flight/Weapons/ObjectiveSite.cs
One live objective site as the targeting path sees it: the flagged `ObjectiveTarget`, its resolved
name, the two label lines its marker prints, its position this frame, and which of the record's two
flags it stands on, plus `AlsoObjective`, Enhanced's second cycle for a match's rearm base. ONE instance per site for as long as the mission flags it, because a selection
is held by source identity. `TargetPool` labels it; `Session/Objectives/ObjectiveSites.cs` builds and refreshes
the set. A team mode's `SiteSide` labels it by side instead, and `CategoryFor`/`CategoryIdFor` answer
per reading pane through `AimAssist.Friendly`. The marker colour reads the `CategoryId`, never the
translated line. Decode: [../org/targeting.md](../org/targeting.md).

## src/Flight/Hud/MarkerDraw.cs
The world marker's drawing primitives, shared by `TargetHud` and `StuntRunHud`: the shadowed
reticle, the edge arrow with its tail stroke, and the centred text block with the pane-clamped
variant an off-screen marker needs. Owns the marker blue and the drop shadow, while colour and
scaled sizes stay with the caller, since each HUD scales through its own `HudMetrics.Scale`.
Where a marker goes is `EdgeMarker`'s, which is the module to read next; this is only what it
looks like. `Text`, and `TargetHud`'s box, tag and arrow, draw through the canvas item's own
`RenderingServer` calls rather than `CanvasItem.Draw*`, which refuse outside `_Draw`: the drawn
result is the same, and a suite (`course-hud`) can draw a HUD frame its single frame never redraws.

## src/Flight/Modes/StuntMission.cs
Stunt Flying's per-pilot run state: `Load` builds the ordered danger-zone list from a mission's
ia.json `dzones` (marker positions, gate polygons, strings through `MissionTargets` and `Messages`,
null where a mission authors none), `Update` requires both polygon-plane crossings in either order and records the gate a zone was left through,
`CollectTargets` offers the still-unflown zones to that pilot's own target pool as objectives,
`Elapsed` (from GO), `CompletedAt`, `CompletionOrder` and `InCompletionOrder` carry the clock and the splits, `RunStarted` (the clock's first tick), `RunReset` and `RunStopped` (`Stop`) feed a race, and `ReturnPose` is where a tapped respawn lands: on the zone's `dzpathN` ribbon abeam the exit of the zone cleared last, heading the way it was flown.
`ForAnotherPlayer()` clones an independent run so the archives parse once per session. Engine-free
apart from its logging. `ForCourse` builds the strict-order run over a `Course` (null for an empty sequence): one zone per sequence entry (`Gate n`), so every consumer above reads it unchanged, `Update` tests only entry `CompletedCount` through its `CourseAperture` at `GateMotion(pool index, SimSeconds())` (identity until wired; `SimSeconds` is `GameClock.Time`), the clock starts on the first entry, `CollectTargets` offers the next entry alone, each entry's `Route` is a line through its gate's opening the way it is flown (`EntryLeadInM` before, `EntryRunOutM` past, both remake-only, following `GateMotion` at `SimSeconds()`) for a race bot to ride, which `FitLines` lays clear of the world for that bot's own airframe, turned, tilted or knife-edge, `ReturnPose` is the last gate's centre on that line, and `AddPenalty` adds to a running clock with `PenaltyCount`. Each course step also tests every gate's `CourseElements` touch volumes, at the same motion, against a sphere of the `planeRadius` `Update` is passed (`FlightController` passes `AircraftBody.BoundRadius`): a per-gate bounding-sphere reject, then each element, debounced per element by an inside flag, so a touch counts on entering and again only after leaving. A touch calls `AddPenalty(TouchPenaltySeconds)` and raises `ElementTouched` with a `CourseTouch`, also before the first entry and on the finishing step, where no time is added. A finished run tests nothing; a Danger Zone run never tests touches. `PlanePosition` is where the last step had the plane, which `CourseVisuals`' wrong-side cross reads.
Read `TargetSelection` for how a pilot picks a zone, `StuntRunHud` for the rest of what a run draws, and `StuntScoreboard` for what it scores. Coverage of the course run: `CSVM.Tests/CourseRunTests.cs`.

## src/Flight/Modes/StartCircle.cs
A race's flying start, engine-free and remake-only. `Places` puts each seat on a level
circle of `RadiusM`, tangent to the course start with its centre to the left: seat 0 on the start
itself, the others evenly spaced behind it, so the field is apart at GO. Ground sampled round the
circle lifts it whole to `ClearanceM`. `SharedSpawnStarts` hands each seat its place as
`FlightStart.Opening`, and `FlightController.BeginStartCount(onCircle: true)` walks to it on a race
window's opening count only; every respawn still comes back to the course start.
Coverage: `CSVM.Tests/StartCircleTests.cs`.

## src/Flight/Modes/StartCount.cs
A run's start count, engine-free and one per seat: `Begin` takes the figures (`Rerun` is 3, 2, 1;
`Opening` puts READY first for a race window), `Advance` steps it on the sim dt and answers a beat
per figure and GO, and `Figure` is what the HUD draws, GO lingering for `GoSeconds`. `WalkPose` is
the kinematic walk the aircraft rides meanwhile, back along the spawn nose by the spawn speed times
the time left (or banked round a `StartCircle`), answering the spawn pose itself at GO. `StuntRunControl` owns and steps it, holding
the run clock until the step after GO; `StuntRunHud` draws the figure and `FlightAudio.OnStartCount`
sounds it. `CatchUp` moves a network guest's opening on to its host's.
Coverage: `CSVM.Tests/StartCountTests.cs`, suite `stunt-start-count`.

## src/Flight/Modes/StuntRunControl.cs
A stunt seat's run control, engine-free and one per seat. The respawn button splits by hold length
(`TapHoldButton`) into a `StuntRunCall`, a tap's return or a hold's rerun, answered by `StepCrashed`
(where the crash cam's timer also returns) and `StepLive`. It owns the seat's `StartCount`, begun,
cancelled and caught up through it: `StepClock` sets `Counting` and ticks the run clock unless the
count holds it, and `StepCount` answers the cue of a step that is the count's. `ArmReturn` and
`TakeReturn` hold a tap's pose, with the nitro charge `NoteClears` snapshotted at the zone's clear.
`FlightController` performs the answers (the respawn, the walk, the cue). Coverage:
`CSVM.Tests/StuntRunControlTests.cs`, suites `stunt-start-count` and `stunt-return-nitro`.

## src/Flight/Modes/StuntSummary.cs
One finished stunt run's numbers for a split table: the run, its total, the stored best it is
compared against and whether it set a new one. `Lines` flattens the table to text, one line per
zone in the order flown, then the total (`TotalLine`, opening with `TotalLabel` and, on a course
run, ending with its penalty count) and the best comparison, so the
Instant Action wrap-up can carry it past the session. The boards draw the same table through
`UI/Screens/StuntSplits.cs`.

## src/Flight/Hud/HudMetrics.cs
The one place the flight HUD decides how big it draws: `Scale(control, reference = 1440)` is
window height over the reference, damped by `PaneFactor`, the square root of pane height over
window height, inside a splitscreen pane. `hud.statusTextScale` and `hud.markerTextScale` multiply
only their matching flight-HUD text within a clamp, leaving arrows and layout at the base scale; `SpyglassScale`, the player's Spyglass Size (`Utils/SpyglassScaleSetting.cs`), clamped to 1..2, multiplies the spyglass disc alone, and `BracketScale`, the player's Bracket Size (`Utils/BracketScaleSetting.cs`), clamped the same, the on-screen bracket box alone.
`ReadingBox`: a full-screen view's box is the reference 16:9 at full height, centred; a splitscreen
pane is its own box. `ColumnOutdent` gives a narrower pane's columns all but a minimal border back.
`WindowSize` is the window these measure against: the stereo HUD panel's surface
(`XrHudPanel.cs`) for a HUD drawn on it, else the root window.

## src/Flight/Hud/HudFont.cs
The game's own HUD bitmap font, rebuilt from the `rimage` records `5pointhud` and the brighter
`5pointhudbrite` highlight variant (`GameData.Rimage`): a proportional five-pixel font covering printable ASCII.
`Load` returns null with one log line where the atlas is absent, and `Draw`/`Measure` render onto
any caller's canvas at a scale `HudMetrics` supplies. Layout and colours:
[../formats/hud.md](../formats/hud.md); `HudFontTest` is the overlay that proves the renderer.

## src/Flight/Hud/HudFontTest.cs
The `--hud-font-test` verification overlay for `HudFont`: a known string drawn in the normal and
highlight variants near the top left of each player's pane, sized through `HudMetrics` so a single
view and a splitscreen pane can be screenshot and compared. A thin rule under each line marks
`HudFont.Measure`'s reported width, which is what confirms the metric agrees with the glyphs
actually drawn. Not part of the flight HUD; it is added only when the flag is set.

## src/Flight/Hud/ImpactReticle.cs
The gun aiming reticle: a viewport-filling `Control` drawing the game's own `impact_point.png`
pipper at a world impact point `FlightController` feeds it each frame, projected through
`Camera3D.UnprojectPosition` at draw time rather than cached. Fixed screen size scaled by
`HudMetrics`, one per player pane. What the pipper follows, and why it is deliberately not the
aim assist's line, is decoded in [../org/aim-assist.md](../org/aim-assist.md). In a stereo session
`XrMarkers.cs` draws it in the world instead (`MarksInWorld`).

## src/Flight/Hud/EdgeMarker.cs
The off-screen edge marker's placement rules, engine-free and pure: `Resolve(projected, behind,
paneSize, anchorInset)` answers on-screen against edge-clamped as a `Placement` (the whole-pane
test, the behind-the-camera mirror, the degenerate-direction fallback, the anchor's clamp to the
inset boundary and the `Tip`'s to the pane itself, which are the arrow's two ends), and `ClockHour`
is the bearing in hours. Owns `InsetFraction`, the original's 5 percent per pane axis; it and
`anchorInset` (the spyglass disc's half window) place the ANCHOR alone, never the on-screen test.
The camera stays with the callers, each keeping its own arrow, tag and label styling. `MarkerDraw`
draws what this places; coverage is `CSVM.Tests/EdgeMarkerTests.cs`.

## src/Flight/Camera/Spyglass.cs
The spyglass's decoded rules, engine-free and pure but for `MachineDefaultFor`. `RangeGate(fogRange, held)`
is the slant-range gate: `near + (far - near) * 0.8`, capped at `RangeCapM`, times `EngageFactor` while
nothing is held, so it engages nearer than it releases and cannot strobe at the boundary; a band whose
far is no further than its near takes the cap alone. `FovDeg(radius, distance)` is `2 * atan(1.1 R / d)`
clamped to 1.5 and 90 degrees. `Pose` stands the camera at the pilot's own aircraft looking at the
target, rolling with its attitude for an aircraft and level otherwise. Owns `RefWindow`, `RefRadius` and
`DefaultOn`; `DefaultOnFor` (remake-only) disarms it on an integrated GPU at 2+ panes, bar `--det`.
Decode: [../org/spyglass.md](../org/spyglass.md); coverage `CSVM.Tests/SpyglassTests.cs`.

## src/Flight/Camera/SpyglassView.cs
The spyglass picture: a square `SubViewport` rendering the SHARED world through a `Camera3D` of its
own, one per pane, hung on `TargetHud` inside that pane's viewport. `Aim` points it, sizes it to the
disc's drawn diameter, borrows the pane camera's clip planes and cull mask and starts it rendering;
`Idle` stops it. The inherited world keeps the target in play and the flown zone's fog. `DiscMask`
drops the pilot's own aeroplane's layer (`Display.SplitScreen.OwnAirframeLayer`, stamped by
`Session/HumanFlightAdapter`) and the world flare's band (`CullLayers.WorldFlareBand`); under Enhanced it trades the sun for `SpyglassSun.cs` and adds
`CullLayers.FlatSeaLayer`, so the disc shows the flat sea, not the wave ocean (`SceneBuilder.FlatSeaEye`). The sun's layer carries the near vegetation models too (`Mech3.VegetationModels.Layer`), so no disc draws them, and the marker makes the cards and C3's clumps draw whole there, as with 3D Scenery `off`. Under a headset (`Headset`) it also drops the headset's two layers. `Census` is the `--perf` spyglass line, read on the render thread. `TargetHud.DrawDisc` masks it round; a headset shows it through `Hud/XrSpyglassDisc.cs`.

## src/Flight/Camera/SpyglassSun.cs
The spyglass discs' own sun under Enhanced: a shadowless `DirectionalLight3D` on
`CullLayers.SpyglassSunLayer`, which only the disc cameras draw, while the world sun sits on
`SunLayer`, which they leave out (`Launch/EnhancedLook.ApplySun`). So the discs are lit as the panes
are and render no shadow pass. One per flight session, built and freed by `GameSession` on a live
switch; `Mirror` takes the sun's bearing, colour, energy and the rest of its light every frame, since
the zone apply (`Session/World/WeatherRig.cs`), the Shadow Quality level and a switch all write the sun.

## src/Flight/Modes/StuntRunHud.cs
The stunt run's own readouts, one per pane and sized through `HudMetrics.Scale`: the clock and
zones-cleared status line, in a race the live leaderboard on the line under it
(`StuntRace.LeaderboardLine`: the window clock or FINAL RUN, place, the leader's best, the gap),
the one-shot intro banner, the zone-cleared flash, the completion banner (in a race this run
against the pilot's best), and the start count's figure, large in the middle of the pane (`StartCount`). The status and leaderboard lines step aside while `StatusHiddenWhile` answers true, which `HumanFlightAdapter` sets to the seat's held scores. While the pane spectates a race, `WatchedRacer` names the racer watched on a third line (`WatchingLine`) and no banner, flash or count draws. It draws no marker: a danger zone is an objective on the pilot's own cycle and `TargetHud` marks it like
every other one. What it reports is `StuntMission`'s.
A course run (`Course` set) reads in course words: `StatusLine` is `CourseStatusLine`, `0:14.2    GATE 2/5    +6 s` (the entry to fly next, then the penalty time when there is any), there is no intro line (a course run's `IntroLine` is empty), the cleared flash `GATE 2  0:14.2  -0.4 / +1.1` (`ClearedFlash` over `FlashPieces`: the clock at the crossing, then `SegmentDelta`, this segment against the fastest it has been flown in any run, and `SplitDelta`, the clock against the stored best's split there, each tinted the penalty red on its own when `Behind`), the completion banner COURSE COMPLETE with its penalty time, and each `ElementTouched` with `TimeAdded` shows a `PenaltyFlash` ("+3 s", summed while it shows) on the line under the clock. `Scores` and `ScoreKey`, set by `HumanFlightAdapter`, open the store at each run's first entry, so a rerun compares against the bests as they stood when it began. Every crossing records its segment through `ScoreStore.RecordSegments`, so an abandoned run's segments count too. Danger Zone runs read as before. Coverage: `CSVM.Tests/CourseHudTests.cs`, suite `course-hud`.

## src/Flight/Modes/StuntCapture.cs
The Danger Zone camera: one photograph of the pilot's aircraft per `dzN` marker per stunt run,
latched once on the physics frame the plane first crosses inside `StuntMission.DzRadius` of the
marker centre, lingering or a later pass latching nothing; the run's completing frame is the last
tested, and a course run (`StuntMission.Course`) latches nothing. A latch counts the shot, fires the
`snd_dangerzone_camera` sting, raises `ShotLatched` and requests the pane. A worker writes the
landed frame as a PNG named by chapter, marker and run clock into `screenshots/stunts/` with the
thumbnail; `Settle` completes the record on the main thread and raises `ShotLanded`. The pixels come
from the caller's `PaneRequest` (`DangerZonePhotograph` live, the pane headless, a suite's own).

## src/Flight/Modes/FlagMatch.cs
Capture the Flag's rules, engine-free: one flag per lobby team with its home, held, at home or
floating. `Check` is a pilot's per-tick proximity ask with the 25 m reach and the two cooldowns,
`Decide` the host's first-asker-wins decision, `TakeAhead` a guest's take before the answer, `Apply`
the host's table on a guest, `Drop` a downed or ejecting carrier's flag and `Advance` its 15 s throw arc, and
`Points` what a flag brought home scores off the match's `MatchScores`. `BroughtHome` excludes a
`Scoreless` change (a rematch's reset, an overturned take ahead); the host's own-flag-home option
gates a capture. `Session/World/FlagRuntime.cs` runs it in a match. Read `CaptureTheFlagTests.cs` and
`docs/org/multiplayer-ctf.md`.

## src/Flight/Modes/FlagMarkers.cs
Capture the Flag's target labels, engine-free: `MarkerOf` maps the `ctf_n`, `cs_flag_n` and
`cs_flg_lightn` keys of the map's own `targets.zrd` to a flag's base, flag-at-base and flag-away
markers, `Side` gives each a `SiteSide` for the flag's state (the at-base one on while home, the
away one while held or floating), and `HolderTag` is the carrier's name line. Every line reads
"Your" or "Enemy" through `AimAssist.Friendly`. `FlagRuntime` feeds the site feed from it. Read
`TeamMarkerTests.cs` and `docs/org/multiplayer-ctf.md` "Markers".

## src/Flight/Modes/ZeppelinVersus.cs
Zeppelin vs Zeppelin's rules, engine-free: `Sides` takes the first two lobby teams in seat order,
hull 0 flying the first and hull 1 the second, and `SpawnBlocks` opens each side in the `net.zrd`
block round its own hull. `Counts` lets each gas bag score once, at its own death or its bound
cannon's, and `Points` is `score_gas_kill` to an enemy and `score_my_gas_kill` on the killer's
own hull. `RespawnPoint` is the return by the pilot's hull, `HullSide` labels a hull's marker by
side and `RearmSide` its rearm base's, and `BroadsideShooter` and `TurretShooter` are the shooter
ids a hull's rounds carry. `VersusMatch.EndOnHullLoss` ends the match on the hull loss, and
`Session/World/ZeppelinVersusRuntime.cs` runs it. Read `ZeppelinVersusTests.cs` and `docs/org/multiplayer-zvz.md`.

## src/Flight/Modes/RearmBases.cs
The multiplayer rearm's rules, engine-free: `RuleFor` serves any base in either Deathmatch and only
the pilot's own team's in Capture the Flag and Zeppelin vs Zeppelin, `NodeName` names base `n`'s
node, `IsMatchBaseNode` tells a Deathmatch or Capture the Flag base's key, and `ReadRadiusSquared` takes `player.zrd`'s `rearm_rad` squared or the executable's 625.
`Enters` is one seat's step, true on the step it comes within the radius of a base serving it and
latched until it is outside all of them; `NearestServing` is the base a bot's rearm run flies to. `Session/World/RearmRuntime.cs` runs it in a match and
`FlightController.Rearm` is the restore. Read `RearmBasesTests.cs` and
`docs/org/multiplayer-rearm.md`.

## src/Flight/Modes/ScoreStore.cs
Stunt best-time persistence: one JSON object in `user://stunt_scores.json`, with `GetBest` and
`RecordIfBest`, which never worsens a record and answers whether the run was a new best. `KeyFor` is
every recorder's key: `chapter/mission/plane`, or a course run's `course/<chapter>/<name>/<Course.Hash>/<plane>`,
a namespace no Danger Zone key shares, so old files load unchanged; the name in it makes a rename a
fresh board, as an edit is. A course entry adds `penalties` (`PenaltiesOf`, `GetPenalties`) and `splits`, the clock at each sequence entry (`SplitsOf`, `GetSplits`, null for an entry written before splits), and `segments`, the fastest each segment has been flown in any run under the key, finished or not (`SegmentsOf`, `GetSegments`, which reads the best's own segments for an entry with splits and no segments; `RecordSegments` keeps the faster of each). A write rereads the file first, so a store held across a session never writes back an older copy over another store's write; a reread that cannot open the file keeps the copy. A file that does not parse is moved to `stunt_scores.json.bad` through `AtomicFile.SetAside` and the store loads empty, so the next record never replaces the player's text (`stunt-scores-malformed`). A session's
store is `ForSession(spec.World.ScoresPath, spec.ScoresThrowaway)`: the `--scores=` file, an in-memory throwaway
when `SessionSpec.ScoresThrowaway` holds (`--det`, a scripted run, `--debug-scoreboard`), else the player's
own; internal overloads let a suite name the file, `stunt-scores-scripted` pins it. `CustomPlaneStore` is the same shape.

## src/Flight/Modes/Course.cs
One authored air race course, engine-free: the gate pool (`CourseGate`, a pylon gate, a balloon ring or a tower gate, world position,
heading and sizes, with `FlownWay` the way an entry crosses it), the `SequenceEntry` list naming pool gates by id with a
`GateDirection` (a gate may repeat), and the start point as a `SpawnPoint`. Chapter and name come from the file's path;
the name is the id everywhere (`--course=`, `--course-edit=`, the library, the score key), and the optional `title`, a
string, is what a player sees (`DisplayName`, the name where it is blank). The optional `planes` (`Planes`, null for all) bars the other airframes through `Limits` (`NetPlaneRules.CourseBarred`), and `Refuses` names a launch plane it bars. `Parse` reads a file or rejects it whole,
`ToJson` writes the same shape, `FromWire` is a network guest's `Parse` whose `Hash` must equal the one sent, `FromWord` its check of a lobby word (`WordFor` builds one, `FitsWire` says whether it can be sent), and `Hash`
digests pool, sequence and start but not the name, title, planes or ids; `ScoreStore.KeyFor` adds chapter and name for course
bests, so a retitle or a new plane list keeps them. Read `CourseLibrary` for where the files live.

## src/Flight/Modes/CourseAperture.cs
A course gate's scoring aperture, engine-free: a pylon or tower gate's rectangle between its course pylons or towers from the
ground to their tops, or a balloon ring's 32-gon of its diameter, vertical and facing the gate's
forward. `CrossedBy(from, to, direction, motion, out t)` counts a segment only when it travels the
way the sequence entry names; `StuntGate.CrossedBy`, which Danger Zones keep calling, counts either
side. The polygon lives in the gate's frame as a `StuntGate` and the segment is carried into it
through `Rest * motion`, `motion` being the gate's idle motion as a `Transform3D` in its own frame
(the identity at rest), so a bobbing ring scores where it is drawn without a per-step allocation.
The inscribed 32-gon falls short of the circle by under 0.5 % of the radius.

## src/Flight/Modes/CourseElements.cs
A course gate's touch volumes, engine-free, in the gate's frame so they move with its drawn motion.
Every size is `CourseGateShape`'s, the one the meshes read: a course pylon is its tapered cone from
`PylonBase` and a ring rim the `TubeRadius` tube about the `TubeCentreline` circle. None is a
collider, so a touch deals no crash damage. A tower gate has no elements: its towers, like a ring's
zeppelin, are `CourseVisuals`' world colliders. `CourseTouch` is
`StuntMission.ElementTouched`'s record (pool index, `CourseElement`, world contact point,
height up a course pylon, whether time was added); `TouchPenaltySeconds` is the 3 s Red Bull rule,
not game data. Coverage: `CSVM.Tests/CourseTouchTests.cs`.

## src/Flight/Modes/CourseLibrary.cs
The course files of a launch: `res://data/courses/<chapter>/<name>.json` shipped and `<dataRoot>/Courses/<chapter>/<name>.json`
in the game folder, which wins a name clash. `List` names a chapter's courses, `Load` parses the winning file, `Choices` lists what a lobby's Course box offers (`ShippedChoices` the shipped alone), and `Save`
writes one atomically into either root, refusing a chapter or name no file can carry (`.` and `..` among them).
`SaveIfAbsent` keeps a network host's course in the game folder only where neither root has a file of its name.
`DisplayName(chapter, name)` is the winning file's title for the menu, the boards
and the lab, the name where the file is missing, broken or untitled. `ForLaunch` reads no game folder under `--det`, as
no HD pack is read; a test or suite hands in OS paths (the launch context's `Courses`). `Launch/GameSession.cs` is its
engine reader, and the `course-launch` suite reads the shipped `C1/sample_out_and_back` and a game-folder file over it.

## src/Flight/Modes/CourseMotion.cs
A course gate's idle motion as a pure function of the gate and the sim time in seconds. `Rest` is the
gate's frame (heading yaw, local -Z forward, the flown plane at local z = 0); `Offset` is the motion
in that frame, a bob, a drift in the ring's plane and a roll about its axis for a balloon ring, the
identity for a pylon or tower gate; `Pose` is `Rest * Offset`. Each gate's phases hash from its id. The drawn
ring (`CourseVisuals`) and its scoring polygon both read it, so they cannot part. Read
`CourseMotionTests.cs`.

## src/Flight/Modes/CourseGateShape.cs
Every dimension a course gate is drawn with, engine-free and in the gate's frame: the course pylons'
bases (local x = ±width/2) and taper, a ring's tube (outside the diameter, the clear opening, as
deep as the zep ring model's rim), and a tower's base, shaft and cap as shares of the gate's width
and height (racegate.obj's, measured). The meshes read it, and a touch test against course pylons
and rims reads the same numbers. Read `CourseVisuals`.

## src/Flight/Modes/CourseVisuals.cs
Course gates to `CourseGateShape`'s sizes: banded course pylons, the zep ring model (`data/race_gate_models/zep_ring.py`),
chequered towers (`TowerMesh`). Towers and zeppelin are world-layer `StaticBody3D`s a plane crashes on; the lab's `Build(solid: false)` omits them.
`Build` makes one node per pool gate, in pool order, plus an optional start cone; `Pose(seconds)` stands each at `CourseMotion.Pose`, which `_Process` does on the session clock. One
shader text, lit and fogged as the faithful aircraft, with the course pylon ripple on `csky_time`. A course
pylon's own two materials draw its cut: its instance is the stump, clipped on `v_local` and sagged in
`ripple()`, and a hidden child on the same mesh the falling top. `Follow(run)` cuts on the run's
`ElementTouched` (course pylons only) and restores on `RunReset`; `FollowSeats` follows every local seat's run once the roster is built and sets `RegrowSeconds` from the racer count, and a remote seat's touch reaches `Cut` through `NetRaceLink`. Read `CoursePylonCut`.
`ShowCues` adds one pane's run cues (`RunCues`), the wrong-side `Cross` and the next-after `Highlight`, on the course shader; `WrongSide` is the cross's banded test. `ShowPaneCues` adds one set per `PlayerRig` pane, on its `VisualLayer`, following that pane's pilot's run.

## src/Flight/Modes/CoursePylonCut.cs
A cut course pylon's look as a pure function of its height, the cut, the falling top's reach and
the seconds since the cut: the stump's top and sag, the falling top's outward tip and drop, which
hides it as its foot reaches the ground, whole before the cut and from `RegrowSeconds` (3 s) on. With more than one racer the stump alone is whole at `SharedRegrowSeconds` (`RegrowFor`), the top keeping its solo fall. `Recut` keeps a
second cut within what has regrown, so nothing fallen falls twice. Ages are doubles from the sim
clock, so `csky_time`'s 3600 s wrap never reaches them. Every time and share is a look tuned at the
controls. Read `CoursePylonCutTests.cs`.

## src/Flight/Modes/StuntRace.cs
The time-attack race's bookkeeping, engine-free and fed by events, never by a controller:
`BeginOpening` and `Advance` drive the opening count, the window and the FINAL RUN stretch
(`FinalRunCap` past time up), and `RunStarted`, `ZoneCleared`, `RunFinished`, `RunReset` and
`RunAbandoned` carry each pilot's runs, a network host's entry points as much as `Follow`'s local
feed. A live respawn held in the open window (`RunReset`) puts the `Racer` `OnApproach`, in a run
until its clock starts, which may be after time up; outside the window it is an abandon. A `Racer`
keeps its best and furthest runs with splits by course index; `Standings()` ranks by best, then
most zones and time to them. `MayStartRun` gates reruns, `MayRespawn` respawns, `BestImproved` records bests and `RaceCompleted` raises the board. A network guest's race is `Replicate`d, fed by `TakeLine` and `TakeHostClock` and never ending of its own accord. `MarkLeft` keeps a pilot's record who left mid-race, ranked as it stood and named with `LeftSuffix`, counts nothing more for it and lets `Rerun` drop it from the next window; an ended race marks nobody. The boards' column words are `UI/Screens/RaceRows.cs`. Read `StuntRaceTests.cs` and `StuntRaceBoard`.

## src/Flight/Modes/MatchScores.cs
What each network match scoring event is worth, engine-free: the nine `score_*` keys of
`player.zrd`, `Read` from a parsed file or `Load`ed from the reader archive at session build, each
key the file does not author keeping the executable's `Fallback`. `VersusMatch` carries the set,
and `FlagMatch.Points` and `ZeppelinVersus.Points` read it. Read `MatchScoresTests.cs` and
`docs/org/multiplayer-scoring.md`.

## src/Flight/Modes/VersusMatch.cs
Dogfight deathmatch bookkeeping, engine-free: every pilot carries one signed score, the `Scores` kill value per kill to the shooter
and its suicide value per death with no killer to the pilot who died (`MatchScores`, read from `player.zrd`). `RegisterKill`/`RegisterDeath`
report those facts, `Advance(dt)` is the host-fed match clock (summed in double, so a guest reading it once a second sees whole seconds fall evenly), `MatchCompleted` fires once on a score reaching the target or
on the time-out (leader wins, equal top scores draw), `Standings()` ranks by score with ties sharing a rank and carries kills
and deaths for display, `Leader()` numbers the sole leader by the totals (a team, or a seat plus one, 0 on a tie), `Winner()` is the objective's winner or that leader, which the end message and the board's headline read (the status line reads `Leader()`), and `NameOf` words either number, and `Restart()` zeroes everything and re-arms completion. `ApplyScore` writes a seat's row as the host reports it,
so a guest mirrors the host's board. `Replicate()` hands the clock, both limits and the ending to that host too: `Advance` then moves
nothing and only `ApplyState` ends or re-arms a match. `OutOfLives` holds a spent pilot down, `Leave` marks a dropped one, fewer than two
pilots with lives end the match as `AllAlone` (reason 4), and `NextWatched` picks the seat a spent pilot watches. `AssignTeams` makes a team match: a teammate kill scores as a suicide, the target reads a team's total (`TeamScoreOf`, `TeamStandings`) and reason 4 asks for two teams. `AddScore` takes a mode's own points, a Capture the Flag flag brought home or a gas bag. `EndOnHullLoss` is Zeppelin vs Zeppelin's end, naming the `ObjectiveWinner` and adding to every other team's term (`TeamTermOf`), which `TeamTotalOf` shows and the Score limit never reads; `RegisterZeppelinKill` sets the term of the side whose hull downed a pilot. Read `VersusMatchTests.cs`, `TeamDeathmatchTests.cs`, `VersusStatusLine`, `VersusBoard` and `docs/org/multiplayer-scoring.md`.

## src/Flight/Modes/VersusSpawnRotation.cs
Where a Dogfight seat comes back, engine-free: it owns the per-seat spawn-list ledger the opening
spawn sets (one living seat per point) and picks a respawn among the roomiest entries against the
living field, weighing the killer at `KillerWeight` and drawing between everything within
`RoomyShare` of the best, so the point rotates and no seat can be camped. `For` returns null when
there is no list, `ForBlocks` keeps each seat of a team match inside its team's block of the whole table and measures room against the other teams alone, `Restart` reopens a round on the opening points, and the draw comes from a
caller-supplied `Random` so a pinned run replays. `Session/World/VersusDirector.cs` feeds it the live field; offline it hands the pick to the seat's rule as a `ReturnPlacement.Rotation`, and in a match only the host holds a rotation at all, its pick crossing the wire as a table entry.
Off-engine coverage: `CSVM.Tests/VersusSpawnRotationTests.cs`; the suites are `versus-spawn-rotation` and `net-spawn-rotation`.

## src/Flight/Modes/VersusStatusLine.cs
The per-pane match status line of every versus mode: remaining time, this pane's kills and deaths, and the
leader (`LeaderText`: a seat by its callsign through `SeatName`, a person's nickname or a bot's, and a seat with none by player tag, or in a team match this pane's team total and the leading team, both through `VersusMatch.Leader` and `NameOf`), in `StuntRunHud`'s run-status slot. It is the only in-flight readout of match time and score.
It steps aside while `StatusHiddenWhile` answers true (the seat's held scores).
`Build` binds the match and this pane's seat; `HumanFlightAdapter` builds one per local pane, `FlightHud.Attach` adds it to the pane's HUD canvas, and nothing feeds it per frame.
It draws no per-seat markers: players find and mark each other through `TargetHud`, as in the original. A kill has no banner of its own here: `HudMessages`
words and shows it, the one message element the original has. `CSVM.Tests/VersusLeaderTextTests.cs` pins the leader rule.

## src/Flight/Hud/HudMessages.cs
The original's one centred HUD message element: four slots a fifth of the way down the pane, newest
in slot 0, each with its own colour and five seconds of sim time, which a pause holds; a newer line
pushes the older ones down and a re-post of slot 0 refreshes it. `KillLine` words one death as the
reading pane sees it (its own pilot by name, a wingman with no name, any other aeroplane by its
title, anything else destroyed), `SideOf` picks the colour arm off the victim's team, `WordsKillLine`
keeps a hull flown into the world off that line, `PostCrash`/`PostTimeExpired` are the two notices
that are not a death, and `MatchKillLines` words a Dogfight death the same on every machine and
`FlagLine` a Capture the Flag row and `CaptureLine` a capture's score, and `PostAllAlone`, `PostHullLost` and `PostResult` post a match's end under "Game Over:", the last with `WinnerLine` ("X Wins" or "Draw"). All static, so a suite asserts the decode with no `Control`. Decode: [../org/vehicleDamage.md](../org/vehicleDamage.md), [../org/multiplayer-scoring.md](../org/multiplayer-scoring.md).

## src/Flight/Hud/OrderPad.cs
What the career captain's order d-pad shows, engine-free: whether it is up (the order layer held,
`KeyShowSeconds` after a keyboard order, or `Pinned` by `--debug-order-pad`), which label glows (the
standing targeting order, Cover from the start, and Use rockets while it stands, each one toggling it), which flashes
after it is given, and which direction is `Pressed` with the layer (from the pad half's held
actions `Advance` takes). `FlightController.GiveFlightOrder` and its order poll feed it;
`OrderPadHud.cs` beside it draws it.

## src/Flight/Hud/OrderPadHud.cs
The order d-pad's look: a cross right of the left dial column, low in the pane, with ATTACK, COVER,
ROCKETS and ENGAGE at the arms the pad binds them to, in the message stack's font and size. A lit arm
and a blue glow mark a standing order, the prompt yellow a flashing one, and a pale bright arm the
direction held. `FlightHud.AttachOrderPad`
builds it on the HUD layer the first time a seat that gives orders asks; the state is `OrderPad.cs`.

## src/Flight/Hud/RelaunchHud.cs
A downed career captain's relaunch offer: a line at `PromptLine`'s anchor in its pale yellow
(`Offer` words the respawn prompt's control with "for a spare plane" while the list is closed and
"Select a plane or fail the mission" once it is open, each with the whole seconds left), and once the
list is open the fit spares' names under it, the pick marked and yellow, over the dimmer
`OneRelaunch` line. A pick shows `Launching` with the plane's name until the airframe is built.
`FlightHud.AttachRelaunch` builds it on the message layer, the one the crash camera leaves up; what
it shows is `Session/Career/CareerDirector.cs`'s, set through `Show` and `Clear`. No pointer.

## src/Flight/Hud/PromptLine.cs
A control prompt's own centred line, three tenths of the way down the pane, in the landings rig's
flat pale yellow and without the drop shadow the markers and the message stack carry. Two per pane:
the original's auto-dock offer on the HUD layer, and the port's respawn prompt on the message layer,
the one the crash camera leaves up. `FlightHud` owns when each shows and what it reads; this owns
only where it sits, as `LineAnchor` over a pane size, static so a suite asserts the placement with no
`Control`. The fraction is of the pane, never of `HudMetrics`' reading box, so each splitscreen pane
centres its own. `Prompt` is a `Display/ControlLine.cs`, not a string, so a pad seat's control draws as a
glyph where the words go; `Line` is still the words. Decode: [../formats/anim-definitions/cutscenes.md](../formats/anim-definitions/cutscenes.md) "The prompt's own placement".

## src/Flight/Hud/SubtitleLine.cs
A voice subtitle, remake-only: the words of the clip sounding, from `Extraction/Subtitles.cs`, the
speaker's name in the prompt line's yellow, hidden while silent. It reads the voice's own player,
so it ends with the voice while a cutscene holds the sim clock. In flight, `Launch/SessionVoices.cs`
puts one per pane over `Mech3/MissionRadio.cs` on `HudLayers.Subtitles` under the pane's chrome
parent: a cutscene leaves it up and a headset shows it on the HUD panel. `Launch/MenuAudioService.cs`
puts one over the briefing narration on `HudLayers.BriefingSubtitles`, laid out over the map.
`Wrap` and `Compose` are static, so a test asserts the wording with no `Control`. Coverage:
`CSVM.Tests/SubtitlesTests.cs`.

## src/Flight/Hud/FlightChat.cs
One machine's in-flight chat in a network match, engine-free: the original's chat panel of five
lines shown for ten seconds after the newest, and the entry a pilot types into under its "To All:"
or "To Team:" prompt. `Echo` and `Received` word a line as the sender's own panel and every other
panel show it. `Session/World/NetChatLink.cs` fills it and `ChatPanel.cs` draws it. Decode:
[../org/multiplayer-messages.md](../org/multiplayer-messages.md) "In-flight chat".

## src/Flight/Hud/ChatPanel.cs
One pane's drawing of the machine's `FlightChat`, at the top left of the reading box in the
original's `mpChat` green with its drop shadow, and the entry line under it in the pane whose seat
reads the keyboard. It draws only: a splitscreen pane routes no input, so the keys are
`Session/World/NetChatLink.cs`'s. `ForPane` builds every pane's panel, which steps aside while that
pane's seat holds Display Scores (`UI/Overlays/ScoresOverlay.cs`).

## src/Flight/Hud/TargetHud.cs
The per-pane targeting HUD, built on every human pane in every flight session: the pilot's own
selection from `TargetSelection` (objective sites included), a nearest AI-hostile fallback where no
selection exists (a bot tagged by its callsign, `TrackedTag`), and the F16 / `--debug-markers` overlay. Draws the original's
bracket box (`BracketHalfW`/`BracketHalfH`/`BracketArm`, times `HudMetrics.BracketScale` in the flat views) and label block (`InViewLabelAnchor`) and owns the colour table, the label layout, the selected gun's reach
gate and the debug identity string. Off screen it owns the arrow, `ArrowHead`, `ShaftTail` and
`EdgeLabelAnchor` over `EdgeMarker`'s placement. It owns the spyglass's gates (sim pose, `PlanePos`)
and draws the picture at `DiscRadius`/`DiscSide`, the decoded window times `HudMetrics.SpyglassScale`: the eye on the drawn `RenderPose`, the aim on the target's drawn pose,
read after the flight rigs (`AfterFlightRigs`). `Textless`, the None HUD mode outside the cockpit, draws the selection's box and edge arrow and the lead marker, with no label or other marker, and holds no spyglass. `Blinded`, while the pane's sonic or flash wash shows (`WashWeight` at `BlindingFloor` or more), draws no selection marker or lead marker and holds no spyglass, the selection and the other marks kept. In a race `RaceMarks` labels every other race pilot, none of them a target. `WorldMarks` lists what it draws, which `XrMarkers.cs` places in a stereo session (`MarksInWorld`), where `XrMarkers.AnswerSpyglass` answers the spyglass gates off the head. Decode: [targeting](../org/targeting.md), [spyglass](../org/spyglass.md).

## src/Flight/Airframe/HaltReason.cs
Why the sim clock is stopped, as a flags set: `Paused`, which a player asked for and which carries
an owner, and `Ended`, which a results board raises. The clock advances only when the set is empty,
which is what lets two systems halt it at once without either resuming it out from under the
other. `PauseState` arbitrates and nothing else writes a reason.

## src/Flight/Modes/PauseState.cs
Who is holding the sim clock and why, engine-free in `VersusMatch`'s shape: one instance per
session, built by `GameSession` ahead of the rig loop and assigned to every rig's
`FlightController`. `TryToggle(playerIndex)` owns the pause half, claiming ownership on the way in
and resuming only for the owner, and it is refused outright while `Ended` is set. `Raise` and
`Clear` own the results-board half and reject `Paused`, which carries ownership and must go
through `TryToggle`; `ForceResume` drops a pause whoever owns it, for a rerun or an exit chosen
from a menu. A network session's pause is an `Overlay`: the sheet is up and `ClockHeld` stays
false. Off-engine coverage: `CSVM.Tests/PauseStateTests.cs`. Read `PauseBoard` next.

## src/Flight/Modes/SeatModes.cs
One seat's links to the session's modes, set by the session at the build and read by the
aircraft: the stunt run (`Stunt`, `RerunCount`), its Danger Zone camera (`StuntShots`,
`Photograph`), the race and the Dogfight the seat sits in (`Race`, `Match`), their boards
(`Scoreboard`, `VersusStatusLine`), the session's `RerunRace` and `RestartMatch`, the race flag
`Racing` and the two scripted twins `DebugHoldScores` and `DebugCompleteStunt`. Its predicates
answer the mode-only half of a seat rule: `KeepsLiveScores`, `SoloBoardHolds` and
`RaceRefusesRespawn`. `FlightController` owns one as `Modes`. Read `StuntRunControl.cs` next.

## src/Flight/Modes/SeatPause.cs
One flight seat's pause key, polled once per rendered frame: the press edge that toggles the shared
`PauseState` (or the bare clock without one), the halt mirrored into `GameClock.Halted`, and the
two screens that silence the key, photo mode and the pause's options leaf, whose `End*` calls seed
the edge from the hands so a held Escape does not resume. `SheetOverFlight` is the network pause's
sheet over a running flight, holding a seat a person flies here and muting its look controls; a
remote seat or a bot flies on. `Poll` returns a `PauseFrame` and the host performs its two edges,
the audio's hold and the re-entry latch. `FlightController` owns one as `Pause`. Read `PauseState.cs` next.

## src/Flight/Audio/FlightAudio.cs
The own plane's audio, flat in flight: the engine, overspeed whine and rattle loops, plus the
one-shots a crash, a ground or water explosion, a graze, an engine stop, a stunt run and the
Danger Zone camera (`OnDangerZoneCamera`, stunt or campaign) fire, most from their own definitions.
The incoming-fire cues `OnWarningShot`, `OnBulletHit` and `OnWindowHit` are flat group draws,
rate-limited by `FlightController`; `OnHitConfirm` limits itself (`HitConfirmCue`). The engine slot
comes from `EngineAudioCurves`, under Enhanced Sound with `EnhancedSoundTuning`; `MixGain` scales
for splitscreen and `EngineVoiceDuck` lowers both slots. A code-11 film releases the flat loops
(`SetOutOfFlight`); `StepFilmEngine` plays the slot at the posed aircraft, heard from the pane.

## src/Flight/Audio/EngineAudioCurves.cs
The engine-audio slot maths both audio paths read, because the original runs one per-frame routine
for the player and every AI vehicle: whether an airframe counts as damaged, the slot's damage phase
(`StepEnginePhase`: Healthy, Out while the re-arm timer runs, Damaged), which definition it holds
(`SelectsCockpitLoop`: Cockpit and Nose both take the cockpit loop) and the swap's one-off pitch draw, each slot's pitch and gain off the `PlaneStats` curves, the
rattle gate, the drive parameter and the cull distance. The drive adds a turn rate and a climb
attitude to each curve's parameter under a clamp with headroom above 1, which is why `SoundCurve`
exposes its steps separately. A pitch reaches the voice only where the definition accepts a
frequency write (`SlotIsPitched`), leaving the damaged loop at its own rate, and the cockpit loop unless the remake-only `cockpitEnginePitch` option lets the exterior curve reach it (`HealthySlotIsPitched`, read through `FlightAudio.CockpitLoopPitched`). Decode: [../formats/vehicle.md](../formats/vehicle.md), [../formats/sounds.md](../formats/sounds.md), [../org/shakes.md](../org/shakes.md).

## src/Flight/Audio/EnhancedSoundTuning.cs
Enhanced Sound's amounts, every one a TUNE in `CSVM/data/enhanced_sound.json`: the own engine
slot's pitch and gain at the decoded curve's two throttle points (`PitchCurve`, `GainCurve`, which
`EngineAudioCurves.Engine` takes in place of the decoded pair), the gains on the bullet and canopy
hits, and the hit confirm's group, gain, pitch and interval. A field left out reads its baseline,
`Neutral` (Original Sound's values) for the shipped file, so `Parse` and `Load` also lay an
override file over another tuning. The launch `Reload`s `Current` with a sound pack's override over the file (`WithPack`), and hands the file's bytes to `Mech3.SoundDefs.ShippedEnhanced` for its volume, range and swap blocks; `WithoutPack` keeps the file's own values for Original Sound's hit confirm, and `SaveTargetFor` names where the lab saves. `FlightAudio` reads them per play.
`Fields` lists the numeric amounts for the parse and `UI/Labs/SoundLab.cs`, which sets `Current` live and `Save`s.
Fields: [../formats/sounds.md](../formats/sounds.md#enhanced-sound).

## src/Flight/Audio/HitConfirmCue.cs
The hit confirm's rules: `Earns` (a human pilot's gun round striking an aircraft `AimAssist.Hostile`
to it) and `TryFire`, the per-mix rate limit on the projectile pool's sim clock.
`AircraftBody.TakeProjectileHit` asks it for the struck aircraft's gunner, ahead of the hit router,
and plays the cue on that gunner's `FlightAudio`, which only a seat flown on this machine carries.

## src/Flight/Audio/EngineVoiceDuck.cs
The engine duck under a radio line: one gain the session builds once and hands to every engine
voice, `FlightAudio` and `AiEngineAudio` alike, which multiply it into both engine slots. Each
voice steps it after writing its slots, so every in-range aircraft moves it, as the original's
global. It falls while `MissionRadio` has a line on air and an engine's level (the Effects bus
gain, the gain and the curve) stands above `PlaneStats.VoiceoverVolumeLimiter`, then recovers.
`StepGain` is the pure step. Decode: [../formats/vehicle.md](../formats/vehicle.md).

## src/Flight/Ai/AiEngineAudio.cs
The positional twin of `FlightAudio` that an AI-flown aircraft, or a seat with no pane here,
carries instead of it: two engine slots and the keyed `snd_nitro` loop (`RefreshNitroLoop`, 0.1 s
a refresh; a remote copy's `SoundNitroLoop` follows the owner's sent `NitroLoop`), stopped
past `EngineAudioCurves`' cull distance. Its listeners are the human pilots, as for
`AiWeaponAudio` and `ProjectilePool`. No player carries an attenuation model or a `MaxDistance`: `LoopGainDb` levels each slot by
`Mech3.SoundFalloff` at the session's range scale, from the definition on it (the damaged one
after a swap). `Attach` is the spawner's whole surface. The damage phase and `EngineVoiceDuck` step
as the own ship's, but not while culled. The `sound` log carries each slot's verdict, cull and swap.

## src/Flight/Ai/AiWeaponAudio.cs
The weapon half of what an AI-flown aircraft, or a seat with no pane here, carries instead of `FlightAudio`: the sustained-fire
gun loop and the dry-trigger cue on `AudioStreamPlayer3D`s riding this node, so another aircraft's
guns are heard from where it is, which is where the original's fire tick puts its own
([../org/weaponFire.md](../org/weaponFire.md)), so no muzzle offset belongs here; the dry cue is
positional by decision where the original's is flat. `Attach` is the whole spawner-side surface;
the cues come from `WeaponAudioCues` and the cull with them, the margin over a cue's audible
distance ([../formats/sounds.md](../formats/sounds.md)). Neither player carries an attenuation
model or a `MaxDistance`: the level is `Mech3.SoundFalloff`'s. No `3D` flag means no world player.

## src/Flight/Audio/GunVoice.cs
One mounted gun's firing voice: a single `AudioStreamPlayer3D` on the mount's own cue, moved to where
the gun fires from and held sounding by a lease each renewal resets, so a firing spell is one
continuous burst rather than a clip restarted per projectile. The lease is the caller's, per mount: a
turret renews half a second per round, a hull's gun zero every tick
([../org/weaponFire.md](../org/weaponFire.md)). `Attach` takes the `GunVoiceHome` bundle of parent,
archive and listeners a session builds once, one voice per mount and never one per owner. The cue
and cull come from `WeaponAudioCues`; the player carries no attenuation model and no `MaxDistance`,
its level `Mech3.SoundFalloff`'s, and the `sound` log names each verdict with the gain it stood at.

## src/Flight/Audio/AudioListeners.cs
Where the session's audio listeners are, for every positional flight-audio path: the human pilots'
own positions, falling back to the node's viewport camera and then to zero range, which is what keeps
a missing-listener defect from reading as a correct silence. `AiEngineAudio`, `AiWeaponAudio` and
`GunVoice` all cull through this one call, so an aircraft cannot answer one listener model for its
engine and another for its guns. The same nearest-human seam `ProjectilePool` measures its one-shots
against.

## src/Flight/Audio/WeaponAudioCues.cs
The weapon-sound selection both audio paths read, `EngineAudioCurves`' counterpart for guns: a
definition name to a `WeaponSoundCue` carrying the stream, the definition's unscaled `VOLUME`, its
`RANGE` pair, its `3D` flag and the one cull distance past that pair, which every weapon voice takes
so the aircraft loop and a mount's gun cannot cull differently. It selects and
nothing else, which keeps own-ship concepts out of the world path. A firing loop is decoded `LOOPED`
whatever its definition says, and that flag is also the prewarm key (`WeaponDefs.SoundCues`). The
dry-trigger cue resolves through `WeaponDefs.EmptyClipSound`, the `NO_AMMO_WARNING` read of record,
so neither path can hold a name of its own. Definitions: [../formats/sounds.md](../formats/sounds.md).

## src/Flight/Camera/SpectatorCamera.cs
The `--freecam`/`--anim-lab` observation camera: WASD move, RMB-held mouse look, wheel speed and pads through
`Pads.For(_padDevices)`, every key and pad read resolving through `InputContext.Camera` (`src/Bindings/`). The lab
additions are `Frame(Aabb)`, `LookFrom(eye, target)` (keeping the free look's yaw and pitch in step), `Pose` (exact, the biome lab's restart carry), the `FollowNode`
orbit lock (released by any translation input, re-locked by the target key through `OrbitLock.Next`
over `GameSession.LockCandidateAircraft`'s roster) and a public `Camera` accessor; while locked the
orbit answers the right stick and the triggers as well as the mouse. A pilot out of the mission
watches from it (`SpectateHandoff.cs`) on its seat's own devices, the RMB look writing no mouse mode
under the seat's hide (`SeatHidesPointer`); a debugging camera's look captures, then shows the pointer. Read `OrbitLock.cs` next.

## src/Flight/Camera/OrbitLock.cs
`SpectatorCamera`'s re-lock rule, taken as positions and an index rather than nodes so it runs
off-engine (`OrbitLockTests`), the same split `Pads.AssignPads`'s pure overload uses. `Next` answers
the nearest target to the eye from no lock, the next one outward from a held one, and wraps past the
farthest back to the nearest, so no press is a dead one. It RANKS rather than sorts: the answer is
an index into the caller's own list, which a sorted copy would only have to undo. Ties break on the
index, so two aircraft at equal range still get distinct turns and neither is unreachable. A
`current` out of range reads as no lock, which is what a stale index resolves to.

## src/Flight/Airframe/FlightModel.cs
The decoded, data-driven aircraft plant. Rotation sums stick torque, bank coupling, the
`return_rate` weathervane and the ground blow before exponential `ang_momentum_damp` decay;
`BodyRates` holds the original's quaternion half-angle rate, and `PhysicalBodyRates` and the
attitude update double it. Authored speed curves scale the stick command alone, and
`OpposingCommandLimitAt` softens a pitch or yaw command that separates nose from path, on the
decoded G ramp and AOA window. Every force and torque term comes off the attitude the step ENTERS
with, so that ramp reads this step's own delivered lift. Translation is a clamped lift demand plus
decoded Mach drag, thrust and gravity, the velocity direction rotating only through that lift and
the ground-blow steer. `FarFieldPlant` is the original's LOD branch, re-decided each step off
`FlightInput.NearestHumanDistSqM`; `Collide` is the decoded contact response, placement and
the normal impulse on a person's contact rule (a person or a bot seat, whose rates the impulse reads without the AI ground blow's share), lifecycle left to `AircraftContactResolver`. `FlightInput.Boost`
replaces the thrust lever and scales drag. `ThrustScale` multiplies thrust, below 1 only for a career sortie's damaged engine. Decode and ledger: [../org/flightModel.md](../org/flightModel.md).

## src/Flight/Airframe/StickRamp.cs
The original's keyboard stick as an accumulator rather than an on/off flag: a held key ramps the
axis toward full deflection at `Rate` 2.5 per second, so full travel takes 0.4 s, and releasing or
reversing drops the axis to centre in one frame. That asymmetry is why a fast stick cadence reaches
far less deflection than a slow one, and the analogue axes bypass it entirely. Pure and
engine-free; `FlightController` steps one per keyboard axis. Decode:
[../org/flightModel.md](../org/flightModel.md).

## src/Flight/Airframe/MouseFlight.cs
The mouse as a stick, decoded from the mouse arm of `FUN_00487460`: a cursor offset over the pane in
`[-1, 1]` per axis, each source dead inside its own deadzone (0.1 for the cursor's two axes, 0.3 for
the third) and rescaled so the pane's edge is full deflection, plus the `is_autogyro` exchange that
takes an autogyro's bank off the third axis and its yaw off the sideways travel, both negated. That
third axis is always zero here, so an autogyro's yaw is the one slot the exchange feeds from a cursor
axis and takes that travel's own 0.1, a port rule and not a decoded one. Pure and engine-free, so a
suite drives it with no window; `FlightController` sums what it returns into the keyboard and pad
deflections. Decode: [../org/flightModel.md](../org/flightModel.md); the scheme: [../controls.md](../controls.md).

## src/Flight/Airframe/AssistedFlight.cs
The Assisted control scheme's law, remake-only: the pilot's summed stick read as a world turn rate
and climb rate, projected through the bank onto elevator and rudder, with aileron tracking a bank
target. Inside `RudderBand` the turn is flat on rudder; a centred stick holds the climb angle on the
nose; full sideways stick is the hardest turn that holds height, found by a vertical-speed loop on
`AssistedState.TurnCap`; a held pull loops and a release inverted rolls upright. The separate yaw
input lands on the rudder after the loops. It writes only a `FlightInput` and carries its state in
the caller's `AssistedState`; `FlightController` is the one caller in flight. Engine-free. Design: [../assisted-flight.md](../assisted-flight.md).

## src/Flight/Airframe/AnalogAxes.cs
The two analogue shares of a seat's flight command. `Pad` bends pitch and roll through `PadCurve`
(0.15 deadzone, squared), the curve `FlightController.StickCurve` forwards to. `Stick` reads the
same actions with the same signs and no curve, since a stick's full-axis binding already deadzones
and rescales, so a throttle-pair full axis is a rate in proportion to deflection. The controller
sums both into the keyboard and mouse deflections and clamps each axis. `LeverPosition` reads a
Throttle (lever) as the furthest of its bindings still connected, a stick binding counting only
while `Connected` lists its model and read from the stick half binding by binding, and `StepLever`
releases the takeover when none is, so an unplugged stick does not read as half throttle. Engine-free.

## src/Flight/Camera/MouseCapture.cs
The mouse a flight seat takes while it flies, under either mouse scheme. A captured pointer reports one frozen position, so this scales relative motion into a virtual cursor confined to the pane (`DeflectionCounts`, `FullDeflectionCounts` over the seat's sensitivity, reach its edge) for `MouseFlight.Offset`, and banks the raw travel for head-look. `Centred` widens the stick's centre band to `CentreBand` on this path only, ahead of the decoded 0.1.
`Allowed` is the guard: a real display with somebody at the controls, so the test desktop and `--det` keep their mouse mode. `Restorable` is what a board with its own pointer puts back, never a capture, and `DrawnPointerMode` the mode it hides the OS pointer under: confined to the window where `Allowed` says yes, so the pointer cannot leave a windowed menu or pause sheet, plain hidden on the test desktop.
`SeatMouse` owns the mode write and release, and `Session/Roster/FlightRosterInputs.cs` resolves the guard once per session. Read `MouseFlight.cs` next.

## src/Flight/Camera/SeatMouse.cs
The desktop mouse one flight seat holds while it flies: `MouseCapture`'s arithmetic plus the engine
half it leaves out. `Step` takes the mouse on a wanted frame, hides the pointer unheld on a frame a
cutscene or a spectator has the pane, and gives it back on any other, writing `Input.MouseMode` (`ModeForTest` a
suite's stand-in); `Release` puts back only a capture or hide this seat made. `Stick` is the cursor offset
the mouse-flying stick reads, off the virtual cursor while held and the pane's own pointer
otherwise, and `LookTravel` is head-look's pan. `Allowed` is the session's once-resolved guard and
`StickForTest` a suite's pinned offset. The host decides which frames want the mouse and hands its
own node, whose viewport is measured only when needed. `FlightController` owns one as `Mouse`.

## src/Flight/Airframe/NitroSystem.cs
The original's nitro boost lifecycle, engine-free: a 30-unit tank burned at 4/s while boosting and
refilled at 1/s always, so a burn nets 3/s and runs 9.5 s from full to the 5 % cutoff.
`HumanCommand` engages on a held command only from a 99 % tank and re-asserts the flag until the
cutoff; `AiSet` has no engage line and fires once per nitro-flagged maneuver. Both refuse an
engine-out aircraft and a re-engage while the boost or decay animation is alive; `EngineLost` is the
engine setter's release, made on every choke and restore (`CountEngineCall`, replayed in the step). `Installed` is the injector, and the `...ThisTick` edges are
what `FlightController.AdvanceNitro` turns into the shake kick, the two defs and the keyed
`snd_nitro` loop, whose countdown `LoopKeyAfter` is shared with `AiEngineAudio`. `RestoreCharge` puts back a tap return's snapshot. Decode: [flightModel](../org/flightModel.md).

## src/Flight/Airframe/Headlight.cs
The headlight, a remake-only forward cone of light a human pilot switches, drawn under Enhanced graphics
alone. `On` is the switch: off with a new aircraft, never reset by a respawn, and a remote seat's
comes from its owner's `AircraftStateMessage`. `Read` splits one control the view cycle and the
switch both hold by hold length (`TapHoldButton`), which is how the pad's d-pad down carries both.
`Show` builds the `SpotLight3D` ahead of the hull's front on its first lit frame and keeps its shadow
on Shadow Quality. `FlightController.StepHeadlight` is the one caller. Read `SeatControls.cs` next.

## src/Flight/Ai/PathFollower.cs
The engine's SECOND movement law and the exclusive alternative to `FlightModel`: the dispatcher picks between the two before any flight law runs, so nothing here is a steering input. Pure state and maths, driven by `Session/World/ScriptedPathVehicles.cs`.
`Following` (the path owns this vehicle) and `Frozen` (placed and waiting) are held apart, because folding them together cannot express the state most authored path vehicles spend a mission in.
Every constant is decoded: the final leg steers at, and ends at, the point 300 m along it from the waypoint behind, raised with speed, so a shorter final leg flies past its last waypoint climbing (`FinalLegOvershoot`). Law, constants and the unidentified ride-height field: [../org/flightModel.md](../org/flightModel.md).
`Nose` and `HandoffVelocity` (with `HandoffUpwardSpeed` and `HandoffThrottle`) are the aircraft handoff both the generator take-off run and a career rescue's pickup release with. `LegSpeed` is the taxi speed unless a caller flies a leg faster, which only the pickup's approach does.

## src/Flight/Airframe/PropAnimator.cs
Spins the flying aircraft's prop and rotor blur discs. `Build` collects every node `PropParts`
classifies (rest pose plus rate, radians per second about local axes) and `Advance` recomputes each
disc's absolute pose from its stored rest pose through `SpinMotion.ComposeSpin`, the same
accumulate-from-rest decode `AnimRuntime` plays the ambient world's `XYZ_ROTATION` spins through, so
a long flight session cannot drift. A plane rig's axis off every local axis turns about its own line
instead (`Mech3/PlaneRigPatch.cs`). `FlightController` drives it throttle-scaled with a
`PropIdleSpin` floor and zero while crashed. `--fly` only; the static viewer keeps the still disc.

## src/Flight/Airframe/PropellerSlot.cs
One aircraft's propeller presentation slot, the original's `+0x6cc`: the spin definition turning
the blur discs, or the stop definition's still blade and `snd_propstop`. `Sync` is the engine-out
pair of edges, `Stop` the death routine's wind-down and `Respawned` a fresh airframe's spin; each
takes the rig and the model it acts on, and asks for the rig only on a change, so a slot already in
place never forces an armed rig's build. `SpinAnim` and `StopAnim` are the two definitions the
airframe's def names, bound from its stats. `FlightController` owns one as `Propellers`. Decode:
[../org/ordnanceTypes.md](../org/ordnanceTypes.md).

## src/Flight/Airframe/ExhaustSmoke.cs
The engine exhaust smoke, the original's one code-built puffer (`FUN_004afa20`, one per
`exhaust%d` marker from `FUN_00476250`): a near-black 0.4 m distance trail per marker. `Update(dt,
leverGap)` ports `FUN_004afbc0`: a non-negative commanded-minus-live gap adds `dt · gap` to an
intensity, which then decays by `exp(-1.5 dt)`; the trail runs above 0.01 and each particle keeps
`min(intensity, 1)` as its opacity through `Puffer.BirthAlpha`. Human and AI rigs both build it;
`FlightController` reads either pilot's gap before the slew, where `FUN_0048e580` does, and a held
seat or a scripted `--hold` feeds 0. `Reset()` clears it on crash, respawn and placement. Curves
and seeding: [../formats/effects.md](../formats/effects.md).

## src/Flight/Airframe/FuelTank.cs
The flown aircraft's tank, engine-free so the arithmetic is testable without a scene. `Step(dt,
lever)` takes `dt · lever · 5` off `Remaining`, clamps at zero and returns whether the throttle
lever may move this tick; false on a dry tank is what freezes the lever where it stands rather than
closing it. The lever handed in is the value entering the tick, before that tick's slew, matching
the original's ordering. `Capacity` comes from `PlaneStats.FuelCapacity` and `Fill` is the
spawn-time top-up; a non-positive capacity frees the lever, so a fixture without the authored key
still flies. Only `FlightController.ReadKeyboard` burns, the original's player-only gate, and nitro
costs no fuel, the burn reading the lever. Decode: [../org/flightModel.md](../org/flightModel.md).

## src/Flight/Hud/SpeedCue.cs
Loads `cuepuffer1..3` from the chapter's `speed_cue.zrd` and drives exactly one of them through
`Puffer.Emit` at the aircraft pose. Camera altitude selects the authored 30/15/8/15 m density bands;
within 50 m AGL none emits, while the script's empty branch above 1500 m keeps the current
selection. `LateralSpreadFor` is the one aspect-dependent term in the effect, a remake rule widening
the selected emitter's lateral spawn half-width by the pane's aspect over the authored 4:3. One
instance is built per player, its renderers stamped onto that rig's visual layer, and it shares the
session `EffectAmbience`, so the fade and the wind apply. `Reset` hard-clears all three on crash or
respawn, and `Dispose` removes every puffer node when roster assembly is rolled back.

## src/Flight/Airframe/ControlSurfaceMix.cs
The decoded angle solver behind the control surfaces, engine-free so the arithmetic is testable
without a scene: roll drives the two aileron slots at ∓0.5 rad, pitch the two elevator slots at
−0.6 rad with a ±0.18 rad differential roll term added, and yaw both rudder slots at −0.61086524 rad
times the reverse-authority factor. Aileron and elevator targets are clamped, the rudder is not, and
each slot then decays exponentially toward its target at 2/s, so the shape holds at any frame rate.
`Advance`'s `animate` flag is the original's player-only guard: false writes no slot at all, which
is how an AI aircraft's surfaces stay frozen. Addresses and the list population that fixes which
node takes which slot: [../org/flightModel.md](../org/flightModel.md).

## src/Flight/Airframe/ControlSurfaceAnimator.cs
The node side of `ControlSurfaceMix`: collects every classified surface the original's numbered
lists reach (`ControlSurfaces.InNumbering`), plus every surface a plane rig names, turning about
the rig's hinge (`Mech3/PlaneRigPatch.cs`), and poses it absolutely (`Basis = base · Rot(hingeAxis,
slotAngle · scale)`) from its build-time local basis rather than accumulating. It owns the yaw-π
mount flip and poses a canard from `ControlSurfaceMix.CanardAngle` for the side it is drawn on.
A cockpit-interior surface turns about its mesh's leading edge (`LeadingEdge`), remake-only: its
origin sits up to 0.67 m off the hinge. `--fly` only, frozen while paused or crashed, reset on
respawn. `FlightController` passes `IsHumanPiloted` as the guard: AI surfaces stay frozen.

## src/Flight/Airframe/WingLightBlinker.cs
Flashes the wingtip flares for `FlashDuration` (about one frame of the original's own footage) each
`WingLights.BlinkPeriod`, and toggles a matching `OmniLight3D` per flare, its range and colour from
`WingLights`, on the same window. Gated on the session's ANIMATION_LOD quality flag: below HIGH the
flares and lights stay off for the instance's life, which is the def's own low-detail branch.
`Reset` restarts the cycle with everything off and hands every suspended lamp back. `Suspend(flareName)`
hands one named lamp, or a plane rig's flare that replaced it (`WingLights.AnswersTo`), to whatever
just deactivated it, which is how the fuel leak's one-way `OBJECT_ACTIVE_STATE` deactivation survives
the blink cycle; `Advance` skips it. Advanced each `_Process`, frozen while paused or crashed; `--fly` only.

## src/Flight/Weapons/PylonOrdnance.cs
The rockets mounted under a plane's wings. `Build` instances ONE flyout model body per loaded pylon
through `ProjectilePool.BuildPylonBody` (the same gamez prototype the round flies, posed at its
def's `RESET_STATE`, but drawn through the airframe's builder settings, so it is lit and shadowed as the wing is) and parents it to that pylon marker at identity local transform, which is the
launch pose; `Update` shows or hides each per its live `Hardpoint.Ammo`, the root's only owner. `FlightController` drives `Update` after the rockets, and the
mounted body rides the plane and is freed with it. `Unmount` takes the set back off, detaching each
body from its pylon immediately rather than queueing it, so the weapon lab's rebuild-on-swap cannot
leave the old ordnance hanging beside the new. `--fly` only. In a stereo seat each body also gets a copy built through the stereo interior's shader and hung on `XrCockpit.Hang`, steady and stencilled beside the interior's wing, at the place the plane's `vr_cockpits.json` store fields give it; the body leaves the pilot's pane through `CockpitVisibility.Reseat`, and the pylon, the launch point, stays put.

## src/Flight/Weapons/GlidebombModel.cs
The career glidebomb's own model, read once from `data/ordnance_models/glidebomb.glb.bin` (made by
`glidebomb.py` on the model kit, [../tooling.md](../tooling.md)). `Build` instances it through a
`SceneBuilder`'s `OwnModelMaterial`, in the original's winding, wings folded; `ProjectilePool`'s
`BuildFlyoutBody` hands it out for `wep_25` on every world, so the pylon and the falling round both draw it.
Without the file the incendiary body stands in. `Unfold` and `Wobble` are the pool's draw-time pose by
the round's age, and `Trail` is the thin distance-laid smoke the pool lends a released bomb.

## src/Flight/Weapons/BombRing.cs
The bomb sight: a thin see-through ring on the ground where a drop now would land, shown while the
selected pylon holds an armed bomb. Each frame it flies `Ballistics.BombImpact` from the pylon at the
plane's velocity against the world's colliders, the same `BombStep` the pool flies the bomb with, and
sizes the ring by the eye's distance. `HumanFlightAdapter` adds one to a human's plane only when its
fit carries a bomb, so no other flight draws it.

## src/Flight/Airframe/PlaneCollider.cs
Derives up to sixteen plane-frame convex hulls from the built model's gamez mesh triangles alone
(`SceneBuilder.GameplayMesh`, never a pack's replacement), with no per-plane data: region clipping
partitioning the airframe on x and z (fuselage out to the wing band, tail inside that band and aft,
wing outboard), greedy volume-guided refinement cutting one or two parallel planes per axis (the
double cut separates twin fins), then one `ConvexHull` per refined piece, judged on the pieces'
boxes so a hull never moves a cut or a name. Single-sourced: the terrain sweep casts these hulls
and `AircraftBody` mounts the same `ConvexPolygonShape3D` resources as the plane's hittable body. `Layout` is the engine-free half the
`airframe-hull-coverage` suite measures; `docs/org/weaponRay.md` holds what they present over the mesh.

## src/Flight/Airframe/AutoWreck.cs
A plane mod's wreck and fire anchors when its model ships no stock `destroyed` subtree or `pdpN`
panels. `Cut` gives every drawn triangle under `healthy` the zone of the `PlaneCollider` hull holding
its centroid (`PlaneDamage.MapStruckPart`), so a piece is the zone a hit is charged to. `Build`
returns `destroyed > piece1..piece4` (nose, tail, left wing, right wing), each piece's origin on its
zone's centre and drawing that zone's triangles with the source materials, which the stock crash and
destroy defs fling by name. `AddAnchors` puts an empty node at a zone centre for each stock fire
anchor the model lacks (`pdpN` from the ladders, the AI-stage names). `WorldEffectsFactory`'s wreck
step calls both for a mod only. Format: [../formats/mod-planes.md](../formats/mod-planes.md).

## src/Flight/Airframe/ConvexHull.cs
A convex hull over a point cloud with no engine dependency: vertices, outward faces, edges, bounds
and volume, plus `Contains` and the point-to-surface `Distance` the fuse and blast passes ask for.
Construction is incremental on millimetre integer coordinates with exact 64-bit volume signs, so a
near-coplanar mesh cannot fold it. A cloud thinner than the thickness floor along an axis is padded
to it first, the per-dimension floor the box shapes applied; a cloud too degenerate to hull falls
back to its padded bounding box.

## src/Flight/Hud/ScreenSize.cs
Screen-space sizing for world-space sprites, split out of `ProjectilePool` so the splitscreen rule
it feeds is testable without a live camera. `MinWorldSizeForPixels` inverts Godot's default vertical
projection to the smallest world size that still covers a pixel target at a distance, reading the
camera's OWN viewport height, which a splitscreen pane makes shorter than the window;
`NearestFloor` takes the SMALLEST of those over several `ViewerSample`s, which is what keeps one
shared mesh from inflating in every nearer pane. Degenerate inputs read as no floor. Decode:
[../org/tracers.md](../org/tracers.md).

## src/Flight/Camera/ShakeDefs.cs
Typed reader over the shared `shakes.zrd.json`, the six shake-oscillator sources, modelled on
`WeaponDefs`: loaded once into `AircraftAssemblyResources.Shakes`, with named accessors per source
and an unhandled-key tripwire. Each source is one law (frequency, damp, sawtooth) plus exactly one
magnitude-term variant (`magnitude_factor` with an optional `he_factor`, `min_speed` with
`magnitude_quotient`, an absolute `magnitude`, or the never-authored `max_magnitude`); an absent
source or term reads as null and `PlaneShake` no-ops it. Schema: [../formats/shakes.md](../formats/shakes.md); decode:
[../org/shakes.md](../org/shakes.md).

## src/Flight/Camera/PlaneShake.cs
A human pilot's plane wobble: the original's seven component blocks (gunfire buzz, the three
being-hit sources, overspeed rattle, contact, nitro engage), each a random velocity kick into a
two-branch integrator. Their summed position renders as `Rotation`, a rotation vector at twice its
length read back as YXZ Euler angles, which the controller writes to `ShakePivot`; engine-free, so
the pivot write is the controller's one line. An AI never kicks it: `FlightController` plays an
`*_aishake` def instead. `GunBuzzKickScale`, `DiveRattleKickScale` and `NitroWobbleKickScale` are
the only knobs. `CockpitOverlay.WobbledMount` carries the rotation into the cockpit pass.
[../org/shakes.md](../org/shakes.md).

## src/Flight/Airframe/FlightControllerBuild.cs
The internal construction handoff from `FlightRoster` to `FlightController`: one resolved
controller's pre-tree state from either flight adapter, which `Bind` consumes exactly once. `IsBotSeat` rides it beside `IsHumanPiloted`, set only by the seat path. `HoldSegments` (the scripted hold), `LeverSteps` (the `--lever=` presses) and `RemotePoses` ride it
as `Pilot` does, so `FlightController` exposes a public field for none; `Bind` copies them before
resolving the `IFlightInputSource`, beside the `IWorldQuery` seam. A seat whose pose arrives over the
wire takes no stick arm at all: the buffer's presence IS the ownership, so no seat is half remote.
The same partial holds `ApplyProfile`, the one method a seat takes a keymap, mouse scheme,
sensitivity, chase camera and control scheme through, at build and on a Controls page accepted in
flight. `ControlScheme`'s setter hands the Assisted law a fresh state when the value changes.

## src/Flight/Airframe/IFlightInputSource.cs
The seam a sim step reads this frame's pilot intent through: `Read(dt)` returns one `FlightInput`.
`PilotInputSource` and `KeyboardInputSource` are thin wrappers over the matching `FlightController`
method, while `ScriptedInputSource` carries its own state instead, the segment list and its own
elapsed clock, so a suite can construct one with no `FlightController` in the process; its `Reset()`
is what a respawn calls to restart from the first segment. `FlightController.Bind` resolves which
one flies a given aircraft from whichever of the hold segments or `Pilot` is set, and stores it,
since both arrive through the build DTO before the first sim step; a remote-owned seat resolves to a neutral scripted hold instead, because its pose is received rather than flown and no device here may be read for it.
Ground-blow probing and the AI ground-blow write stay on `FlightController`, which has the live world a source does not.

## src/Flight/Airframe/SeatWiring.cs
What a session wires into the seat that flies one aircraft, owned by `FlightController` as
`Seat`: the devices that fly it (`PadDevices`, `UseKeyboard`, `KeyboardHeld`), where its HUD
draws (`HudParent`), its pause (`AllowPause` and the shared `PauseState`), the view it starts
in (`PinnedViewMode`), and the session's answers to four process-wide controls
(`ToggleGraphicsMode`, `CycleHudMode`, `EditHudLayout`, `RecenterHeadset`). A seat nobody sits
at, an AI or a suite's bare rig, leaves the actions null and the pause off. The seat's own
polling is `SeatControls`'s. Read `SeatControls.cs` next.

## src/Flight/Airframe/SeatControls.cs
One seat's controls: its keymap (`Profile`), the readers that resolve it over the seat's keyboard,
pads and flight sticks (`Seat`, `KeyHalf`, `PadHalf`), and what flight reads off them. `Poll` resolves
at most once per rendered frame; `Command` reads a discrete command through `FlightReentryLatch`;
`Selectors` gives the weapon selectors; `ReadStick` writes the commanded lever (rate, schedule, digits,
takeover) and sums the attitude axes; `Orbit` is the weapon lab's swing. `OrderLayer` runs
`Bindings/FlightOrderKeys.cs`'s held-Y mask in `Poll`, and `OrderPressed` reads the flight orders.
It holds no aircraft state: the live lever, the respawn and the director's hold stay with
`FlightController`, which passes what it decides per call. `KeyboardInputSource` reads through it. Read `AnalogAxes.cs` next.

## src/Flight/Hud/FlightHud.cs
Everything one pane draws for its pilot, none of it written from outside: the heading tape, the cockpit
dials and their two weapon gauges, the gun pipper, the stunt marker, the targeting HUD, `HudMessages`'
message stack, the two `PromptLine` prompts, the `--hud-font-test` overlay and the flight text block.
The text block is remake-only telemetry the original has no counterpart for, built in Full only while `TextBlockEnabled` is on (the `flightTextBlock` options key, never under `--det`, or `--hud-text`). `SetHudMode` takes `Utils/HudModeSetting.cs`'s mode every frame: outside the cockpit Minimal swaps the dials, tape and plate for the text block, and None leaves the pipper, `TargetHud.Textless`'s textless markers, messages and prompts; `PostHudMode` posts a press's line into the pane's message stack, and `Launch/GameSession.cs`'s `StepHudMode` steps every local pane. `SetHudLayout` hands `HudLayoutEditor.cs`'s `Active` layout to the dials, tape and plate every frame, and `OpenLayoutEditor` shows all three under that editor. With the cockpit interior on screen the dials, tape and text block come off (`SetCockpitView`), its panel
carrying them; the pipper, marker, message and prompt HUDs stay, the respawn prompt and a career captain's `RelaunchHud` (`AttachRelaunch`) on the message layer the
crash camera leaves up. `SetSpectatorView` leaves the stunt run HUD alone up, the message stack off too, for a spectating pane. `Draw(in FlightHudState)`, the per-frame entry, takes a struct of aircraft STATE, so
text, dials and gates compose and assert here with no `Control` (`ComputeStallWarning`, `ComputeAgl`,
`ComposeTextLines`, and both prompt gates and composers). Both composers return a `Display/ControlLine.cs` filled through the message table's own `%1` slot, so the seat's control reaches the line as words or as a glyph without either composer knowing which.

## src/Flight/Airframe/FlightController.cs
The flying-aircraft node: input through `FlightModel` to a transform (or, for an AI pilot publishing
a `RailPose`, the danger-zone ribbon's pose in place of the model step, the sweep still run), plus
weapon fire as `FireControl`'s engine adapter and the crash and respawn paths (a stunt run's `StuntRunControl` splits the respawn control by hold length into `ReturnToLastZone` and `Rerun`, which opens on `RerunCount` through `BeginStartCount`, the `StartCount` walk that holds the controls and the run clock until GO; `Respawn` takes what its rule's `ReturnPlacement.Rotation` answers, `RespawnAt` a pose handed to it instead, and a `ReturnPlacement.AskHost` withholds the return altogether for a seat whose placement is somebody else's to grant, while `Respawned` runs after every return for what the seat's assembler owes a fresh airframe), and `Rearm`, a rearm base's in-flight restore of parts, damage stages and every slot. It keeps no rule it
can delegate: the camera is `CameraController`'s, the pilot HUD `FlightHud`'s, this frame's stick
one `IFlightInputSource`, the states an aircraft moves between `AircraftLifecycle`'s, and what a
contact costs `AircraftContactResolver`'s. The seat's rendered-frame parts are modules it composes and steps, none reaching back into it: `Mouse` (`SeatMouse`), `Look` (`SeatLook`), `Pause` (`SeatPause`), `Dressing` (`FirstPersonDressing`), `Targeting` (`SeatTargeting`), `Modes` (`SeatModes`), `Weapons` (`AircraftWeapons`), `Presentation` (`AircraftPresentation`), `Seat` (`SeatWiring`), the crash rig `CrashRig` and the propeller slot `Propellers` (`PropellerSlot`); the AI gunner's acquisition is `Acquisition` (`GunnerAcquisition`) and the AI's weapons tick `AiWeaponsDrive`. The seat's keymap and device readers are `SeatControls`; this node performs what each of those
reports, and holds the state the engine can only hold as state. A person's seat on the Assisted scheme passes the keyboard arm's summed stick, and a wholly held seat's centred one, through `AssistedFlight.Steer` at one seam (`Steered`), with the mouse read before the autogyro exchange; the law's `AssistedState` is reset on a respawn, a held step and a scheme switch ([../assisted-flight.md](../assisted-flight.md)). Every physics query runs through the
one `IWorldQuery` bound in `Bind`, and contact detection is `AircraftContactSweep`'s: one `ContactReport` from the hull
sweep, the AI probe rays or the anti-tunnelling centre ray. An AI aircraft is this SAME node with
`Pilot` driving the input source, no camera and no HUD canvas, so flight, collision, weapons and
damage are the player's path exactly. `TakesPersonsContactRule` (a person, or an AI-piloted `IsBotSeat`) picks the hull sweep and the bounce over the probe rays; nothing else on a bot leaves `IsHumanPiloted`'s AI side. `Held`, `ControlHold` (`FlightControlHold`: the discrete commands are swallowed and no crash cam brings a hull back, with the stick either the pilot's or neutral over the lever they left), `Inert`, `Spectating`, `CrashIsFinal` and
`CameraOwned` are the flags a session or a lab pins it with, beside `Modes.Racing`, the session's race flag, which keeps the body off the aircraft layer so nothing rams it, and with `Shootable` keeps it out of every projectile-pool roster walk so no round reaches it (`RespawnOffered`, read by both the crashed step and the HUD's respawn prompt, folds `Spectating`, `CrashIsFinal` and the hold into one answer), and `Rule` is the seat's respawn rule (`RespawnRule.cs`), which places a return and gates the in-flight respawn. The under-map backstop below y = 0 acts only on a step whose sweep ran, so a sea crossing the sweep still owes is struck first; it respawns the aeroplane at its spawn, except where the rule's `CrashesUnderMap` crashes it (the story rule, which the campaign and the career hand their human seats). Outside a stunt run's tap and hold, the respawn control respawns once per press, the press that skips the crash camera included, so a held button never places the aeroplane again on every step. The rule's live respawn gates only the in-flight read: the crashed step's press, which skips the crash camera and asks the host where a match grants returns, is never refused by it. A human seat also plays `Bindings/PadRumble.cs` at the sites that already carry a cue (gun fire, an ordnance launch, a round taken, a contact, the crash, the nitro, a turret shot and a dive past the rated maximum), on the pads `PadDevices` names and never another pane's. The once-per-death shutdown ends every flight system in one place, so the gun and engine loops, the carried turrets' voices, the `snd_propstop` cue and the propeller's own `stopprops` wind-down to the still disc leave together, and a respawn takes that wind-down off the slot before spinning the discs back up with the silent `spinprops`. A respawn also puts every node the death defs played on back on the parent, visibility and pose the rig snapshotted at its bind, re-posing only nodes the rig itself moved, so an eject cut short leaves no pilot standing on the seat. Going `Inert` stops the same positional loops, since an inert host takes no tick that could run a lease out. `TickIncomingFire` runs the shield and the canopy cue off one tick, and `OpenCanopyHole` puts an opened hole through the rig as its authored def, with `EnsureViewCameraProxy` supplying the rig-local `camera1` that def's exterior branch poses against. The keyboard arm also plays `LeverSteps`, the `--lever=` schedule of commanded-lever presses at their own sim-seconds, which is how a headless capture slams the throttle as the digit row does and leaves the exhaust smoke a real lever gap to charge from; a live digit beats it. `RemotePoses` is the third pose source: set, `RemoteOwned` reads the sim pose out of that `Net/RemotePoseBuffer.cs` sample stream instead of stepping `FlightModel` at all, and every rule that would move the aeroplane locally is off with it (the stick read, the ground-blow probe, the nearest-human fill, the nitro and model steps, the sweep and contact resolution, the fire-control tick, a carried turret's own gunner, the under-map backstop and the respawn button), while being hit, damage visuals, engine and weapon audio, HUD markers and the crash rig stay live, because a remote human is a pose that arrives late and never a stick that arrives late. `WeaponFired` announces every round this rig spawns, `HitRouter` offers a strike to whoever set it before the local damage runs, and `TakeRemoteDeath` ends the aeroplane on a death decided elsewhere, while `RemoteAutoLand` is the auto-land button that seat's own machine reports holding; unset, all three leave the single-machine path exactly as it was. `HoldsThroughHold` reads an action raw through a crash and the hold, a stick only past `ActiveDevice.PressTravel` since pitch has no deadzone: the career relaunch list's read of a downed captain. Read `AircraftLifecycle.cs` next.

## src/Flight/Airframe/PlaneDamage.cs
The decoded vehicle damage ledger: per-part pools from `destroyable_parts` plus a whole-vehicle
armour and health pair, authored where the def chain carries one and summed over the parts where
it does not. `Apply` is the decoded take-hit flow, spending armour first on the named zone,
redirecting a dead or unknown zone to a random survivor, recomputing the whole pair after every
part spend and draining it directly with whatever is left over, so a kill stays reachable with
every zone still healthy. The four fraction readings differ on purpose, each saying at its own
member which scale it is on. `UseEngineZones` names the engine zones in place of the parts' own flags, which a copy of another player's aeroplane takes from the `r*` def. Decode: [../org/vehicleDamage.md](../org/vehicleDamage.md).

## src/Flight/Airframe/DamageVisuals.cs
Visible damage driven purely by data thresholds: as a part's health-only fraction crosses an
`injure_anims` entry it shows the torn `pdpN` panel, hides the healthy skin and plays that entry's
authored anim through `DamageEffectSink`, the player rig's own runtime. Staging is keyed per
ladder entry and cleared on the upward crossing, so a repair un-stages and the entry can fire
again. `RigAnimFor` is a curated membership test over the effect catalogue, which is what keeps a
cockpit gauge def from ever playing on an airframe, and the panel-pairing traps sit on
`PairHealthySkins`, which pairs by the gamez model even under a model pack replacement. The
cockpit twins ride their exterior partners' panel table. Decode: [../org/vehicleDamage.md](../org/vehicleDamage.md).

## src/Flight/Airframe/EffectCatalogue.cs
The record of which authored anims are playable effects and what their defs need staged: the name
tables every effect producer must stay inside, static and engine-free. It owns the impact and death
effect names, the crash rig's own def tables and the two surface-indexed def vectors, the
damage-stage and prop-choreography menus, the canopy-hole family a human rig alone binds, the
destroy-def lookup, the collider overlay's surface colour key, and the anchor-root derivation that IS
`WorldEffectsFactory`'s stage source. An unstageable anchor fails the build rather than leaving a def
anchored on nothing. Every name producer carries a producer-range tripwire in `CSVM.Tests` asserting
its whole range resolves inside these tables. Read `Session/World/WorldEffectsFactory.cs` next.

## src/Flight/Airframe/SurfaceDefTable.cs
One of the original's per-surface anim-def vectors (`"player_crash_" + name`, `"ai_crash_" +
name` or `"touchdown_" + name` over every `SurfaceRegistry` slot) plus the cascade that indexes
it with a struck material's numeric surface id (`SceneBuilder.SurfaceIdMeta`). Built once per
bind from a caller-supplied "does this def exist" test, so `PlayableDefs` is what a runtime binds
and `DefForSurfaceId` is what an impact asks. Engine-free and pure; the fallback cascade and its
empty-slot arm carry their prohibition at the type itself. The AI family runs the same cascade
over the same fields with the vehicle's own name as its last resort. Full decode, including the
touchdown family and the weapon `IMPACT` table: `analysis/surface-classification/FINDINGS.md`.

## src/Flight/Airframe/DamageLab.cs
The damage lab that F19 toggles: one armour slider for the parts the data gives an armour pool, one
health slider per destroyable part, and a `PartFrac` reading of health, armour or the combined
scale the mirrored gauge dial is on. `ReadSliders` floors a part's armour once its health reads
short of full, mirroring the real armour-first path, and a `--damage=` preset takes the same route.
One panel with two hosts chosen by the injected `IDamageLabTarget`: one drives `DamageVisuals` on
a parked plane, the other writes the flown plane's real `PlaneDamage` through single-pool `Apply`
calls. Neither host reimplements the visuals. The flag's own behaviour is in [../cli.md](../cli.md).

## src/Flight/Hud/CompassTape.cs
The original's top-centre heading tape, rebuilt from the game's own compass tick and text textures
as a cylindrical drum seen edge-on, headings increasing to the left under a clipped cosine-power
fade holding the bar's inner half flat and its outer quarter near black. Neither end is capped and
the comb stops a hem short of the bar's bottom edge. Metrics are probe-fitted reference constants
times `HudMetrics.Scale`, `Build` returns null where a texture is missing, the octant letters
squeeze with the drum like the ticks, and the control re-anchors on resize, by a HUD layout's shift where one is set. The heading comes from `GaugeCluster`, and `ReadingDeg` is the one nose-vector-to-heading
conversion the gauges and pause chart icons share. Model: [../formats/hud.md](../formats/hud.md).

## src/Flight/Hud/GaugeCluster.cs
The original's cockpit dials as a screen-space HUD: altimeter, speedometer, damage display, the
gun and missile weapon gauges and the nitro dial, all geometry extracted from the plane's own
`gauges` subtree, drawn by data priority and bottom-anchored so splitscreen panes keep them on
screen. `ColumnAnchors` places the two columns: `HudMetrics.ReadingBox`'s edges, handed back to
the borders on a pane narrower than the reference frame, and a HUD layout moves each column whole (`HudLayoutPlacement.cs`). `HeadingDeg` carries the nose heading
`CompassTape` and `CockpitGauges` both read; `DamageZoneColor` bands the damage dial off combined
armour and health against thresholds mined from the data's own `injure_anims`. The sweep and lamp
structs need no `Control`, so `CSVM.Tests` drives them. [../formats/hud.md](../formats/hud.md).

## src/Flight/Hud/ThrottlePlate.cs
A remake-only readout: the commanded lever as a 1930s lever plate, as tall as the speedometer and
standing inboard of it. Plate and knob are SVGs in `CSVM/data/hud`, written by
`render_throttle_plate.py` beside them as shapes and stroked glyphs, since Godot's SVG rasteriser
reads no filters or text. `Image.LoadSvgFromString` re-rasterises both whenever the drawn size
moves, so the plate stays sharp at any resolution. `KnobY` maps the lever onto the IDLE to MAX
ticks. Every pilot pane builds one hidden; the Game Options **Throttle Plate** box or
`--throttle-plate` shows it through `FlightHud.SetThrottlePlateShown` (a HUD layout moves it), and `--det` reads no saved
box, so no golden draws it.

## src/Flight/Hud/HudLayoutPlacement.cs
Where a HUD layout (`Utils/HudLayout.cs`) puts each element on a pane, engine-free and stateless:
`OriginalRect` is the original's own rectangle, `Place` a layout's (from the reading box, or the
pane's edges for Sides and a custom layout), and `Shift` the difference, which `GaugeCluster`, `CompassTape`
and `ThrottlePlate` add to what they draw. It owns the `Sides` preset and the editor's drop
(`PlacementFor`, `ToPane`). Read `HudLayoutEditor.cs` next.

## src/Flight/Hud/HudLayoutEditor.cs
The HUD layout editor over one seat's pane, opened by Edit HUD Layout (Shift+F2) through
`Launch/GameSession.cs`: the halted view, each element dragged or nudged, Enter saving the Custom
layout through `Utils/HudLayoutSetting.cs`. It owns the preview every pane draws while it stands
(`Preview`, `Active`), the `HaltReason.Editing` halt and the seats' silence (`Modes/SeatPause.cs`).
Read `HudLayoutPlacement.cs` for the pixels.

## src/Flight/Hangar/CustomPlaneDef.cs
A custom-built plane as a pure model: exactly the decoded 204-byte record's chosen fields
(airframe, engine, per-zone armour units, four gun slots with their twin bits, per-wing hardpoint
counts, the paint pattern with its colour, shade and decal indices, and the name), and none of the
fields the original derives at commit, which are recomputed rather than stored. Engine-free, so
screens edit it, `HangarEconomy` prices it and `CustomPlaneStore` persists it without a session.
`Ammo` and `Ordnance` carry the campaign loadout export in `OwnedPlane`'s own encoding, written
only by `SetLoadout` and left alone by `Clamp`; `AwaitingExport` is the export gate the plane
pickers read. `ModAirframe` is a mod build's string id beside its parent's stock id in `Airframe`; `ModIn` resolves it against a `ModPlanes` (null, with one warning per id, when the mod is not installed) and `FlownNode` is the node the build flies as. Record layout: [../formats/paint.md](../formats/paint.md).

## src/Flight/Hangar/StockAirframes.cs
The airframe id 0-10 to `planes.zbd` node table and its inverse, read off `Mech3/AirframeRegistry.cs`'s
stock rows: `Node` clamps like the def's own fields, `IdOf` answers null for a node none of the
eleven fly as (a mod airframe included), and `Nodes` the eleven in id order, a network session's
first eleven airframe rows. The int id for the plane pickers, the campaign director's own and wingman planes and saves.
Coverage: `CSVM.Tests/PlanePickerRosterTests.cs`, `CSVM.Tests/AirframeRegistryTests.cs`.

## src/Flight/Hangar/ModPlanes.cs
The plane mods in `<dataRoot>/Mods/Planes`: each subfolder and top-level `.zip` is one `ModPlane`,
its id the folder or zip name, read in name order. `Open` checks `plane.json` (a stock `kind_of`,
literal overrides, `unlock`, stock `cockpit` and `sound`, a portrait inside the mod, a `tint` whose mask and detail PNGs are in it) and the
`plane.glb` beside it, and hashes every file by path; `Wire` is the set a network session names. A mod that fails a
check, or whose id is a stock node, an earlier mod's or past the roster's 31 bytes, is left out with a warning and listed in
`Skipped`; `ModPlane.Read` reads a mod's file on demand. `Open` takes the mods folder `--mods=` names in place of `Mods`, and `Skip` leaves out a mod that loaded but failed later (its model, its registration) as a load skip does. `Launch/Launcher.cs` opens `Current` (no `--det` or `--run-tests` run reads the default folder) and grafts each mod's model (`Mech3/ModAirframes.cs`); a session takes a mod's stats from `ModPlane.Stats` and, with no `--loadout=`, its fit from `ModPlane.StockLoadout`. `ModPlane.Stats` is the parent's `PlaneStats` (a bot's on the parent's AI def) with each override set through `PlaneStats.OverrideDefField`, an unknown name warned and ignored, and the turret mounts cleared under `"turrets": []`, then a `sound` plane's engine-slot defs through `PlaneStats.TakeEngineSounds`; `ModPlane.StockLoadout` is the parent's fit with each turret slot a forward gun on its own firepoints, then `plane.json`'s `loadout` guns and pylons over it through `CustomPlaneBuild.LoadoutFor`; `ModPlanes.StockFitFor` picks that or the stock table's fit by node. `HangarCapacity` is the hangar weight capacity `HangarEconomy.StatsFor` uses, and `Engines` the refit blueprint's engine positions (`PlaneEngines.For`). `FindOrWarn` resolves a saved record's mod id (a custom plane's, a campaign plane's), warning once per missing id. `ModPlane.BindCampaign`, run by the launcher at each data bind, checks a mission or chapter `unlock` against `cm_sequence`; `CampaignAvailability` is the result in the stat table's availability units.
Engine-free. Format: [../formats/mod-planes.md](../formats/mod-planes.md). Coverage: `CSVM.Tests/ModPlanesTests.cs`, `CSVM.Tests/ModPlaneStatsTests.cs`, `CSVM.Tests/ModPlaneHangarTests.cs`, `CSVM.Tests/ModPlaneCampaignTests.cs`.

## src/Flight/Hangar/PlaneEngines.cs
Where each airframe's engines sit, read from `CSVM/data/plane_engines.json` (`Shipped`, through Godot's file access): per
stock model node, the plane-frame [x, y, z] of each propeller hub, the middle of its `geometry/dontmove/staticpropN` disc
in `planes.zbd`, since no marker names an engine. The Bloodhawk, Devastator, Firebrand and Peacemaker carry theirs aft;
the Warhawk has three, the Hellhound, Balmoral, Firebrand and Kestrel two. `For` gives a loaded mod's own
`plane.json` `engines`, else its parent's entry. `Parse` and `Points` are engine-free; a missing or malformed file warns
and pins no engine. The hangar's blueprint (`UI/Hangar/HangarBlueprint.cs`) reads it. Tests: `CSVM.Tests/HangarBlueprintTests.cs`.

## src/Flight/Hangar/CustomPlaneRecord.cs
Import-only reader for the original's 204-byte saved-plane files: one record into a
`CustomPlaneDef`, or every install's saves into a `CustomPlaneStore`. Paint fields are read as
indices, derived fields are ignored, and an unreadable file is null rather than a throw. `SaveFolders`
names one install's save folders (its VirtualStore copy, then `Planes`); `FindSaves` gathers them for
the known installs, `Extraction/InstallLocator.cs`' candidates and the installer's default folder, an
absent install's VirtualStore copy included. `ImportInto` stores each save, skipping and naming a
failure, never overwriting a stored name (a numbered suffix inside the name cap) and counting an
identical stored twin as already there. Format: [../formats/paint.md](../formats/paint.md). Coverage: `CSVM.Tests/CustomPlaneRecordTests.cs`.

## src/Flight/Hangar/CustomPlaneStore.cs
JSON persistence for `CustomPlaneDef`, one file per plane under `user://Planes/`. The store works
over a plain absolute directory through `System.IO` so it unit-tests without an engine, and
`UserPlanes()` is the single Godot touch resolving the scheme. The name is the identity, as in the
original, so saving over an existing name replaces its file. A missing or malformed file reads as
nothing rather than throwing, since a corrupt save must never break a plane picker. The current
schema stores paint as the original's index pairs, the first schema still loads and upgrades on
its next save, and the two optional fields (the exported loadout, the export gate) deliberately did
not raise the version, both being absent from a file that predates them. A mod build's `modAirframe` beside `airframe` follows the same rule, so a stock build's file is unchanged.

## src/Flight/Hangar/CustomPlaneBuild.cs
The join from a saved `CustomPlaneDef` onto the three things a spawn consumes, pure and engine-free
because every input is handed in. `LoadoutFor` builds over the airframe's unmutated stock fit,
turning a calibre row into a weapon the loadout bind resolves and a twin pick into one gun over a
marker pair, and hanging each wing's own pylons outboard-first from that wing's bought count alone,
every one carrying high explosive for the Ammo Selection layer to overwrite. `PaintFor` resolves the
record's three colours and decals under the pattern `PatternName` reads off the engine's table; `ArmouredParts` and `DamageFor` put
the bought armour on the damage zones by copy, leaving structure and unnamed zones alone. `LoadStockWeapons` seeds a record with an airframe's stock guns and wing pylon counts. Decode: [../org/hangar.md](../org/hangar.md), "Into the mission".

## src/Flight/Hangar/HangarEconomy.cs
The hangar's decoded economy over a `CustomPlaneDef`: the airframe, gun, engine and stock-armour
tables as data, the per-line cost and weight of everything a build carries, the two totals, the
purchase verdict and the display-only star ratings. Pure, so a build's price resolves session-free.
The
verdict covers capacity and engine presence only, because pricing a build never checks funds.
`StatsFor` is the row a mod build prices on: the parent's, with the mod's `hangar_capacity` and a
zero turret mask for a mod that clears its turrets.
Provenance: [../org/hangar.md](../org/hangar.md), "The economy".

## src/Flight/Hangar/HangarPaintTables.cs
The paint screen's two decoded tables and its decal names, carried as CSVM's own JSON data: the
swatch table of base colours with their shade ramps and reset variants, and the pattern table of
airframe availability masks with the colour and shade defaults a pattern selection copies over.
`Resolve` is the original's own colour resolver, `Available` the availability mask, and `Nearest`
maps a first-schema store file's free triple onto an authored swatch. Engine-free and pure, so a
paint pick stays an index pair rather than free RGB. Decode:
[../formats/paint.md](../formats/paint.md), "The swatch table and the pattern defaults".

## src/Flight/Camera/PlayerRig.cs
One rendered view's state bag: the player index, the camera and its optional `SubViewport`, the
HUD parent, the visual layer, that player's `FlightController`, and the camera-anchored horizon,
deck and whiteout copies, which re-anchor every frame and so need one set per pane (the ambient
cloud field is world-anchored and shared). `CameraWeatherState` is per rig, since splitscreen
panes can sit in different states at once; `Session/WeatherRig.Tick` writes it each frame. `Xr` is the VR seat's `XrRig.cs` while the headset flies the pane, and
`SkyAnchor` then centres the sky on the tracked head rather than the camera; `ChromeParent` is then
the HUD panel's surface (`Hud/XrHudPanel.cs`), where the pane's flight chrome is parented.

## src/Flight/Camera/XrMount.cs
Where a headset's tracking origin sits in the world each frame, engine-free, by the `XrAnchor` a
camera write names: `Seat`, the flat eye at a live aircraft's attitude plus the seated eye offset
(the flat view's head pitch left out); `Camera`, the flat camera's pose as a headset write left it;
`Level`, the flat eye with its heading only, for a camera another owner drives. `Chase` is the VR
chase, a fixed offset in the aircraft's frame (`XrChase.Rigid`) or that frame unrolled (`XrChase.Level`, `NoRoll`),
and `Watch` the level heading a static camera holds, facing the aircraft's track. `Screened` is the
origin under a cutscene on the theater screen: the camera's eye on a held level heading. `XrRig.cs`
applies it; `CameraController.cs` writes the poses; the per-view choices are in [../org/cameraViews.md](../org/cameraViews.md), "Views under a headset".

## src/Flight/Camera/LevelChase.cs
The flat level frame of an Assisted seat (`ControlScheme.Assisted`), engine-free: `Step` turns an attitude and last
frame's `LevelChaseHold` (the frame's right axis and the level right it rolls to) into a frame with
the aircraft's forward and no bank. The chase's eased frames chase it in place of the attitude and the
flat first-person views turn the head in it; `Frame`, the same frame with no roll, is the one
`CameraController.HeadFrame` takes padlock and autohead aims in. The level right is carried from
last frame's, never chosen toward the sky (`XrMount.NoRoll`), so a loop goes over the top upside down.
It flips past knife-edge by `FlipPastRad`, rolling through the wing at `RollRateRad`, and near vertical
it is carried by projection. The rule and the rejected ones: [../org/cameraViews.md](../org/cameraViews.md), "The level chase camera".

## src/Flight/Camera/XrRig.cs
The VR flavour of `PlayerRig.cs`: the one VR seat's `XROrigin3D` and tracked `XRCamera3D` (`Head`),
and the pane bound to them (`Bind`, `Release`). `Launch/XrSession.cs` builds it at boot and calls
`Place` each frame after every camera writer: the origin where the pilot's camera write asks
(`CameraController.TakeXrWrite`, through `XrMount.cs`), by heading for a camera another owner drives,
then the stereo interior through `IXrInterior` (`Flight/Hud/XrCockpit.cs`; this namespace names
nothing in Flight but the airframe). While `CutscenePlays` (the launcher's composition) it is
`Screening`: at the cutscene camera's eye on the heading held from the cut, the theater screen playing the pair.
`Cut` fires where the view jumps, which `UI/Boards/ComfortQuads.cs` lands on black, and `Fade` (the composition's `Display/XrFade.cs`) goes to the pilot's camera on every `Place`. `Recenter` is `XRServer.CenterOnHmd` keeping the tilt, not the height. The sky follows `Head` through `PlayerRig.SkyAnchor`; `LauncherContext.Xr` hands the rig to a session.

## src/Flight/Camera/XrSimEyes.cs
The `--xr-sim` stand-in headset's eyes, engine-free: the head pinned by a yaw, a pitch, a roll about
its own line of sight and an offset from the seated eye, each eye's world transform composed as Godot's OpenXR interface composes it
(the XR origin, the recenter frame, then head and eye in world-scaled metres), and each eye's
symmetric projection at a horizontal field of view. `Launch/XrSimInterface.cs` answers the
renderer through it, and `Spec/XrSimSpec.cs` holds the values it is built from.

## src/Flight/Airframe/CollisionLayers.cs
The named physics collision layers, world and aircraft, plus the combined mask. The first and only
place a layer bit is given a meaning; a new layer goes here rather than inline at a collider.

## src/Flight/Airframe/CollisionDamage.cs
The original's collision damage arithmetic as pure statics: the impact severity cosine, the two
terms of the damage pair a contact costs, the camera kick, the entity-versus-entity cut, and the
grace and spawn windows. Being pure, the suites pin the whole table without a world. The severity
carries no airspeed term and the camera kick does; the two laws sit in the same original function
and the prohibition against merging them is on the members. `AircraftContactResolver` is the
caller that turns these numbers into one contact's outcome. Decode:
[../org/flightModel.md](../org/flightModel.md), "Collision damage".

## src/Flight/Airframe/AircraftBody.cs
The flying aircraft's physics body: one `AnimatableBody3D` under `FlightController` carrying one
collision shape per `PlaneCollider` part, reusing the same convex hulls and local transforms the
terrain sweep casts. It rides the controller's transform, maps a query's struck shape back to a
part name, caches the one-entry exclusion list the owner's own queries pass, and drops to no layer
while the plane is out of play. It is also the fuse and blast geometry oracle, answering nearest
hull, a swept segment's closest approach and a bound radius from the same hull set with no physics
query, and scaling a projectile hit's damage by the blast falloff share. A round's strike is offered to
the rig's `HitRouter` as one `AircraftHit` before the local damage runs, so a session can send it instead.

## src/Flight/Airframe/IWorldQuery.cs
The one seam onto the live physics world: a shape swept along a motion for the earliest stop
across a named part list, a single ray, and the standing overlap test the un-embed loop asks.
`FlightController` reads the world only through this and nothing else may reach
`DirectSpaceState`. The reports carry the struck collider as a plain node so a caller builds its
own name. A carried turret reads the same seam for its line of sight, and a synthetic
implementation proves the mask and the blocked and clear cases off-engine with no live node.
`GodotWorldQuery` is the only real adapter.

## src/Flight/Airframe/ContactReport.cs
One detected contact as the value both halves of detection fill: the impact point, the struck
surface normal, which airframe box reached it first, the collider's name, how far along the
frame's motion the airframe stopped, and whether an aeroplane was struck. The airframe sweep fills
it from the world query, and the anti-tunnelling centre ray fills the same shape where there is no
struck box and no surface normal. It holds no node on purpose: the only question the decision side
asks about the struck object is whether it is an aeroplane. Read `ContactOutcome` next.

## src/Flight/Airframe/ContactOutcome.cs
What one contact costs the striking aircraft, as a value with no node and no physics space behind
it: the fate, the decoded damage pair both parties spend, the doom rule's answer, the zone the
ledger actually charged, the pilot HUD's flash line, how far along the normal the caller must move
the striker to un-embed it, the camera kick, and the instruction to damage the struck aircraft
that only the caller can perform because only it holds that rig. One value with no optional parts,
so forgetting half a contact is forgetting one statement. `AircraftContactResolver` fills it.

## src/Flight/Airframe/AircraftContactResolver.cs
The decoded contact rules for one aircraft, holding a world query and no node: the damage pair
both parties spend, the fate (the doom rule, no damage data, health exhausted, an airframe that
cannot un-embed), and the un-embed loop over the seam's overlap test. One call answers one contact
with one `ContactOutcome` the caller performs. The engine effects it interleaves with, because
each result is the next rule's premise, go through `IContactEffects`, which `FlightController`
implements per contact. Every contact it is handed spends the pair; the alternate-step cadence is
the sweep's, never a gate on the spend. The doom rule spares a person and a bot seat (`ContactConditions.TakesPersonsContactRule`); the entity cut and the shakes read `IsHumanPiloted` alone. `AircraftContactResolverTests` pins the rule table
off-engine against a synthetic world query and a scriptable effects sink.

## src/Flight/Airframe/AircraftContactSweep.cs
Contact detection for one aircraft over the `IWorldQuery` seam, holding no node: `Detect` sweeps the
airframe hulls for a person's rule or the def's collision probes for world AI, one origin point on
a bot seat's danger-zone rail (`ContactConditions.OnRail`), with the
anti-tunnelling centre ray behind a miss, and fills one `ContactReport`. The struck node comes back
beside the report, never in it. `HitWorld` is the single ray a falling wreck lands on, and
`ShowProbe`/`DrawProbe` the `--debug-collision` lines. It decides nothing about a contact: read
`AircraftContactResolver.cs` next.

## src/Flight/Weapons/SweepCadence.cs
The original's alternate-step collision sweep as a pure value with no node: `Advance` answers
whether this sim step sweeps and, after a skipped step, the origin the sweep runs from, so the
carried motion is swept whole; `Respawn` resets the phase. The parity gates the sweep, never the
spend, so a contact the sweep resolves always spends the damage pair. A ram's collision grace
suppresses the sweep and `Hold` pins its origin where the ram left the airframe, so the first sweep
after the grace spans the whole graced motion, as the original's does. `SweepCadenceTests` drives
it with the real resolver and ledger against a kinematic wall. Decode:
[../org/flightModel.md](../org/flightModel.md), "Collision response".

## src/Flight/Airframe/RespawnRule.cs
A seat's respawn rule (CONTEXT.md): the crash camera's timer, the wait for Fire Guns, who places
the return (`ReturnPlacement`: the spawn, this machine's rotation, or the host) and whether the
respawn control works in flight, and `CrashesUnderMap`, whether the under-map backstop crashes the aircraft rather than return it (only `Campaign`). Each mode's choice is a named rule (`FreeFlight`, `Campaign`,
`InstantAction`, `Versus`, `RaceBot`) its director picks, attaching only a placement delegate.
`SessionNet.WireLiveRespawn` then applies `OnTheWire`, which only refuses, after the last director
that sets one at build. `AircraftLifecycle` holds it and an airframe swap copies it to the new
aircraft, so nothing re-pins it. `RespawnRuleTests` pins every rule and the tightening.

## src/Flight/Airframe/AircraftLifecycle.cs
The states one aircraft moves between and the rules that move it: in play, crashed, destroyed with
its wreck still flying, inert, and back to spawned. It owns those flags, the collision-grace,
carrier-drop and auto-respawn timers, and the crash-def table with the selection off it, and holds
no node, so the whole table runs in a unit test. Every transition reports what happened instead of
performing it, answering one outcome value carrying everything the caller owes.
`FlightController` forwards the flags and keeps the events the session subscribes to. A crashed
aircraft cannot crash again, the falling wreck's own landing excepted. Its `Rule` (`RespawnRule.cs`) arms
the auto-respawn timer and, with Auto Respawn off, the wait on Fire Guns; `CrashCameraSeconds` is how long a crash holds the crash camera. `Bails` is the bail-out rule a down reads: a person's rig ejects on a destroy and never on a ground impact (the player def's `cpeject` arms), an AI pilot rolls its `constitution_chance`. `FlightController` rolls it on `Rng.Bail` at every down, just before `Downed`, into `BailedOut`, and sets `KillingWeapon` there too: the weapon of the round that destroyed it, null for a crash or a remote kill (the career's weapon-kill bonus reads it).

## src/Flight/Airframe/GroundShadowLaw.cs
The original's aircraft ground shadow as a rule, engine-free and pure: the projection direction
(straight down, with the player's own skewed along its nose), the horizontal distance fade, the
altitude ramp, the footprint scale, the flattening of one point onto the ground, the colour derived
from the mission's authored `SUNLIGHT` pair, and the spread and ramp the coverage texture is built
through. The texture's size is the one number here that departs from the decode, and the spread
takes the scale between the two sizes so its softening keeps its width on the ground. Its second
overload writes into a caller's buffer, for the per-frame raster.
`CSVM.Tests/GroundShadowLawTests` pins the numbers. Decode: [../org/shadows.md](../org/shadows.md).

## src/Flight/Airframe/GroundShadowSilhouette.cs
One caster's shape: the triangles of the node the original rasterises, read off the gamez model
under a model pack replacement (`SceneBuilder.GameplayMesh`), or a pack's own
`planes/<airframe>/shadow` mesh in place of the still airframe, taken once, and the 64x64 coverage
texture rebuilt from them each frame. Each propeller or rotor blur disc is its own group, re-posed
from its live node so it turns in the shadow without re-reading the model. Pose, flattening and the
footprint collapse into one affine map per group, and the fill is an incremental edge walk with its
bounds hand-inlined. The mask is readable as data (`CoveredAt`), which is how the suites pin a
shape no ellipse can satisfy. Decode: [../org/shadows.md](../org/shadows.md).

## src/Flight/Airframe/GroundShadowPass.cs
The drawing half: one modulating quad per live aircraft, rebuilt from the rule each rendered frame,
with the surface height coming from a single downward ray and the roster, the players, the
session's rigs and the authored sunlight read fresh through delegates `GameSession` supplies. The
player's three exemptions belong to the pane whose pilot flies that aeroplane, so an aeroplane a
human flies carries a second quad on that pane's own visual layer. Built in original graphics mode
only. It owns a `GroundShadowSilhouette` per caster and binds its texture to the quad's shader. The
quad is flat where the original modulates the ground's own polygons, which the decode page records.
Read [../org/shadows.md](../org/shadows.md) next.

## src/Flight/Airframe/GodotWorldQuery.cs
The only adapter over Godot's `DirectSpaceState`, implementing `IWorldQuery`. It resolves the
wrapped node's world at each call rather than caching it, since the node may be bound before it
joins the tree, and `Sweep` holds the airframe's whole per-part cast and rest-info dance,
including the small nudge past the first overlap that a rest query coming back empty exactly at
the unsafe fraction requires.

## src/Flight/Camera/OrbitCamera.cs
The static inspection view's orbit-camera controller (drag to orbit, wheel to zoom, AABB framing):
owns the orbit state and drives a camera it does not own. `Frame` takes the eye and pivot the host
resolved, and `MergedAabb` merges a subtree's world-space mesh boxes, shared with the anim lab; the
parked-plane view merges only drawn subtrees, so the viewer's hidden cockpit interior stays out of
the framing. The
`lookAt` argument is a pivot point rather than a direction, since with the eye it also sets the
radius the wheel and the drag work in.

## src/Flight/Hangar/CustomPlaneWire.cs
The bridge between a saved `CustomPlaneDef` and the `Net/NetPlaneMessages.cs` build the wire
carries. `Build` copies every field that decides how the plane flies, takes hits or looks; `Def`
reads one back held to the decoded ranges, which is what every machine, the owner's included, flies.
The ammunition and ordnance picks stay behind, since the seat's `CoopFit` carries them. A build on a plane mod names the mod's row of the session's `NetModSet` (`ModRow`), and `Def` reads it back as the id beside the parent.
`Overweight` prices that read-back with `HangarEconomy.Price`, the lobby's weight refusal.
