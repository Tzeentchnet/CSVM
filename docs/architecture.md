# Godot project, per-module implementation notes

**Start at the module index below.** One routing line per module, grouped by namespace. Find the
module there, then read only its entry in `docs/architecture/<Namespace>.md`:
`Grep "## src/Mech3/SceneBuilder.cs" -A 12 docs/architecture/` returns the whole thing, because the
entry shape guarantees it.

One `## src/...` entry per module in `CSVM/src`. **This file orients a reader and nothing else:**
what the module is for, what it owns, and which module to look at next. Entry shape: 1–2 sentences
of purpose beyond the index line, plus the pointers a reader needs. Body ≤ ~8 lines (~12 for the
heaviest modules). Entry order is historical, not grouped, the index is the map, grep is the lookup.

⚠ **Traps do not live here.** A constraint that would stop a wrong edit belongs in the code, on the
member it binds, under `PROJECT_CONTEXT.md`'s comment caps, that is where somebody about to make
the edit is actually looking. Format and decode knowledge belongs in `docs/formats/` and
`docs/org/`; a way a measurement misleads belongs in `docs/verification.md`. Narratives, diagnoses
and landed-work stories go in the commit message.

⚠ **A new or renamed module updates the index and its entry in the same edit.** Both are in this
  file precisely so they cannot drift apart; `PROJECT_CONTEXT.md` carries only the namespace-level
  map and must not grow a per-module list again.

**The family order.** The top-level namespaces are ranked families, lowest first: `Utils`,
`Extraction`, `Mech3`, `Video`, `Bindings`, `Sticks`, `Effects`, `Net`, `Display` and `UI.Boards`, `Flight`,
`Spec`, `Session`, `Tooling`, `UI`, `Launch`, `Testing`. A type names only types in its own family
or a lower one; `Tooling` naming `Testing` is the one standing exception, and the remaining
inversions are listed pair by pair. The sub-namespace rules the index states under `Flight` and
`UI` are the same test's within-family rows. `CSVM.Tests/FamilyOrderTests.cs` holds the table,
the rows and the pair list, and is the authority where this paragraph and it differ.

## Module index

### `src/Mech3/`, extraction readers, world and scene building

Everything that turns the player's install into a live scene: the game-file readers, the
GameZ→Godot builders, and the animation runtime that drives the world.

- `src/Mech3/GameZ.cs`, the GameZ model and its reader of unzbd's output (zip or dir, the fork's shape): nodes/models/materials/textures JSON → C# objects.
- `src/Mech3/TextureArchive.cs`, texture lookup over one decoded archive: resolves the name quirks, classifies each texture's alpha (soft vs hard).
- `src/Mech3/CoastProfile.cs`, engine-free: where a painted-coast texture crosses from water to land along one UV axis, read off its authored pixels.
- `src/Mech3/SceneBuilder.cs`, shared GameZ-subtree → MeshInstance3D builder: triangulation, LOD, depth bias, billboards, fog, UV scroll.
- `src/Mech3/HdModelMeshes.cs`, a model pack's replacement mesh for a gamez node, imported once per pack key with its winding reversed back.
- `src/Mech3/ShaderTwins.cs`, every generated shader one per text, each cache key's pair per graphics mode, and the materials that follow a key across a live switch.
- `src/Mech3/StereoFacing.cs`, the stereo path's sprite basis: every camera-facing sprite faces the eye with world up, never the head's view plane.
- `src/Mech3/ZoneGate.cs`, the original's per-node `zone_id` visibility gate: the rule, its visual-layer allocation, and the per-camera cull mask.
- `src/Mech3/CloudPuffs.cs`, Enhanced only: the rendered cloud puff pools for the deck cards and the placed cloud sprites, their tint and per-card pose.
- `src/Mech3/ConflictRank.cs`, the world's cross-node draw-order tie-break: ranks nodes by their conflict graph, one slot per coplanar layer.
- `src/Mech3/WorldCollision.cs`, derives every world collider's `Disabled` flag from its owner's tree visibility and the fade channel.
- `src/Mech3/CraterShape.cs`, one crater as geometry: the 7-vertex rim at radius 20, the bowl under it, the footprint the no-overlap rule compares.
- `src/Mech3/CraterField.cs`, every crater a mission has carved, the 5-unit refusal that bounds the count, and the sink a round's impact reaches.
- `src/Mech3/TerrainCarve.cs`, subtracts the ring from the struck node's ground and lays the bowl in it, in a private mesh and a private trimesh.
- `src/Mech3/ClutterCull.cs`, counts and destroys the decorations inside a crater: a zeroed MultiMesh basis and a disabled RID-attached shape.
- `src/Mech3/PlaneBuilder.cs`, builds one aircraft from its GameZ subtree (shaded, backface-culled); `Repaint` re-liveries it in place.
- `src/Mech3/BodyTwins.cs`, a body cockpit's airframe twins for the flat pass and the stereo interior, and the per-frame pose copy both run.
- `src/Mech3/NodeFrame.cs`, a built node's transform in an ancestor's frame, the plane frame below a model root.
- `src/Mech3/CockpitTransplant.cs`, the rig's gauge table: the named gauge assemblies and the cut-loose sight glass moved onto the airframe in a body cockpit, or inside `cockpit1` otherwise.
- `src/Mech3/CockpitPlate.cs`, the head-and-shoulders plate behind the cockpit eye, selected by polygon, which the stereo interior leaves out.
- `src/Mech3/GunsightReticle.cs`, the stereo interior's gunsight reticle lifted off the sight glass and drawn collimated at infinity.
- `src/Mech3/RaceGhost.cs`, the race ghost's distance law, its shader line and the per-instance stamp that arms a race pilot's airframe.
- `src/Mech3/PaintScheme.cs`, one aircraft livery: pattern + 3 colours + 3 decals, parsed from vehicle.json or drawn at random.
- `src/Mech3/PatternLibrary.cs`, decodes the original's `.BM` paint patterns from the extracted ROF archive; `PatternsFor` lists a plane's liveries.
- `src/Mech3/PlanePainter.cs`, applies a `PaintScheme` to one aircraft: composites skins from the pattern's region masks, tints a mod's surfaces, swaps decals.
- `src/Mech3/DecalPixels.cs`, a player's own decal as 256x256 RGBA8 pixels, and the deflate it crosses the wire and the saved plane in, inflated only to exactly that size.
- `src/Mech3/MilitiaFits.cs`, the militia table read once against vehicle.json: each militia's pattern and the def it flies an airframe as, which paint and arm a bot seat.
- `src/Mech3/MilitiaPaint.cs`, each militia's paint pattern by display name, which is all a militia decides on Instant Action.
- `src/Mech3/PropParts.cs`, classifies prop/rotor nodes by name; spin axis + rate from the original anims (props Z, rotor Y).
- `src/Mech3/ControlSurfaces.cs`, classifies left/right aileron, elevator and rudder mesh nodes and their hinge axes (X ailerons/elevators, Y rudders).
- `src/Mech3/WingLights.cs`, the one source for wingtip nav lights: flare node names, glow texture, warm-amber colour, blink period.
- `src/Mech3/WorldBuilder.cs`, builds a chapter world: placed + partition subtrees, cloud deck, camera-anchored skydome, edge extender.
- `src/Mech3/WorldMerge.cs`, under Enhanced the static world's opaque surfaces sharing a node frame and material drawn as one mesh.
- `src/Mech3/MapEdgeExtender.cs`, rolling window of repeated border tiles and clutter continuing the world past the map edge, one per session.
- `src/Mech3/Clutter.cs`, stamps the boot-script clutter templates onto matching-textured terrain at the polygon's own UV lattice.
- `src/Mech3/ClutterActivation.cs`, draws each clutter stamp only while the world node it was stamped from is visible.
- `src/Mech3/ClutterInstances.cs`, a clutter kind's drawn instances: one MultiMesh, or under Enhanced one range-culled node per map cell, and under Rich its near model's cells or a building's city box and near variants.
- `src/Mech3/ClutterTemplates.cs`, the `templates.zrd` reader: each clutter decoration model's authored substitution table, scale range and fade distances.
- `src/Mech3/VegetationSidecar.cs`, the shipped per-chapter vegetation list in `CSVM/data/vegetation.json`: the Rich variation per listed model, the sets the texture picks stamp and the textures that grow ground cover, read with warnings, one chapter's entry written by the vegetation lab.
- `src/Mech3/VegetationMask.cs`, a chapter's vegetation brush mask over the world area, raw bytes beside the sidecar: sampled per listed stamp, painted by the lab's brush, and the density rule that keeps or drops a stamp under Rich.
- `src/Mech3/GroundCoverShells.cs`, the Ground Cover word's `shells`: stacked shells drawing grass tufts and crop rows over the sidecar's cover textures near the camera, never on a brush-mask texel at 0 (C1's landing strips).
- `src/Mech3/HangarFootprints.cs`, the floors of the rearm and Capture the Flag hangars and the chapter's listed buildings a mission stands, which every Rich vegetation layer keeps its clearance off.
- `src/Mech3/VegetationGround.cs`, the ground textures under a world point and the coplanar layer among them that takes stamps, what the vegetation lab's texture pick names.
- `src/Mech3/CanopyMask.cs`, where forest mass is drawn under Rich: a 32 m grid of canopy density, ground and tree-top height, baked from the Rich card stamps or from ground picked as painted canopy.
- `src/Mech3/CanopyClumps.cs`, forest mass under Rich on C1 and C3: cards of a few trees composed at load from the listed card textures, placed per canopy-mask cell at the cards' trees per area, taking over from the cards past 1000 to 1600 m and past the map edge; on C3, crowns cut from the painted jungle's own texture rising out of it past 700 to 1300 m, and 3D crown models inside 700 m that dither over to them. A species with a clump tile rendered from its model fills its share of the atlas with it.
- `src/Mech3/ClumpTile.cs`, a species' clump tiles and their sidecar, read from a model pack before the ones shipped beside the vegetation model, else none.
- `src/Mech3/GroundCover.cs`, the Ground Cover word's `cards`, the default under Rich: new-art grass tufts and crop rows on the sidecar's cover textures near the camera, placed on the ground's texture lattice, coloured and lit as the ground under them, built per 64 m cell as the cameras come near.
- `src/Mech3/VegetationModels.cs`, a listed card species' 3D look-alike under Rich, drawn on the card's own stamps near the camera and dithered over to the card across the 3D Scenery word's band, in the card's unlit shading graded to its colour; read from a model pack before the shipped GLB.
- `src/Mech3/CityModels.cs`, the Enhanced city under Rich: a building model's script-built hull file (a far box and near variants) read from `data/city_models/`, drawn over the building's stamps in place of its original mesh, which keeps its collision; the building seed in the stamp's custom data and the variant it picks.
- `src/Mech3/CityGround.cs`, the Enhanced city's block floor over a chapter's painted ground: the layout and floor images read from `data/city_models/`, each painted polygon's floor combination, and the world shader's floor arm keeping the paint in the street bands.
- `src/Mech3/CityDressing.cs`, the low, never solid dressing on the Enhanced block floor: each floor variant's slots from its layout, stood on the blocks the world shader draws that variant on, and drawn in cells through the city and vegetation model materials.
- `src/Mech3/CityHighway.cs`, the lanes of C5's highway deck: its paint's pieces chained into decks, each split carriageway one-way, and one closed loop per lane from open end to open end.
- `src/Mech3/CityTraffic.cs`, the cars driving the Enhanced city's streets and highway: closed paths round blocks and down streets and the highway deck with U-turns, cut into pieces whose cars the shader moves on the sim clock.
- `src/Mech3/VegetationVariation.cs`, one listed stamp's Rich variation: a texture-space jitter clamped into its triangle, a card mirror for the yaw, an instance-colour tint, on its own fixed stream.
- `src/Mech3/VegetationScatter.cs`, the remake's added stamps on a picked texture under Rich: a set's fixed scatter laid once per texture repeat on the triangle's own UV lattice, its count from the set's density a hectare, kept or dropped by the brush mask.
- `src/Mech3/ParallelRidges.cs`, a ridge-and-valley world's parallel ridges: one strike a world, asymmetric round-topped crests with saddles, noses and flank hollows over level floors that fall along the valleys, and the crest and floor lines read back for the world layers.
- `src/Mech3/GeneratedLines.cs`, a generated world's lines: a river routed along the valleys and through water gaps it cuts, its creeks, the regraded floors and carved beds, the bed ribbon drawn over the ground, a level lake behind a dam point, and the queries missions and lanes read.
- `src/Mech3/GeneratedRail.cs`, a generated world's rail line beside its river: the route, grade and earthwork, creek bridges, sidings, and viaduct and tunnel marks.
- `src/Mech3/ForestCover.cs`, where a generated world's forest stands: the lattice, the mask (`DensityAt`), the cut-overs and the bands per 3D Scenery word.
- `src/Mech3/GeneratedForest.cs`, the forest drawn: tiered trees, impostor stand-ins, the canopy surface, leaf litter, the measure tour.
- `src/Mech3/GeneratedTrack.cs`, the rail line drawn: the track ribbon and its earthwork skirts, sidings, girder bridges and their ground collider.
- `src/Mech3/GeneratedWater.cs`, the inland water over a generated world's lines and lakes: flowing ribbons with rapids, bars and riffles, lake sheets, and their water colliders.
- `src/Mech3/GeneratedStones.cs`, a generated world's stones under Rich: our own faceted rocks on the desert's rock material, crowding the quads beside rock, sparse on open ground under the density noise, none on bare ground.
- `src/Mech3/GeneratedSettlements.cs`, farmsteads, grain towns, pirate bases and fly-through barns laid on a world's survey grid as generated-model objects, their yards gravelled.
- `src/Mech3/GeneratedRoads.cs`, roads planned on a graph of nodes and links: corners rounded on a turn radius, Bezier eases, flared T junctions, drawn as ribbons of ground pieces whose picture runs along the road.
- `src/Mech3/GeneratedFarms.cs`, farm blocks along the lines of a generated world its profile names (valley floors, rivers, rails, section lines): irregular field strips of the profile's field grounds, hedges and lanes, cut into the ground mesh along their own sides, and farmsteads at a spacing.
- `src/Mech3/GeneratedCoalTowns.cs`, coal towns at a generated world's rail sidings (mine works, company houses, store, church, depot) and their spoil heaps raised into the ground.
- `src/Mech3/GeneratedCamps.cs`, a generated world's lumber camps and its pirate hideouts with a levelled dirt landing strip, at its cut-overs and valley floors or on open ground.
- `src/Mech3/GeneratedTrees.cs`, a generated world's shelterbelts and farmstead trees: rows along some section lines and round farms, dead trees at derelict yards, never solid, the stand-ins alone with Rich off.
- `src/Mech3/TakenGround.cs`, the one record on a generated world's grid of the ground its features took, which every later placer asks before it takes its own.
- `src/Mech3/GeneratedKits.cs`, the named layouts of generated models a biome profile picks from by share: farmsteads, camps, hideouts, mines, bases, barns and the roles of the towns.
- `src/Mech3/GeneratedModels.cs`, our generated models as destructible gamez objects: built at world build from their glTF files, a definition built in code registered on each, debris thrown and blast damage passed to neighbours.
- `src/Mech3/GeneratedEffects.cs`, our own explosion, fire, smoke and dust effects a generated model names in place of a chapter's: definitions built in code over our own sprites, pooled and played by the world-effects runtime.
- `src/Mech3/SetPieceKit.cs`, which of the set-piece files stand where along a viaduct, tunnel or dam span of a given length and ground.
- `src/Mech3/GeneratedMap.cs`, a generated world's map: each placed tile rendered top-down off-screen from the player's ground textures and cached in user data, laid out north up by the solved placements.
- `src/Mech3/BiomeProfile.cs`, a generated world's biome as data, `data/generated_tiles/<biome>_profile.json`: the borrowed chapter, the textures and plants its fixed ground kinds draw with, and the numbers its fields are tuned by.
- `src/Mech3/FogVolumes.cs`, the `fogvol.zrd` reader + the gamez `fvol*` volume census: what the ambient cloud field scatters, and where.
- `src/Mech3/Zrdr.cs`, the modding path's reader of unzbd's zrdr zip or folder + `ZrdrDict`, the key/[values…] view over a reader's list.
- `src/Mech3/GamePath.cs`, splits a path out of game data on `\` and `/` alike on every host, where `System.IO.Path` splits `\` on Windows only.
- `src/Mech3/LandingApproaches.cs`, a chapter's `landings.zrd` approach table resolved against the gamez: volume, attitude cone, speed band.
- `src/Mech3/Pickups.cs`, a mission's compact `pickups.zrd` sensor and radius table, the spheres the ladder switch tests against.
- `src/Mech3/MissionCutscenes.cs`, the animation names a mission's own `cutscenes\` reader files define: the authored mark of mid-mission choreography.
- `src/Mech3/AiNets.cs`, the chapter AI patrol nets: `ne0NNNNN` waypoint graphs, the `neindex` id to name table, tags and volumes.
- `src/Mech3/AiVolumes.cs`, `AiVolume`/`AiVolumeSet`: the activation, attack and return volumes both authors write, plus the overlay.
- `src/Mech3/RosterMarkers.cs`, grafts a roster block's authored marker scaffolding onto the rig its spawn built, and indexes it.
- `src/Mech3/VehicleDefs.cs`, the `vehicle.json` def index a roster spawn resolves a block against, and its airframe-node inverse.
- `src/Mech3/Maneuvers.cs`, the shared maneuver library (`zrdr/maneuvers.zrd`): timed attitude-step programs and their gates.
- `src/Mech3/CampaignSequence.cs`, the shared `cm_sequence.zrd` reader: the campaign's 24 flat mission entries and each one's storage address.
- `src/Mech3/EnemyGenerators.cs`, the mission `egen.zrd.json` reader: the enemy generators in their three authored shapes.
- `src/Mech3/Zeppelins.cs`, the mission `zeppelins.zrd.json` reader: each instance's motion, net, damage zones and cannons.
- `src/Mech3/InstantAction.cs`, `InstantActionDef` and its three producers: a chapter's file, `--ia=`, and the launchscreen wizard.
- `src/Mech3/AiSkills.cs`, `player.json`'s `ai_skill_parameters` endpoint pairs by rating, plus the aiv roster block accessors.
- `src/Mech3/Messages.cs`, the game's localized string table: the key→value map behind every `MSG_*` key, read from `strings.dll`.
- `src/Mech3/UiStrings.cs`, the original's UI string table by id: `langui` rows, with its placeholders converted for composite format.
- `src/Mech3/TgaImage.cs`, the engine-free TGA decoder behind the hangar's art, and the decoded-image type the art seam uses.
- `src/Mech3/PngImage.cs`, the engine-free PNG decoder behind the menus' `rimage` art, returning a `TgaImage` into the same seam.
- `src/Mech3/ArtImage.cs`, the one door menu art is loaded through: a path in, a decoded image or null out, decoder by extension.
- `src/Mech3/AirframeRegistry.cs`, every player airframe: the eleven stock ones in id order, then mods registered by string id with a stock parent.
- `src/Mech3/ModAirframes.cs`, a plane mod's `plane.glb` grafted into planes.zbd as an airframe of its own, drawn from the file.
- `src/Mech3/ModTint.cs`, a plane mod's livery tint: mask and detail map, and the per-texel composite of the scheme's three colours over its base texture.
- `src/Mech3/MarkerRig.cs`, a plane's firepoint/pylon/target rig from planes.zbd: plane-frame positions + co-located mounts; feeds `--dump-markers` and its `rig.json` template, body cockpit included.
- `src/Mech3/PlaneRig.cs`, one airframe's `rig.json`: moved markers, prop, surface and flare overrides and the cockpit section, validated loudly at load.
- `src/Mech3/PlaneRigPatch.cs`, applies a `PlaneRig` to the built plane before any marker read: moves and adds markers, stamps prop/surface overrides, picks flares.
- `src/Mech3/CompiledAnim.cs`, reader for the compiled `cam_anim`/`mis_anim` archives: anim defs, sequences/events, lazy SI-script pool.
- `src/Mech3/AnimDefs.cs`, the zrdr front-end: ANIMATION_DEFINITIONS reader files, normalized into one `AnimDefinition` model.
- `src/Mech3/AnimProgram.cs`, merges the compiled + reader defs for one mission, holds `startanims`, resolves SI-script slots.
- `src/Mech3/TextureCycler.cs`, runs the gamez material `cycle` flipbooks (water, surf, wakes) by swapping `albedo_tex`.
- `src/Mech3/WorldSounds.cs`, `SOUND_NODE` ambient 3D emitters (one pooled player per host node) + `PlayOneShot` for destruction/impact audio.
- `src/Mech3/WorldLights.cs`, packs the world's `LIGHT_STATE` point lights into the `csky_light_data` texture the fullbright world shader reads.
- `src/Mech3/MissionSetup.cs`, parses + applies the per-mission `.gw` interp script deciding which world entities a mission shows.
- `src/Mech3/InterpScripts.cs`, the engine boot scripts read from `interp.zbd` in the game files, looked up by script name.
- `src/Mech3/TextureZbd.cs`, the engine-free reader for `texture`/`rtextureN`/`rimage.zbd`: each texture's name, alpha class, flags and pixels, and `TextureSet`, one archive's records by name.
- `src/Mech3/GameZZbd.cs`, the engine-free reader for `gamez.zbd`/`planes.zbd` into the `GameZ` model.
- `src/Mech3/ZrdrZbd.cs`, the engine-free reader for `zrdr.zbd` into each reader file's list, with the lookup by name.
- `src/Mech3/ZrdrSet.cs`, one reader scope (root, chapter or mission) as the lookup every consumer reads, each read a fresh copy.
- `src/Mech3/AnimZbd.cs`, the engine-free reader for `cam_anim.zbd`/`mis_anim.zbd` into the `AnimArchive` model.
- `src/Mech3/AnimZbdEvents.cs`, the compiled anim archive's sequence-event payloads, for `AnimZbd`.
- `src/Mech3/AnimRuntime.cs`, the animation engine: bootstrap, live def instances, event dispatch, motions, conditions, lights, puffers, world effects.
- `src/Mech3/Anim/`, `AnimRuntime`'s motion value types and bind-census enums, split into their own namespace for size; the dispatch-axis modules share it.
- `src/Mech3/Anim/MotionSet.cs`, the live motion collection: registration and eviction, the per-frame sweep, and the predicates the runtime asks it.
- `src/Mech3/Anim/EmitterDirector.cs`, every `PUFFER_STATE` emitter's life on one runtime: start, the four stops, prewarm, respawn, follow and census.
- `src/Mech3/Anim/SoundChannel.cs`, one runtime's `SOUND_NODE`/`SOUND` events: the pooled ambient emitters, the one-shot player, and the late-failure census.
- `src/Mech3/Anim/LightChannel.cs`, one runtime's `LIGHT_STATE`/`LIGHT_ANIMATION` events: the live point-light table, the tween, the `WorldLights` submission.
- `src/Mech3/Anim/PoseChannel.cs`, one runtime's object-pose and visual events: the pose helpers, the opacity/fade machinery and the motion-builder role.
- `src/Mech3/Anim/DestructibleDamage.cs`, one runtime's destructible damage and death: the HP spend, damage stages, the death burst and swap, carry, reset and pool sync.
- `src/Mech3/Anim/OpacityWriter.cs`, a subtree's per-instance opacity: the instance parameter and the translucent twin override, never a shared-material edit.
- `src/Mech3/Anim/NameResolver.cs`, name to node resolution: the index, wildcard matcher, scope tier chain, symbol authority, anchors and the bind census.
- `src/Mech3/Anim/CutsceneFastForward.cs`, the rate one cutscene episode's own definitions run at while the player holds a key through a scene that offers no skip.
- `src/Mech3/Anim/RangeGateAuthority.cs`, which machine answers a `PLAYER_RANGE` gate: the host for one whose call closure raises a `CALLBACK`, each machine for the rest.
- `src/Mech3/SequenceRunner.cs`, the engine-free sequence interpreter (event clock, LOOP, IF/ELSEIF, WAIT_FOR_COMPLETION) behind the `ISequenceHost` seam.
- `src/Mech3/DestructibleRegistry.cs`, live per-instance HP for `HEALTH>0` anim defs, one pool per `(def, anchor)`; `Resolve` maps a struck collider back.
- `src/Mech3/ScriptedPath.cs`, resolves an authored waypoint path (`pp1` → the gamez `pp1_aipath` subtree) into ordered world-space waypoints.
- `src/Mech3/WorldPartitionGrid.cs`, which gamez nodes a world-space XZ rectangle covers, off the World node's own cell table; the area verb's selector.
- `src/Mech3/WorldSession.cs`, builds a chapter world and binds its `AnimProgram`, from load through the sound prewarm; `Options` is the whole caller seam.
- `src/Mech3/PufferState.cs`, one decoded `PUFFER_STATE` block, the authored emitter state an effects renderer reads.
- `src/Mech3/SubtreeBounds.cs`, a built subtree's world-space extent from its own meshes, skipping a tool's overlay drawings.
- `src/Mech3/AircraftStage.cs`, stages the aircraft-archive subtrees a cutscene animates into a chapter world's node table, at that chapter's pointer base.
- `src/Mech3/SessionArchives.cs`, opens the five archives a chapter build needs and the matching `WorldSession.Options` lifetime flags, per `ArchiveIntent`.
- `src/Mech3/DecodeCache.cs`, the opt-in store of decoded, read-only world inputs keyed by chapter or by chapter and mission, so one chapter built many times is decoded once.
- `src/Mech3/EmptyStage.cs`, the `--stage=empty` test stage: a collidable ground plane under a code-generated grid, standing in for a chapter world.
- `src/Mech3/WavFile.cs`, pure-C# WAV parser + MS ADPCM→PCM16 decoder (the game's format; Godot can't load it).
- `src/Mech3/WavCues.cs`, a WAV's RIFF `cue ` chunk as ascending times in seconds, the marker clock the briefing narration's reveal script waits on.
- `src/Mech3/SoundZbd.cs`, the engine-free reader for `soundsh`/`soundsl.zbd`: each WAV keyed by today's zip name, read on demand.
- `src/Mech3/SoundArchive.cs`, WAV lookup over the launch's `SoundZbd` (or a sounds extraction) → cached stream (forward loop when LOOPED), a sound pack's file standing in under Enhanced Sound.
- `src/Mech3/SoundFalloff.cs`, the original's positional gain law: a distance, a `RANGE` pair and a `VOLUME` to decibels, pure and engine-free.
- `src/Mech3/MusicPlayer.cs`, the state-driven score: one 2D streaming channel for menu, cabin and mission, with the decoded battle hold.
- `src/Mech3/MissionRadio.cs`, the mission radio queue: the non-positional voice channel the campaign's objective callouts, VO dialogue chains and combat voice lines speak on.
- `src/Mech3/LateStart.cs`, engine-free: the clip and offset a run of back-to-back clips stands at when started late.
- `src/Mech3/SoundDefs.cs`, sounds.json parser: SETS `snd_*` → `SoundDef`; `LoadGroups` → the weighted-random `SOUND_GROUPS` + their dialogue chains.
- `src/Mech3/CombatVoice.cs`, the combat-voice chain: roster `accentID` → `voice.zrd` pool → pilot VO id → clip defs, plus the mission's voice prewarm set.
- `src/Mech3/Anim/TemplateStage.cs`, the effect-template stage as one module: pool-slot arithmetic, placement and following, copy identity, reveal and retire.
- `src/Mech3/EffectCycles.cs`, the `EFFECTS` block of the shared `effects.zrd`: the second source of animated material cycles.
- `src/Mech3/SurfaceRegistry.cs`, the original's surface-name registry: a material's `soil` id to its name, and the direction back.

### `src/Flight/`, the flying aircraft

The plane as a flying, shooting, damageable thing, plus its HUD and stunt mode. Reads plane stats
from the extracted zrdr; owns the arcade physics and everything drawn over the pilot's view. Eight
sub-namespaces, one folder each. `Airframe`, `Weapons` and `Ai` name each other; `Camera` names
only `Airframe`, and nothing else in `Flight` names `Hangar` (the family order's within-family
rows).

**`Flight.Airframe`**, the flying node, its physics, collision, damage and the weapon-effect registries it carries.

- `src/Flight/Airframe/PlaneStats.cs`, typed per-plane stats from vehicle/engines/player.json: dynamics, engine sound, destroyable parts.
- `src/Flight/Airframe/PlaneRoster.cs`, pure display-name lookups: an aircraft's readable name from its stats, and a humanized scenario name.
- `src/Flight/Airframe/ZeppelinBroadside.cs`, the pure broadside law: the decoded side arc, the per-cannon deploy machine and re-fire timer, the lead and gasbag picks.
- `src/Flight/Airframe/ZeppelinDamage.cs`, the pure zeppelin kill arithmetic: the survivor count over the `healthy` list, the engine recount, the gasbag gate, stages.
- `src/Flight/Airframe/ZeppelinMotion.cs`, the kinematic zeppelin motion law: forward-only net flight under the record's limits, the eased steer law, the stop approach.
- `src/Flight/Airframe/ZeppelinReplica.cs`, a network guest's zeppelin: the original's chase onto the host's dead-reckoned samples.
- `src/Flight/Airframe/FlightReentryLatch.cs`, flight's consumed-input latch: a control still held when flight regains input reads as released on every command it is bound to.
- `src/Flight/Airframe/DisablingIntensity.cs`, the decoded `SONIC`/`FLASH` intensity plateau and `FLASH`'s facing test, on squared distances; feeds wash and stun.
- `src/Flight/Airframe/SmokeScreens.cs`, the smoke screen's stun trap: the world's active screens walked over the roster each sim step, the cone rule, the wash cadence.
- `src/Flight/Airframe/BeeperTags.cs`, the beeper's paint and the seeker's pick: the world tag list with its countdown and tail, the tagging gate, the selection rule.
- `src/Flight/Airframe/HaltReason.cs`, why the clock is stopped; the clock advances only when no reason is set.
- `src/Flight/Airframe/PhysicsConstants.cs`, `NomGravity`, the single `nom_gravity` value the flight model and its tests share.
- `src/Flight/Airframe/FlightModel.cs`, the arcade velocity-vector flight physics: thrust/drag/gravity/lift, stall, calibrated control rates.
- `src/Flight/Airframe/StickRamp.cs`, the keyboard stick as an accumulator: a held key ramps the axis at 2.5/s, release or reversal drops it to centre in one frame.
- `src/Flight/Airframe/MouseFlight.cs`, the mouse as a stick: a cursor offset over the pane per axis, each deadzoned and rescaled, plus the autogyro exchange; engine-free.
- `src/Flight/Airframe/AssistedFlight.cs`, the Assisted scheme's law: stick as a turn and a climb against the horizon, flown by the surfaces into the plant; engine-free.
- `src/Flight/Airframe/AnalogAxes.cs`, the pad share of the flight command through the pad curve and the flight-stick share linear, plus the lever read that releases on an unplugged stick.
- `src/Flight/Airframe/PropAnimator.cs`, spins the collected prop/rotor discs about their local axes, throttle-scaled (idle floor 0.4); `--fly` only.
- `src/Flight/Airframe/ExhaustSmoke.cs`, the original's code-built exhaust trail: near-black smoke whose strength charges from the commanded lever running ahead of the live one.
- `src/Flight/Airframe/FuelTank.cs`, the flown tank: burns with the lever, and a dry one freezes the throttle lever where it stands. Engine-free.
- `src/Flight/Airframe/ControlSurfaceMix.cs`, the decoded control-surface angle solver: three stick channels into six clamped slots, smoothed at 2/s. No scene node.
- `src/Flight/Airframe/ControlSurfaceAnimator.cs`, poses ailerons/elevators/rudders from those slot angles; `--fly` only.
- `src/Flight/Airframe/WingLightBlinker.cs`, blinks the wingtip flares for about a frame every 1.5 s, reset off on respawn; `--fly` only.
- `src/Flight/Airframe/NitroSystem.cs`, the nitro boost lifecycle: the decoded tank, one-shot engage, cutoff, gates and animation edges, engine-free.
- `src/Flight/Airframe/Headlight.cs`, the Enhanced-only headlight: the pilot's switch, its tap/hold split with the view cycle, and the lazily built `SpotLight3D` at the nose.
- `src/Flight/Airframe/PlaneCollider.cs`, derives up to 8 plane-frame convex collision hulls from the built model's triangles, with no per-plane data.
- `src/Flight/Airframe/AutoWreck.cs`, a plane mod's wreck pieces and fire anchors cut from its own mesh by damage zone, when its model ships none.
- `src/Flight/Airframe/ConvexHull.cs`, an engine-free convex hull over a point cloud: vertices, faces, thickness padding and the point-distance query.
- `src/Flight/Airframe/CollisionLayers.cs`, the named physics layers (world / aircraft): the one place a layer bit is assigned a meaning.
- `src/Flight/Airframe/CollisionDamage.cs`, the original's collision arithmetic: the severity cosine, the damage pair's terms, the camera kick, and the grace windows.
- `src/Flight/Airframe/AircraftBody.cs`, the flying plane's physics body: the shared `PlaneCollider` hulls on the aircraft layer; struck shape → part name.
- `src/Flight/Airframe/IWorldQuery.cs`, the one seam onto the live physics world: a shape swept along a motion, a ray, and a standing overlap test.
- `src/Flight/Airframe/GodotWorldQuery.cs`, the only adapter over `DirectSpaceState`; implements `IWorldQuery`.
- `src/Flight/Airframe/GroundShadowLaw.cs`, the aircraft ground shadow as a pure rule: direction, both fades, footprint scale, derived colour, spread and ramp.
- `src/Flight/Airframe/GroundShadowSilhouette.cs`, one caster's shape: the aircraft's own triangles rasterised top-down into its 64x64 coverage texture every frame.
- `src/Flight/Airframe/GroundShadowPass.cs`, the per-frame pass that draws it: a modulating quad per aircraft per audience over the ground a downward ray finds, the player's shape going to the pane whose pilot flies it, original graphics mode only.
- `src/Flight/Airframe/ContactReport.cs`, one detected contact as a value: impact, normal, struck part, collider name, stop fraction, and whether it was an aeroplane.
- `src/Flight/Airframe/ContactOutcome.cs`, what a contact costs the striker: fate, the damage pair, the charged zone, the push-out, and the struck-aircraft instruction.
- `src/Flight/Airframe/AircraftContactResolver.cs`, the decoded contact rules for one aircraft: the damage pair, the fate and the un-embed loop, holding no node.
- `src/Flight/Airframe/AircraftContactSweep.cs`, contact detection for one aircraft: the hull sweep, the AI probe rays and the centre ray, each into one `ContactReport`.
- `src/Flight/Airframe/AircraftLifecycle.cs`, the states one aircraft moves between and the spawn timers; every transition reports what the node must then perform.
- `src/Flight/Airframe/RespawnRule.cs`, a seat's respawn rule: the mode's named choice, which the wire may only tighten and a swap carries.
- `src/Flight/Airframe/PlaneDamage.cs`, the decoded damage ledger: per-part pools plus the whole-vehicle pair, the armour-first take-hit flow, and the kill rule.
- `src/Flight/Airframe/DamageVisuals.cs`, flips the torn-skin `pdpN` panels (paired by mesh position) at the data's injure thresholds, plus fire trails.
- `src/Flight/Airframe/AircraftPresentation.cs`, what one aircraft shows and sounds like beyond its model: audio, wobble, animated parts, smoke and speed cues, livery, damage visuals.
- `src/Flight/Airframe/AircraftWeapons.cs`, one aircraft's weapons: the loadout, the pool it fires into, ordnance, smoke screens, turrets and the fire-control machine.
- `src/Flight/Airframe/CrashRig.cs`, one aircraft's crash rig: the runtime its crash and destroy defs play on, its deferred build, and a respawn's undo.
- `src/Flight/Airframe/CraterGate.cs`, whether a round's ground strike asks for a crater: the original's `CAN_MODIFY` rule and the remake's carve option, as one `CraterAsk`.
- `src/Flight/Airframe/EffectCatalogue.cs`, the name tables saying which authored anims are playable effects, and the anchor roots both effect binds stage from.
- `src/Flight/Airframe/SurfaceDefTable.cs`, one of the original's per-surface anim-def vectors and the cascade that indexes it with a struck material's surface id.
- `src/Flight/Airframe/DamageLab.cs`, the `--damage` and F19 slider panel: one slider per part, driving a parked plane's visuals or the flown plane's real ledger.
- `src/Flight/Airframe/FlightController.cs`, the flying-aircraft node: input → FlightModel → transform, weapons, collision, crash and respawn.
- `src/Flight/Airframe/FlightControllerBuild.cs`, FlightRoster's internal, write-once construction handoff for a controller before tree attachment.
- `src/Flight/Airframe/PropellerSlot.cs`, one aircraft's propeller slot: the spinning discs or the stopped blade, and the engine-out, death and spawn edges that move it.
- `src/Flight/Airframe/IFlightInputSource.cs`, the seam a sim step reads this frame's pilot intent through; `Bind` resolves one of its three adapters once per aircraft.
- `src/Flight/Airframe/SeatWiring.cs`, what a session wires into a seat: its devices, HUD parent, pause, starting view and four process-wide controls.
- `src/Flight/Airframe/SeatControls.cs`, one seat's keymap and device readers: the latched commands, selectors, attitude axes, commanded lever and lab orbit.

**`Flight.Weapons`**, fire control, the projectile pool, targeting and turrets.

- `src/Flight/Weapons/WeaponDefs.cs`, typed reader over `weapons.json` `BALLISTICS`: 48 `WeaponDef`s; inspect with `--dump-weapons`.
- `src/Flight/Weapons/Loadout.cs`, `stock_loadouts.json` reader + `Bind` to a built plane: gun groups + hardpoints, markers→muzzle nodes; `--dump-loadout`.
- `src/Flight/Weapons/LoadoutChoice.cs`, one pilot's slot-keyed edits to a fit, plus the Ammo Selection screen's two authored dropdown rosters.
- `src/Flight/Weapons/WeaponBench.cs`, the world-less 48-weapon mount-and-fire pass check behind `--weapon-test` and `weapons-fire`; fires the whole `ForRig` rig.
- `src/Flight/Weapons/FireControl.cs`, the engine-free fire-control state machine: trigger edges, fire clocks, ammo draw-down, both selectors, the dry cues.
- `src/Flight/Weapons/AimAssist.cs`, the gun aim assist: the per-muzzle slot state and catch-up pass, the intercept solver, the candidate scan, the launch scatter.
- `src/Flight/Weapons/TargetRef.cs`, the player-targeting abstraction: one value over every selectable thing, wrapping an `AimCandidate` and adding class and label.
- `src/Flight/Weapons/TargetPool.cs`, the player's classed candidate pool: the three cycles of `TargetRef`, rebuilt from scratch off the aim assist's own lists.
- `src/Flight/Weapons/TargetSelection.cs`, the sticky player selection: owns a `TargetPool`, sorts the decoded cycle order, re-finds by entity, carries every action.
- `src/Flight/Weapons/SeatTargeting.cs`, one human seat's targeting input: the per-frame scan into its selection, the targeting keys, the spyglass toggle and `--target=`.
- `src/Flight/Weapons/TurretDefs.cs`, typed reader over `ai.zrd`'s `TURRET` section: 42 `TurretDef`s, carried/standalone split, arcs, duty cycle, weapon block.
- `src/Flight/Weapons/TurretController.cs`, one turret gunner, carried or emplaced: acquire, intercept, arc clamp, bounded slew, duty cycle, fire into the shared pool.
- `src/Flight/Weapons/ISurfaceVehicles.cs`, the flight side's read of a mission's built surface hulls: the aim and target-scan candidates, and the list a proximity fuse measures.
- `src/Flight/Weapons/SurfaceGunMount.cs`, a `mode ship` hull's gun mount: the elevation guards, the 4.0/s slew, and the residual measured against the raw lead.
- `src/Flight/Weapons/Ballistics.cs`, the VELOCITY/ACCELERATION/GRAVITY integration step, shared by `ProjectilePool` and the reticle's projected impact point.
- `src/Flight/Weapons/TanglerChoke.cs`, the choker's engine-dead duration and the `ENGINE_DEAD` globals it reads; the squared-over-raw radius mismatch, reproduced.
- `src/Flight/Weapons/ImpactOutcome.cs`, what a weapon×surface hit should do (effect, sound, stand-in, damage) as a value; `Resolve` is pure and engine-free.
- `src/Flight/Weapons/Projectile.cs`, `ProjectilePool`, the weapon-fire subsystem: ballistics, guidance, fuses, the hit ray, tracers, impact and splash damage.
- `src/Flight/Weapons/ProjectileFlyoutAnim.cs`, `ProjectilePool`'s `FLYOUT MODEL_ANIMATION` half: every ordnance round runs its own def on the sequence interpreter.
- `src/Flight/Weapons/IncomingFire.cs`, `--incoming`: the incoming-fire test rig, a phantom shooter on each player's six, so the cues are reachable without an AI gunner.
- `src/Flight/Weapons/MissionTargets.cs`, mission `targets.json`: target key to its objective display keys, plus the marker flags a mission starts with.
- `src/Flight/Weapons/ObjectiveTarget.cs`, one target-directive argument: a bare node name or an authored parent/child path, keyed by the joined path.
- `src/Flight/Weapons/ObjectiveSite.cs`, one live objective site as targeting sees it: the flagged node, its two marker label lines, and where it is this frame.
- `src/Flight/Weapons/PylonOrdnance.cs`, the rockets under the wings: one FLYOUT-model body per loaded pylon, hidden as its ammo depletes; `--fly` only.
- `src/Flight/Weapons/GlidebombModel.cs`, the career glidebomb's own model: built from its glTF file, wings folded on the pylon and unfolding in the fall, the glide wobble and trail.
- `src/Flight/Weapons/BombRing.cs`, the bomb sight: a ground ring where a drop now would land, from the same fall the bomb flies.
- `src/Flight/Weapons/SweepCadence.cs`, the original's alternate-step collision sweep: which sim steps sweep, and the skipped step's motion carried into the next one.

**`Flight.Ai`**, the AI pilot, its laws and voices, and the surface hulls driven by the scripted-path follower.

- `src/Flight/Ai/SurfaceVehicle.cs`, one built hull: the scripted-path follower over its patrol net, the wake and injure anims, and the pool a hit reaches.
- `src/Flight/Ai/SurfaceGunner.cs`, a hull's own gun: the non-jet acquisition, the 20 s target hold, the mount, and the fire decision on the def's authored tuple.
- `src/Flight/Ai/AiPilot.cs`, the non-player `FlightModel` driver: standing orders, patrol, gunner, escort and mode machine into one `FlightInput` per sim step.
- `src/Flight/Ai/AiRearmOrder.cs`, a bot's rearm standing order: the rockets-out and hull trigger, the bay's open side, the gate and the final leg through a base, and the hand-back.
- `src/Flight/Ai/AiControlLaw.cs`, the original's own AI steering law: an aim point, its velocity and one of four decoded tables into stick and throttle lever.
- `src/Flight/Ai/AiEscort.cs`, the formation-escort law a netless `mode wingman` flies: leader and target snapshots into one station point and its velocity.
- `src/Flight/Ai/AiModeMachine.cs`, the nine-mode AI state machine over the engine's own mode vocabulary, with the steady-hand and sixth-sense reaction rolls.
- `src/Flight/Ai/AiGunner.cs`, the AI's forward-gun gunnery: the intercept lead, the quick-draw cone and engagement window, the traverse clamp, the scatter.
- `src/Flight/Ai/AiRocketeer.cs`, the AI's ordnance employment: the per-pylon gates, an aim cosine tighter than the gun's, the lockout, the per-pylon lead solve.
- `src/Flight/Ai/AiVoiceDispatcher.cs`, the combat-voice trigger dispatch: the talker roll, the bearing halving, the broadcast election, the damage tiers.
- `src/Flight/Ai/AiTargetRanking.cs`, the decoded target-ranking formula, minimised over weight, distance and objective bias, the deconfliction pick, and the two-scorer selector.
- `src/Flight/Ai/GunnerAcquisition.cs`, the AI gunner's target acquisition: the decoded hold, the four-pool ranked sweep and the gasbag ordnance gate.
- `src/Flight/Ai/AiWeaponsDrive.cs`, the AI's per-tick weapons drive: the gunner's acquisition and lead solve, then the rocketeer's pylon walk on the same target.
- `src/Flight/Ai/DeathmatchBotObjective.cs`, where a Deathmatch bot with no target flies: the nearest live enemy aircraft at any range.
- `src/Flight/Ai/CtfBotObjective.cs`, a Capture the Flag bot's order each step: carry home, chase the carrier, take a floating flag, defend or attack.
- `src/Flight/Ai/StuntBotObjective.cs`, a stunt race bot's way round the course: steer for the next zone, run it on its ribbon, fluff by tier.
- `src/Flight/Ai/StuntBotFlyer.cs`, a stunt race bot's hands between gates (#322 prototype): a proportional law flying the bridge to the next gate's line.
- `src/Flight/Ai/ZvzBotObjective.cs`, a Zeppelin vs Zeppelin bot's target each step: its hull's attacker, its pursuer, then the other hull's parts by loadout.
- `src/Flight/Ai/PursuitQuarry.cs`, the flight law's one-step snapshot of the standing target of any class: an aircraft, a turret or a zeppelin part.
- `src/Flight/Ai/AiNetFollower.cs`, walks an `AiNet` patrol graph as waypoints, nose-picked edges and along-leg arrival; shared by `AiPilot` and `ZeppelinMotion`.
- `src/Flight/Ai/ManeuverExecutor.cs`, plays one library maneuver's attitude-step program as `FlightInput` per sim step, for the `evasive maneuver` mode.
- `src/Flight/Ai/AiEngineAudio.cs`, an AI aircraft's positional engine loops and the 2000-unit cull.
- `src/Flight/Ai/AiWeaponAudio.cs`, an AI aircraft's positional gun loop and dry cue, culled at the margin the sound manager leaves over each cue's authored audible distance.
- `src/Flight/Ai/PathFollower.cs`, the second movement law: a placed vehicle driven along an authored waypoint path instead of through the flight model.

**`Flight.Camera`**, the views, the pane rig and the observation cameras.

- `src/Flight/Camera/ShakeDefs.cs`, typed reader over shakes.json: the six shake-oscillator sources (law + per-source magnitude term).
- `src/Flight/Camera/CamParams.cs`, one aircraft's camera tuning from `camparam.json`: `default` plus its own block, keyed by DISPLAY name. Only `Dist` is applied.
- `src/Flight/Camera/PilotViewMode.cs`, the three selectable views (Chase/Cockpit/Nose = camera modes 0/6/7) and `PilotView`, the pure rules over them.
- `src/Flight/Camera/CameraController.cs`, the flown plane's camera: chase, numpad fixed views, look-behind, the selected view mode and the lab's held-airframe orbit.
- `src/Flight/Camera/StaticCameras.cs`, the crash, death and flyby cameras: one placement law, one terrain clearance, and the flyby's watch-and-switch re-site.
- `src/Flight/Camera/HeadLook.cs`, the pilot's head in a first-person view: snap directions, free-look, the centre key and the smoothing to the shown angles.
- `src/Flight/Camera/SeatLook.cs`, one seat's look controls read into the head, their scripted twins, the chase view's stick swing and the Auto Head Turn option.
- `src/Flight/Camera/OpentrackReceiver.cs`, opentrack's UDP head-tracker output on a loopback port: the 48-byte datagram parser and the shared receiver the cockpit head aims by.
- `src/Flight/Camera/MouseCapture.cs`, the mouse a flying seat captures: relative motion into a virtual cursor confined to the pane, the capture guard and what a board restores.
- `src/Flight/Camera/SeatMouse.cs`, the desktop mouse one flight seat holds: the mode write and release, the stick's cursor offset and head-look's pan travel.
- `src/Flight/Camera/Spyglass.cs`, the spyglass's decoded rules, engine-free: the fog-derived range gate with its engage/release pair, the framing field of view, and the camera pose.
- `src/Flight/Camera/SpyglassView.cs`, the spyglass picture: a square `SubViewport` on the shared world with a camera of its own, one per pane, rendering only while it is aimed.
- `src/Flight/Camera/SpyglassSun.cs`, the spyglass discs' shadowless copy of the sun under Enhanced, on a layer only the disc cameras draw.
- `src/Flight/Camera/SpectatorCamera.cs`, the `--freecam`/`--anim-lab` observation camera: RMB-look plus WASD/QE, no roll; `Frame`/`FollowNode` track an object, `LookFrom` aims it from a point.
- `src/Flight/Camera/OrbitLock.cs`, the re-lock rule behind that key: nearest first, then outward, engine-free.
- `src/Flight/Camera/PlaneShake.cs`, the plane wobble: the seven component blocks (gunfire buzz, hit rocks, overspeed rattle, contact, nitro engage) summed and rendered as a rotation of `ShakePivot`.
- `src/Flight/Camera/PlayerRig.cs`, one rendered view's state: camera, SubViewport, HUD parent, visual layer, controller, own sky/deck/puffs.
- `src/Flight/Camera/XrMount.cs`, where a headset's tracking origin sits per view: the seat in first person, the rigid chase, a static camera's held heading, heading only for any other camera.
- `src/Flight/Camera/LevelChase.cs`, the flat Assisted views' level frame (chase and cockpit): the aircraft's forward without bank, over the top of a loop, rolling to the other level past knife-edge at a capped rate.
- `src/Flight/Camera/XrRig.cs`, the VR seat: the XR origin and tracked head, the pane they fly, the per-frame placement and the recenter.
- `src/Flight/Camera/XrSimEyes.cs`, the `--xr-sim` stand-in's eyes: the pinned head, each eye's view transform and its symmetric projection.
- `src/Flight/Camera/OrbitCamera.cs`, the static inspection view's orbit camera: orbit, zoom and AABB framing over a camera it does not own.

**`Flight.Hud`**, everything drawn over the pilot's view, and the cockpit.

- `src/Flight/Hud/TargetHud.cs`, the per-pane targeting HUD: the selected target's bracket and label, the spyglass disc and its gates, the nearest-hostile fallback, the F16 / `--debug-markers` every-aircraft overlay.
- `src/Flight/Hud/WeaponCursor.cs`, `FireControl`'s internal ammo-slot index math (`NextArmed`/`NextSelectable`); nothing else calls it.
- `src/Flight/Hud/CockpitVisibility.cs`, the per-mode hiding of the pilot's OWN plane in first person, from that pilot's pane alone; `Rules` is pure, `Bind`/`Apply` write it onto a built model.
- `src/Flight/Hud/CockpitReseat.cs`, the Cockpit view's copies of the wingtip lights and prop discs, seated on the interior's own fins and nacelles, and the open-air lights it hides (remake-only).
- `src/Flight/Hud/FirstPersonDressing.cs`, what a pilot's own aircraft wears in first person, frame by frame: the body hide, the interior pass and the panel needles.
- `src/Flight/Hud/CockpitOverlay.cs`, the shipped cockpit pass: the interior drawn in a `SubViewport` world of its own, composited under the HUD; one per player, `--no-cockpit-pass` opts out and a stereo session builds none.
- `src/Flight/Hud/XrCockpit.cs`, the cockpit interior, or a body cockpit's panel and airframe twins, under the stereo path: top level at the world origin in the XR origin's frame, so float32 rounds it below a pixel at any distance.
- `src/Flight/Hud/VrCockpits.cs`, the `vr_cockpits.json` reader: per plane, a factor on the interior's mount scale and the seated eye's offset.
- `src/Flight/Hud/XrCockpitTuner.cs`, the `--xr-tune` lab: live nudges of the flown plane's VR interior scale and eye offset, a readout on the HUD panel, a save into `vr_cockpits.json`.
- `src/Flight/Hud/VrCockpitTuning.cs`, the tuning lab's engine-free step arithmetic, readout text and `vr_cockpits.json` writer.
- `src/Flight/Hud/XrMarkers.cs`, the flight markers in a stereo session: the flat HUD's drawings on cards at their world points, and off-view ones on a ring on the head.
- `src/Flight/Hud/XrMarkerLaw.cs`, the stereo markers' geometry, engine-free: a reference pixel's angle, the ring's cone and bearing, a card's facing, the ring's spyglass disc.
- `src/Flight/Hud/XrSpyglassDisc.cs`, the spyglass picture in a stereo session: one mono picture on a disc on the head ring inside the selection's arrow.
- `src/Flight/Hud/XrHudPanel.cs`, the cockpit-locked HUD panel in a stereo session: the pane's flight chrome laid out on a 1440p surface, shown on a quad in the XR origin's frame.
- `src/Flight/Hud/XrHudPanelLayout.cs`, the HUD panel's geometry, engine-free: its surface, pose on the first-person axis, size and placement.
- `src/Flight/Hud/WorldMark.cs`, one marker a flat HUD draws at a world point, as data: what the flat pane projects and a stereo session places.
- `src/Flight/Hud/CockpitGauges.cs`, the 3D instrument panel inside `cockpit1`: needles, horizon ball, belts and lamps, driven off `GaugeCluster`'s state.
- `src/Flight/Hud/WarningShotCue.cs`, the decoded incoming-fire shield (player.json `warning_shot_*`): which gun rounds on the player are discarded, and which tell.
- `src/Flight/Hud/CanopyHoleCue.cs`, the decoded canopy-glass cadence: which interval of gun hits opens one of the five `bullethole_anims` holes, and so sounds `window_hit_sg`.
- `src/Flight/Hud/HudMetrics.cs`, the one rule for HUD sizing: window height / 1440, damped by `sqrt(paneH/windowH)` for splitscreen.
- `src/Flight/Hud/HudFont.cs`, the game's own 5px HUD bitmap font, auto-segmented from the `rimage` records `5pointhud*`; `--hud-font-test` proves it.
- `src/Flight/Hud/HudFontTest.cs`, the `--hud-font-test` overlay: a known string in both variants, with a rule marking the width `Measure` reports.
- `src/Flight/Hud/ImpactReticle.cs`, the gun aiming pipper: 0.5 s of the selected group's flight along the nose (the original's own rule), projected each frame.
- `src/Flight/Hud/EdgeMarker.cs`, the off-screen marker's placement rules, engine-free: on-screen test, behind-mirror, edge clamp, and the o'clock bearing.
- `src/Flight/Hud/MarkerDraw.cs`, the world marker's drawing primitives: reticle, edge arrow, centred text block and its clamped variant, marker blue and shadow; text drawn through the canvas item, so a suite can draw a HUD frame.
- `src/Flight/Hud/HudMessages.cs`, the centred HUD message stack a kill, a crash and the mission clock post into: four slots, one colour and five seconds each.
- `src/Flight/Hud/OrderPad.cs`, what the career captain's order d-pad shows: up or not, the standing order's glow, a given order's flash, the direction pressed.
- `src/Flight/Hud/OrderPadHud.cs`, the order d-pad drawn in the lower left beside the left dial column, its labels at the arms the pad binds.
- `src/Flight/Hud/RelaunchHud.cs`, a downed career captain's relaunch offer and spare plane list, on the message layer the crash camera leaves up.
- `src/Flight/Hud/PromptLine.cs`, a control prompt's own centred line, three tenths of the way down the pane in the landings rig's pale yellow: the auto-dock offer and the respawn prompt.
- `src/Flight/Hud/FlightChat.cs`, one machine's in-flight chat, engine-free: the panel's five lines and ten seconds, and the entry a pilot types into.
- `src/Flight/Hud/ChatPanel.cs`, one pane's drawing of the in-flight chat at the top left in the original's green, the entry in the typing pane.
- `src/Flight/Hud/SpeedCue.cs`, chapter-authored pale smoke wisps emitted 60 m ahead of each player, density selected by camera altitude.
- `src/Flight/Hud/ScreenSize.cs`, screen-space sizing for world sprites: the pixel-floor inversion, and the nearest-viewer floor one shared mesh takes.
- `src/Flight/Hud/CompassTape.cs`, the top-centre heading tape from the game's own HUD textures, drawn as a cylindrical drum seen edge-on.
- `src/Flight/Hud/GaugeCluster.cs`, the cockpit dials as HUD (altimeter/speedo/damage + gun/missile), geometry from the plane's `gauges` subtree.
- `src/Flight/Hud/ThrottlePlate.cs`, the optional throttle plate beside the speedometer, drawn from two SVGs at the pane's own size.
- `src/Flight/Hud/HudLayoutPlacement.cs`, where a HUD layout puts the dial columns, compass tape and throttle plate on a pane: the original's own rectangles, the Sides preset, and the editor's drop.
- `src/Flight/Hud/HudLayoutEditor.cs`, the HUD layout editor (Shift+F2): the halted view with the HUD over it, each element dragged or nudged, Enter saving the Custom layout.
- `src/Flight/Hud/FlightHud.cs`, everything one pane draws for its pilot, fed one per-frame state struct; the controller's seven HUD collaborators live here.

**`Flight.Modes`**, stunt flying, Dogfight and the pause state.

- `src/Flight/Modes/DangerZoneRibbon.cs`, one `dzpathN` route as a metre-parameterised spline with lanes, a pilot's cursor on it, and the rail integrator.
- `src/Flight/Modes/DangerZoneRibbons.cs`, a mission's ribbon set off the chapter gamez with its inactive list; one per session, lanes being occupancy-counted.
- `src/Flight/Modes/SpawnPoints.cs`, flight spawn from the mission's own zrdr: ia.json `spawn_points`, a multiplayer `net.zrd` table by block, or objectives.json PLAYER_INIT as fallback.
- `src/Flight/Modes/StuntMission.cs`, Stunt Flying state: ia.json `dzones` → a danger-zone run with completion, clock and splits, one per pilot; `ForCourse` makes the strict-order course run, with its debounced touch penalty and `ElementTouched`.
- `src/Flight/Modes/StartCircle.cs`, a race's flying start, engine-free: each seat's place on a level circle tangent to the course start, lifted clear of the ground, apart from the others at GO.
- `src/Flight/Modes/StartCount.cs`, a run's start count, engine-free: the figures and their beats, GO, and the kinematic walk that ends on the spawn pose at GO, straight or round the start circle.
- `src/Flight/Modes/StuntRunControl.cs`, a stunt seat's run control, engine-free: the tap/hold respawn split, the start count's stepping and the clock it holds, the pose a tap returns to.
- `src/Flight/Modes/StuntSummary.cs`, one finished stunt run against its stored best, and its split table as flat text.
- `src/Flight/Modes/StuntRunHud.cs`, the stunt run's readouts: clock and zones cleared, a race's live leaderboard line, intro banner, cleared flash, completion; a course run's GATE n/N line, penalty time, "+3 s" flash and the deltas to the best segment and the best run; one per player.
- `src/Flight/Modes/StuntCapture.cs`, the Danger Zone camera: one latched photograph per marker per run, written beside the saves with its sting; none on a course run.
- `src/Flight/Modes/DangerZonePhotograph.cs`, the Danger Zone camera's own eye: the decoded pose ahead of the aircraft looking back, on a viewport sharing the pane's world.
- `src/Flight/Modes/StuntRace.cs`, the time-attack race's engine-free bookkeeping: window, final run, each pilot's best and furthest run, best-run standings.
- `src/Flight/Modes/ScoreStore.cs`, stunt best-time persistence: `user://stunt_scores.json` keyed chapter/mission/plane, a course run's under `course/` with its hash, penalty count and splits, faster runs only, and its best segments from any run; a scripted run's store is a throwaway.
- `src/Flight/Modes/Course.cs`, one air race course, engine-free: gate pool, sequence entries with direction, start point, the optional display title, the JSON shape and the layout hash.
- `src/Flight/Modes/CourseAperture.cs`, a course gate's scoring aperture: pylon gate rectangle or ring polygon, a directional crossing test, placed by the gate's idle motion.
- `src/Flight/Modes/CourseElements.cs`, a course gate's touch volumes on `CourseGateShape`'s sizes (course pylon cones, ring rim tube), the +3 s penalty and the `CourseTouch` event record.
- `src/Flight/Modes/CourseLibrary.cs`, the course files of a launch: shipped and game-folder sources, the game folder winning a clash, list, load, save, and a network host's course kept where no file of its name stands.
- `src/Flight/Modes/CourseMotion.cs`, a course gate's idle motion on sim time: the gate frame, a ring's bob, drift and roll as an offset in it, identity for a pylon gate.
- `src/Flight/Modes/CourseGateShape.cs`, every dimension a course gate is drawn with, in its own frame: course pylon bases and taper, ring tube, tower sections.
- `src/Flight/Modes/CourseVisuals.cs`, a course's gates: banded course pylons, the zep ring model, chequered towers, the solid parts as world colliders, each gate node at its motion pose, a touched course pylon cut and regrowing, a red cross on each pane's run's next gate seen from its wrong side and a dim fill on the one after.
- `src/Flight/Modes/CoursePylonCut.cs`, a cut course pylon's look on sim time: stump top and sag, the falling top's tip and drop, gone as it lands, whole again after 3 s.
- `src/Flight/Modes/MatchScores.cs`, what each network match scoring event is worth: `player.zrd`'s nine `score_*` keys, each with the executable's fallback.
- `src/Flight/Modes/VersusMatch.cs`, Dogfight deathmatch bookkeeping: one signed score plus kills and deaths per player, team totals in a team match, the host-fed clock, threshold and time-out completion, standings.
- `src/Flight/Modes/FlagMatch.cs`, Capture the Flag's rules, engine-free: the flags, the proximity asks and cooldowns, the host's decision, the drop and throw, the points.
- `src/Flight/Modes/ZeppelinVersus.cs`, Zeppelin vs Zeppelin's rules, engine-free: the two sides and their hulls, what a dead gas bag or cannon scores, the return by the pilot's own hull.
- `src/Flight/Modes/RearmBases.cs`, the multiplayer rearm's rules, engine-free: which bases serve a pilot, the radius, and each seat's once-per-entry latch.
- `src/Flight/Modes/VersusSpawnRotation.cs`, Dogfight respawn placement: the per-seat spawn-list ledger and the roomy point a downed seat rotates onto.
- `src/Flight/Modes/VersusStatusLine.cs`, per-pane versus match status line: remaining time, this player's kills and deaths, the leader.
- `src/Flight/Modes/PauseState.cs`, who is holding the sim clock and why: the pause owner and the results-board halt, engine-free.
- `src/Flight/Modes/SeatModes.cs`, one seat's links to the session's modes: the stunt run and its camera, the race or Dogfight, their boards, the rerun and restart.
- `src/Flight/Modes/SeatPause.cs`, one seat's pause key and the halt it mirrors, the photo-mode and options-leaf silences, and the network sheet over a running flight.

**`Flight.Hangar`**, the custom plane, its store and economy, the plane mods, and the difficulty setting.

- `src/Flight/Hangar/Difficulty.cs`, the difficulty setting as the engine's 0/1/2, its two naming vocabularies, and the enemy armour/health multiplier at spawn.
- `src/Flight/Hangar/CustomPlaneDef.cs`, a custom-built plane as a pure model: the saved record's chosen fields only, with the campaign loadout export alongside.
- `src/Flight/Hangar/StockAirframes.cs`, the airframe id to stock `planes.zbd` node table and its inverse.
- `src/Flight/Hangar/ModPlanes.cs`, the plane mods under `<dataRoot>/Mods/Planes`, folder or zip: `plane.json` checked against the stock nodes (its livery tint's files included), a content hash, the skipped mods with their reasons, a mod's stats and stock fit from its parent's.
- `src/Flight/Hangar/PlaneEngines.cs`, each airframe's engine positions from `data/plane_engines.json`, read from the models' prop discs; a mod's own `engines`, else its parent's.
- `src/Flight/Hangar/CustomPlaneStore.cs`, JSON persistence for a built plane, one file per name under `user://Planes/`, over a plain directory so it unit-tests.
- `src/Flight/Hangar/CustomPlaneRecord.cs`, import-only reader for the original's 204-byte saved-plane files, one record to a def or a whole install's saves into the store.
- `src/Flight/Hangar/CustomPlaneBuild.cs`, the join from a saved plane onto what a spawn consumes: the loadout over the stock fit, the paint, the armoured zones.
- `src/Flight/Hangar/HangarEconomy.cs`, the hangar's decoded economy over a built plane: the component tables, per-line costs and weights, the totals and the verdict.
- `src/Flight/Hangar/HangarPaintTables.cs`, the paint screen's decoded swatch and pattern tables plus the decal names, as CSVM data; the colour resolver is pure.
- `src/Flight/Hangar/CustomPlaneWire.cs`, a saved custom plane to and from the wire's plane build, read back held to the decoded ranges every machine flies.

**`Flight.Audio`**, own-plane audio and the cue selection both audio paths share.

- `src/Flight/Audio/FlightAudio.cs`, own-plane loops (engine, overspeed whine, rattle) + crash/prop one-shots, per-player `MixGain`.
- `src/Flight/Audio/GunVoice.cs`, one mounted gun's leased firing voice, a positional emitter per mount moved to the world position its caller renews it at.
- `src/Flight/Audio/AudioListeners.cs`, where the session's ears are, the one nearest-human seam every positional flight-audio cull measures from.
- `src/Flight/Audio/WeaponAudioCues.cs`, the weapon-sound selection both audio paths share: a definition name to a resolved cue with its `RANGE` pair and the one cull distance past it.
- `src/Flight/Audio/EngineAudioCurves.cs`, the engine-slot definition choice and curve maths both audio paths share.
- `src/Flight/Audio/EngineVoiceDuck.cs`, the one session-wide gain that lowers every engine slot while a radio line is on air.
- `src/Flight/Audio/EnhancedSoundTuning.cs`, Enhanced Sound's amounts, read and re-read from `data/enhanced_sound.json`: the engine curves, the hit gains and the hit confirm.
- `src/Flight/Audio/HitConfirmCue.cs`, which strike earns the gunner a hit confirm, and its rate limit.

### `src/Effects/`, particle systems

- `src/Effects/Puffer.cs`, data-driven `PUFFER_STATE` billboard-particle emitter: burst, distance-trail, or sustained at-node modes.
- `src/Effects/PufferEmitterFactory.cs`, the animation runtime's `IEmitterFactory` seam implemented over `Puffer`, one per built world.
- `src/Effects/EmitterRenderer.cs`, the `IEmitterRenderer` seam under `Puffer` and the `MultiMesh` billboard-shader renderer behind it.
- `src/Effects/FogVolumeClutter.cs`, the authored ambient cloud field: `fogvol.zrd` clutter scattered through its `fvol*` volumes, one MultiMesh per kind.
- `src/Effects/Ocean.cs`, the Enhanced wave ocean on every chapter with a sea at y = 0: a camera-centred Gerstner grid in place of the flat sea-level sheet.
- `src/Effects/CoastSpray.cs`, the Enhanced spray each breaker throws up the cliffs behind the painted coasts, at the mask's spray sites.
- `src/Effects/OceanCalmZone.cs`, one ship's calm zone on the wave ocean: a box along the hull's heading over its waterline.
- `src/Effects/OceanMask.cs`, the wave ocean's shore mask, baked from the built world's water and solid polygons.
- `src/Effects/OceanMaskRaster.cs`, the shore mask's texels from its triangles, in parallel row bands that give identical bytes.
- `src/Effects/TerrainShadow.cs`, the Enhanced terrain's baked sun shadow, one texture per zone sun, published to the world-lit arms' `light()`.
- `src/Effects/CloudShadow.cs`, the Enhanced cloud shadows' one owner: the `csky_cloud_shadow*` globals every sun term reads, drawn by day in a cloudy mission.
- `src/Effects/CloudShadowPattern.cs`, the cloud shadows' world-anchored noise pattern and its drift source (ceiling scroll, sideways wind, fixed), engine-free.
- `src/Effects/CloudShadowChapters.cs`, the shipped per-chapter cloud shadow tunes in `CSVM/data/cloud_shadows.json`: read with warnings, and one chapter's entry written by the cloud lab.
- `src/Effects/GlobalIllumination.cs`, Godot's SDFGI plus SSIL over the Enhanced world (the Global Illumination option), the Environment switches sized for a chapter.
- `src/Effects/InteriorFill.cs`, the Enhanced-only shadowed spots inside C1's `hangar_3`, which SDFGI leaves black.
- `src/Effects/TerrainShadowRaster.cs`, the bake's compute: ground heights at the texel centres, then the grazing-line sweep along the sun's azimuth.
- `src/Effects/OceanMovers.cs`, the rule for the boats an animation carries across the sea, which the ocean calms around wherever they float.
- `src/Effects/OceanSeas.cs`, the shipped per-chapter seas in `CSVM/data/ocean_seas.json`: read with warnings, and one chapter's entry written by the ocean lab.
- `src/Effects/ZoneLighting.cs`, one weather zone's Enhanced lighting tune: the field table with its defaults, and the `--debug-lighting` grammar.
- `src/Effects/OceanShader.cs`, the wave ocean's shader text generated from one sea state, byte-identical to the tune at the defaults.
- `src/Effects/OceanWakeTrack.cs`, one hull's sim-clock track, which the wave ocean draws its procedural Kelvin wake and foam trail from.
- `src/Effects/SeaState.cs`, one chapter's sea: every tunable of the wave ocean with its default, range and lab group, clamped to the fold limit.
- `src/Effects/Precipitation.cs`, weather.json rain/snow: one camera-following MultiMesh of flakes or streaks, self-animating on the GPU.
- `src/Effects/ScorchField.cs`, the enhanced presentation's scorch marks: a capped pool of decals with one procedural burn texture, laid over the crater carve.
- `src/Effects/WindStreaks.cs`, the enhanced presentation's camera-local wind streaks, keyed to airspeed and load factor, over the authored speed cue.
- `src/Effects/HeatShimmer.cs`, the enhanced presentation's refracting quads over a fireball: one pooled MultiMesh reading the screen texture while the burst burns.
- `src/Effects/WorldWind.cs`, the mission's global wind (static vector plus random-walk gust) and `EffectAmbience`, the seam a `Puffer` reads it through.
- `src/Effects/Weather.cs`, weather.json reader → `WeatherState`: per-zone fog, sunlight, cloud whiteout, wind, precipitation.
- `src/Effects/ViewerSet.cs`, the session-owned "every pane's camera" registry, bound once after the rigs are built; the tracer floor is its first consumer.

### `src/UI/`, screens, overlays and the inspection labs

The menu screens and splitscreen rig, the in-flight pause and results boards, plus the interactive debug labs. Every lab has a scripted
`--debug-*` twin so a finding can be reproduced headlessly, see `docs/cli.md`. Six sub-namespaces, one folder each, beside
the `UI.Menu` presentation tree. `Campaign`, `Screens`, `Overlays` and `Labs` are built from `Boards`; `Hangar` names only
`Boards` and the shared `UI.Menu`, and nothing names `Labs` (the family order's within-family rows).

**`UI.Boards`**, the widget library every screen draws with: the composed board and its view, fit, palette and faces, the board menu and the seat input it polls, the list and slider widgets, the splitscreen rig and the canvas-layer order.

- `src/UI/Boards/BoardMenu.cs`, a board's cursor and item list, engine-free, so the selection rules test off engine.
- `src/UI/Boards/BoardMenuItem.cs`, the rows a board menu can offer: Resume, Photo, Restart, Preferences, Exit, Scroll.
- `src/UI/Boards/BoardMenuView.cs`, draws a board menu's rows in the launchscreen's cursor idiom, inside the board style.
- `src/UI/Boards/BoardMenuHost.cs`, menu, rows and reader kept together, so a board wires one in two lines.
- `src/UI/Boards/BoardMenuPointer.cs`, the menu owner's pointer over a board menu: enter a row to move the cursor, release on the pressed row to fire it.
- `src/UI/Boards/CursorRow.cs`, one centred list row and its cursor marker, shared by the launchscreen's lists and every board menu.
- `src/UI/Boards/LanguiFace.cs`, a langui `[FONTID]` tag read as a typeface: the Windows family it abbreviates, its size in board pixels, bold and italic.
- `src/UI/Boards/ListWindow.cs`, a scrolled list as a pointer sees it: the window's box, the thumb on its track, and where a wheel step or a thumb drag puts the window.
- `src/UI/Boards/SpatialFocus.cs`, the one cursor rule over rectangles as drawn: the nearest stop ahead in the band, else the band's far end, else the nearest ahead anywhere.
- `src/UI/Boards/SliderTrack.cs`, a slider's track as a pointer sees it: the slot, the thumb on it, and the clamped value a press, a drag or a sideways step lands on.
- `src/UI/Boards/AuthoredPointer.cs`, a keyboard seat's mouse mapped back into a board's authored 800x600 pixels, the Original race and pause boards' pointer.
- `src/UI/Boards/ComposedBoard.cs`, what a composed screen is made of: a backdrop that may be a movie, fills, pictures, strokes, lines, plaques and flowed lists in draw order.
- `src/UI/Boards/BoardMarquee.cs`, how far a one-line caption too wide for its box has scrolled: rest, scroll, rest, return, and the pin a deterministic run holds it at.
- `src/UI/Boards/ComposedBoardView.cs`, the Godot half of the boards: a composed board drawn through `BoardFit` at nearest filtering, the art and movie cache, the hint band.
- `src/UI/Boards/BoardPalette.cs`, the ink a campaign board writes in, one palette per background family.
- `src/UI/Boards/SeatStrip.cs`, the shape of the player chip strip: the face, the corner inset, the cell a chip centres in, the ink a seat takes, and the chip marks.
- `src/UI/Boards/ScreenFlash.cs`, the full-screen wash, two channels per pane: the proximity-routed burst ramp and the victim-routed blend, composited at paint time.
- `src/UI/Boards/ComfortQuads.cs`, the headset's comfort fade and tunnel vignette as two black quads on the headset layer, the fade over the theater unless a board shows.
- `src/UI/Boards/XrVignette.cs`, the tunnel vignette's curve over the XR origin's own turn rate, engine-free.
- `src/UI/Boards/TheaterPointer.cs`, the hand controllers' laser on the theater screen: beam, dot, trigger clicks pushed into the root, and the override of the one pointer source.
- `src/UI/Boards/ScreenPointer.cs`, the one pointer the polled readers take: the desktop mouse, or the laser while it stands in.
- `src/UI/Boards/BlendWash.cs`, one pane's victim-routed wash: the sonic, flash and smoke blend rule and its attack, sustain and release envelope.
- `src/UI/Boards/MenuInput.cs`, one player's menu input source: keyboard flag, a `Pads` binding, edge and auto-repeat polling, and the typed characters a field needs.
- `src/UI/Boards/TypedText.cs`, the typed-character feed every menu seat reads: each key event's own character under the pilot's layout, and the paste chords.
- `src/UI/Boards/MovieSurface.cs`, a movie as a texture the composition can draw: one `ImageTexture` the playback's pixels are uploaded into, and no node at all.

**`UI.Campaign`**, the campaign pages, the out-of-mission flow, the campaign board chrome the presentation composes and the scrapbook.

- `src/UI/Campaign/CampaignFlow.cs`, the campaign's out-of-mission flow, engine-free: a stack of screens over one profile, the `ICampaignPage` mount point.
- `src/UI/Campaign/CampaignRosterPage.cs`, the player profile screen: the name field over the roster, continue, a confirmed delete, and the name refusals.
- `src/UI/Campaign/CampaignCabinPage.cs`, the cabin hub: next mission, previous missions, plane construction and the way back to the main menu, over the cabin art.
- `src/UI/Campaign/CampaignMementoPage.cs`, the memento chooser: the awarded picture under its glass, the two arrows through the awards, and ACCEPT writing the profile's memento slot.
- `src/UI/Campaign/CampaignBriefingPage.cs`, the mission briefing: the revealed map, the parchment objectives note, the narration a shell plays, and the three buttons.
- `src/UI/Campaign/CampaignFlightCheckPage.cs`, the FLIGHT CHECK screen: each crew slot's plane, guns and rockets, the ammo and plane doors, and FLY MISSION.
- `src/UI/Campaign/CampaignAmmoPage.cs`, the AMMO SELECTION screen: four gun-group and eight pylon drop-downs over a working copy, written only by ACCEPT LOADOUT.
- `src/UI/Campaign/CareerSortiePages.cs`, a career contract's sortie draft and its ammo selection, which the logbook's armourer's chit edits.
- `src/UI/Campaign/CareerDebriefPage.cs`, a flown career sortie's debrief as text: objectives, the planes' damage, pay and stock lines, and the original results block.
- `src/UI/Campaign/CampaignPlaneSelectionPage.cs`, the PLANE SELECTION screen: a drop-down, silhouette, ratings and weapon lists per slot, EXPORT, and its refusal; the pilot's list greys the planes the mission refuses.
- `src/UI/Campaign/CampaignPreviousMissionsPage.cs`, the scrapbook's contents list, the career row then one row per mission below the campaign's position, plus the results page a mission's records compute.
- `src/UI/Campaign/CampaignScrapbookPage.cs`, the scrapbook itself: the browsed spread's scraps, the results card with its tabs and stamps, and the page arrows.
- `src/UI/Campaign/CampaignScrapbookZoomPage.cs`, one scrap's detail view: the zoom family's background, the inset image where the row names one, its three text lines in their own faces, and EXPORT TO DESKTOP.
- `src/UI/Campaign/ScrapbookComposition.cs`, the scrapbook's per-spread scrap layout read from the shipped CSV, gated on the mission's own progress mask.
- `src/UI/Campaign/ScrapbookExport.cs`, EXPORT TO DESKTOP's copy: the scrap's file to the desktop, answering with the name or the OS reason. Engine-free.
- `src/UI/Campaign/CampaignCombo.cs`, a campaign screen's drop-down field: its authored box, its scrolling window, and a candidate it never commits itself.
- `src/UI/Campaign/CampaignModal.cs`, the one-button dialog a campaign screen raises over the board, held by the flow because two screens reach the same box.
- `src/UI/Campaign/CampaignTextEntry.cs`, a campaign screen's one-line text field, typed from a keyboard or stepped from a pad through one alphabet.
- `src/UI/Campaign/CampaignAidScript.cs`, the input script a `--menu=` colon argument spells: counted moves, confirms and button words a campaign aid replays.
- `src/UI/Campaign/CampaignBoards.cs`, the fixed chrome of the eight campaign screens, and the composer that turns a page and a cursor into one board.
- `src/UI/Campaign/CampaignLayout.cs`, the decoded menu layout as the boards read it: geometry and art by section and key, every read carrying its own fallback.

**`UI.Screens`**, the menu's seat input, boot, cinema and load screens, the pause, results and wrap-up boards.

- `src/UI/Screens/MenuSeatDevices.cs`, the pad side of the shared player setup: seat 0's claimed pad, the join and sign-on gestures, hotplug, the flight binding.
- `src/UI/Screens/MenuInputSeat.cs`, a seat's input source over one `MenuInput`: the raw poller translated into one frame of semantic commands, seat 0's and every joined pad's.
- `src/UI/Screens/MenuControlsSeats.cs`, the rebinding screen's seat bookkeeping for any presentation: which seats it offers, their pad identities and staged keymaps.
- `src/UI/Screens/ShotGrid.cs`, the Danger Zone photographs' grid rule and the cursor that walks the grid, engine-free.
- `src/UI/Screens/ShotViewer.cs`, one Danger Zone photograph shown full size over the board that opened it, for every board.
- `src/UI/Screens/ResultsBoard.cs`, the shared shell every results board is built on: backdrop and panel, the palette, the halt contract, the standard menu, and the cursor over a board's photographs.
- `src/UI/Screens/StuntScoreboard.cs`, end-of-run results overlay: a per-pane panel of per-zone splits, total, the persisted best time, and the run's photo strip.
- `src/UI/Screens/StuntShotStrip.cs`, the run's Danger Zone photographs as a selectable grid in marker order, shared by the scoreboard and the wrap-up board.
- `src/UI/Screens/StuntSplits.cs`, the stunt run's split table, shared by the scoreboard and the wrap-up board: per-zone rows, the total, and the best comparison.
- `src/UI/Screens/StuntRaceBoard.cs`, the race's shared chrome results overlay, ranked by best run with each pilot's best-run splits, over the whole window.
- `src/UI/Screens/RaceRows.cs`, a stunt race's standings as board rows in one set of column words, which every race board and scores table lays out.
- `src/UI/Screens/VersusBoard.cs`, the Dogfight results overlay, one whole-window CanvasLayer above the splitscreen panes.
- `src/UI/Screens/IaWrapupBoard.cs`, Instant Action's wrap-up board: outcome headline and the per-counter score rows, summed across every seat, with a stunt run's splits and photographs.
- `src/UI/Screens/PauseBoard.cs`, the shared pause board and its Resume · Photo · Preferences · Restart · Exit menu, one whole-window CanvasLayer.
- `src/UI/Screens/InstantActionWrapupPage.cs`, the wrap-up page's content over the decoded section: the heading, the four rows off one frozen snapshot, the further lines on post-its, a stunt run's photographs, the outcome's tick box, the plaque.
- `src/UI/Screens/CinemaScreen.cs`, one cinema over the whole window: the picture in the board's own rectangle, the sound pushed to a generator on the Voice bus, and the skip.
- `src/UI/Screens/CinemaSkips.cs`, the one member that decides what skips what, and the reading of a device event that feeds it: the three authored sets against a press, a pad button among them.
- `src/UI/Screens/BootSequence.cs`, `fmv.zrd`'s boot block engine-free: the copyright card's composition, the block's eight actions in the reader's own order over three injected calls, and how much of a hold reaches the screen.
- `src/UI/Screens/BootCard.cs`, the boot sequence's engine half: the black the block runs on, the node the copyright card draws on, and the clock its holds run down.
- `src/UI/Screens/LogoCard.cs`, CSVM's own logo held on black ahead of the boot sequence, ended early by the boot sequence's skip rule.
- `src/UI/Screens/LoadBoard.cs`, the node that hangs the load screen over a build, tracking the window until the world appears.
- `src/UI/Screens/LoadScreens.cs`, what the load screen is made of: the campaign chart sheet, and the Instant Action blackboard carrying its dialog's own four texts, or a course's title and rule.
- `src/UI/Screens/PausePreferences.cs`, the Preferences leaf over a paused mission: the Original Options screen hosted on the pause, its exit returning to the sheet with the settings applied.
- `src/UI/Screens/MissionEndFade.cs`, the mission-end black-out, painting a campaign's or a career sortie's `LeavingFade` onto a full-screen rect every frame, one instance per rig.
- `src/UI/Screens/SessionStartFade.cs`, the cover a session starts under, painting `StartCover`'s ramp over the HUD and the world until the session's first real frame, then up from dark.
- `src/UI/Screens/BuildStamp.cs`, the build's version as `CSVM v<version>` in the menu's bottom-right corner, with mouse-only icons that open the logs and user folders and a line naming a newer release, over every presentation's main menu and the extraction screen; hidden elsewhere.
- `src/UI/Screens/ScreenKeyboardEcho.cs`, the strip across the top repeating the field Steam's on-screen keyboard types into, above everything while it is up.
- `src/UI/Screens/SourceScreen.cs`, the game-file screen shown instead of the menu while no game files are found, the menus cannot read them, or a question is owed once: the picker, the copy, the old `extracted/` and patch questions.
- `src/UI/Screens/SourceFlow.cs`, the game-file screen's engine-free state: pick validation, the copy and the delete on a worker marshalled by a per-frame tick, and the once-only answers.
- `src/UI/Screens/InstallPicker.cs`, the install folder picker: Godot's own directory dialog embedded in the window, with pad buttons to go up a folder and take the one shown.
- `src/UI/Screens/SelectionService.cs`, the shared `--freecam` and `--anim-lab` selection: click-pick, the `cs_name` ancestor ladder, a breadcrumb and a highlight box.
- `src/UI/Screens/ExportSet.cs`, the node lab's Ctrl+click export set: cyan outlines, the breadcrumb's count, and one combined glTF at world transforms.
- `src/UI/Screens/PauseScreens.cs`, what the Original presentation's pause screen is made of: the mission's chart at its crop, the parchment, the memento and the strips, the authored four and the remake's photo strip.

**`UI.Hangar`**, the plane-picking tables and hangar readings the Original hangar and the campaign pages share; names only `UI.Boards` and the shared `UI.Menu`.

- `src/UI/Hangar/PlanePickerRoster.cs`, the roster every human plane picker draws: the stock airframes then the store's saved customs. Engine-free.
- `src/UI/Hangar/PlaneDiagrams.cs`, the original's plan and head-on diagram sheets sliced per airframe, shared by ammo selection, the flight check and the hangar.
- `src/UI/Hangar/PlaneNameTables.cs`, the two authored word lists the PLANENAME screen rolls a plane name from.
- `src/UI/Hangar/PlaneFit.cs`, what one campaign aircraft carries, resolved from its hangar build or its airframe's stock fit; engine-free.
- `src/UI/Hangar/HangarArt.cs`, one decoded picture a page asks its board to draw, with the caption under it.
- `src/UI/Hangar/HangarPreviewPose.cs`, what the hangar's live 3D plane shows under Enhanced and where an edit swings its camera; engine-free.
- `src/UI/Hangar/DecalFolder.cs`, the player's `Mods/Decals` folder: its PNG and JPG files scaled to fit a transparent 256x256 square, centred, the hangar picker's tiles after the stock fifty.
- `src/UI/Hangar/HangarPreviewCamera.cs`, the live plane picture's turntable, focus swing and drag orbit; engine-free.
- `src/UI/Hangar/HangarPreviewStage.cs`, the live plane picture's own-world SubViewport: model, rockets, paint and lights.
- `src/UI/Hangar/HangarBlueprint.cs`, the refit blueprint's offscreen top view in white edge lines, in either graphics mode, and its pins through the same view.
- `src/UI/Hangar/ModPlaneArt.cs`, each plane mod's menu pictures: its portrait, else a cached three-quarter render, and plan and head-on silhouettes.
- `src/UI/Hangar/PlaneRatings.cs`, the four Poor-to-Excellent ratings the plane selection screen prints beside an aircraft; only agility is decoded.

**`UI.Overlays`**, the debug overlays and keys, the HUD readouts drawn over a pane, and the mission chart.

- `src/UI/Overlays/MissionMap.cs`, the one chart drawer every screen showing a mission's map shares: the sheet at its crop, the reveal's pins, and an icon placed by world position.
- `src/UI/Overlays/ObjectivesHud.cs`, the campaign mission's objectives readout, drawn on the pause screen alone, one instance per rig.
- `src/UI/Overlays/ColliderOverlay.cs`, the collider wireframes (F20): every built collision shape drawn, coloured by the surface id it resolves to.
- `src/UI/Overlays/ClassOverlay.cs`, the colour-by-class overlay (F21): every drawn mesh tinted destructible, facade, clutter or scenery, a findable-targets view.
- `src/UI/Overlays/AiNetsOverlay.cs`, the AI patrol-net overlay (F13): the chapter's nets as coloured graphs with labels, plus a live leash per AI aircraft.
- `src/UI/Overlays/TileGridOverlay.cs`, the map-edge tile-grid overlay (`--debug-tilegrid`): every ground tile tinted by repetition band, so one band is one block.
- `src/UI/Overlays/NodeLabels.cs`, floating `cs_name` labels over scene nodes (`--debug-names`, no key): meshes or all, anchored on mesh centres and de-cluttered.
- `src/UI/Overlays/MarkerOverlay.cs`, the `--viewer` firepoint, pylon and target overlay (K): coloured gizmos with de-cluttered labels.
- `src/UI/Overlays/ScoresOverlay.cs`, one pane's held Display Scores: the original's HUD text or a chrome table, while the pane's seat holds the action.
- `src/UI/Overlays/OriginalScoresText.cs`, the original's in-flight scores as monospaced lines in its decoded columns, and a race in the same grid.
- `src/UI/Overlays/ScoresSource.cs`, what a held Display Scores reads: the race or the Dogfight, the seats' names and flags, the original's header words.
- `src/UI/Overlays/PhotoModeHud.cs`, photo mode's fading hint line and its Escape or pad-B way out; it raises an event and decides nothing.
- `src/UI/Overlays/PerfHud.cs`, the frame-cost readout (F14): fps, current frame cost and worst recent frame, once for the window, drawn above the launchscreen too.
- `src/UI/Overlays/NetReadout.cs`, the `--debug-net` corner readout: a network match's desync counters, the line the launcher logs once a second, built only under the flag.
- `src/UI/Overlays/TargetingOverlay.cs`, the targeting overlay (F15): a line from every gunner to its acquired target, coloured by the gate holding the trigger.
- `src/UI/Overlays/DebugKillTarget.cs`, the kill key (F17): kills player 1's selected target through its own death path; inert on a turret, which has no health key.
- `src/UI/Overlays/DebugMarkerToggle.cs`, the all-aircraft markers key (F16): writes `TargetHud.MarkAll` on every human pane at once, the key twin of `--debug-markers`.

**`UI.Labs`**, the inspection labs; nothing else in `UI` names them.

- `src/UI/Labs/LiveryLab.cs`, the `--viewer` livery editor (L): squadron, colour and decal steppers, a live repaint and copy-CLI-args.
- `src/UI/Labs/MeshLab.cs`, the geometry and shading lab (M): normal lines, smoothing seams, cull and normal overrides, on the parked plane or on the selection.
- `src/UI/Labs/WeaponLab.cs`, the weapon lab panel (B): steppers that arm the held plane's live loadout, and click-to-place on a world surface. Fires nothing.
- `src/UI/Labs/NodeLab.cs`, the node lab (N): a lazy `cs_name` tree, search, frame, hide and glTF export, a dependency readout and a destructibles view.
- `src/UI/Labs/BiomeLab.cs`, the biome lab (Shift+F6, `--freecam` over a generated world): a slider per biome profile number, Apply restarts the session on the edit, Save writes the profile file.
- `src/UI/Labs/ForestLab.cs`, the forest distance lab (Ctrl+F9, any flight or `--freecam` over a generated forest): a slider per draw band of the current 3D Scenery word, applied live, the cost per tier beside them, Save writes the profile file.
- `src/UI/Labs/OceanLab.cs`, the ocean lab (Shift+F1, `--freecam` only): a slider per sea field, applied live, with Save into the shipped seas file.
- `src/UI/Labs/LightingLab.cs`, the lighting lab (Shift+F5, `--freecam` only): a slider per zone lighting field over a held or followed zone, editing the layer the options make active, a parked plane to turn through the sun, with Save into the shipped lighting file.
- `src/UI/Labs/LabParking.cs`, the clear-reach ray the weapon and lighting labs park an aircraft along.
- `src/UI/Labs/VegetationLab.cs`, the vegetation lab (Shift+F2, `--freecam` only): the seed and a slider per listed kind's value, a texture pick and a mask brush, handed to the session, with Save into the vegetation sidecar and its mask.
- `src/UI/Labs/CloudLab.cs`, the cloud lab (Shift+F4, `--freecam` only): a slider per cloud shadow tune and the drift's speed and heading, applied live, a red tint, with Save into the shipped per-chapter file.
- `src/UI/Labs/SoundLab.cs`, the sound lab (Shift+F9, a flight under `--sound-lab` only): a slider per Enhanced Sound amount and the hit confirm's group, applied live, a readout of the flown engine slot, with Save into the shipped tuning file, or into a sound pack's override while one plays.
- `src/UI/Labs/CourseLab.cs`, the course editor lab (Shift+F3, `--freecam` only, opened by `--course-edit`): lists, opens, starts and saves air race courses, places gates and the start point by click, with sliders and a held drag, and edits the sequence in a side panel whose row click flies the camera there.
- `src/UI/Labs/CourseDraft.cs`, the course lab's edited course, selected gate and selected entry: ids, placement facing the camera after the selected entry, a ring's height above ground, reorder, add again with a direction, flip, remove, delete, and the save target.
- `src/UI/Labs/CourseSequenceOverlay.cs`, the course lab's world drawing of the sequence: entry numbers over each gate and a line through the gates in order, with direction arrows.
- `src/UI/Labs/CourseGizmo.cs`, the course lab's runtime gizmo on the selected gate: world X, Y and Z move arrows and a heading ring, picked in screen space and drawn at one screen size through the ground.
- `src/UI/Labs/WorldDamageLab.cs`, the world damage lab (F19): an HP slider with kill and reset on the selection's own destructible pool.
- `src/UI/Labs/AnimLab.cs`, the `--anim-lab` debugger: a quiet stage, a fixed-dt clock, a transport panel, a def picker, the timeline and a freecam.
- `src/UI/Labs/AnimTimeline.cs`, the anim lab's per-sequence timeline: authored event blocks against runtime-fired ticks, the scheduler-divergence instrument.

**`UI.Menu`**, the presentation seam and its two presentations (`docs/menu-presentations.md`).

- `src/UI/Menu/PresentationId.cs`, the identity a presentation registers under and `--presentation=` names; `original` ships.
- `src/UI/Menu/IMenuPresentation.cs`, one presentation's lifecycle: activate at a mapped destination, tick over the host's seats, deactivate.
- `src/UI/Menu/PresentationRegistry.cs`, presentation registration: one factory per id, a fresh instance per activation, an unknown id refused.
- `src/UI/Menu/IMenuHost.cs`, what the menu host lends a presentation: the shared features, the audio, the per-seat sources, the one exit.
- `src/UI/Menu/MenuHost.cs`, the process-lifetime host: it selects, shows and ticks the presentation and owns everything a switch outlives.
- `src/UI/Menu/IMenuFeature.cs`, the shared-feature contract: typed state and semantic operations; `Discard()` drops transient setup.
- `src/UI/Menu/MenuFeatureSet.cs`, the host-owned feature registry, fetched by concrete type; `DiscardTransient()` is what a switch drops.
- `src/UI/Menu/MenuNoticeFeature.cs`, one launcher notice the active presentation shows once at its next show: VR mode's fall back to flat, an aircraft flown without its bad rig.
- `src/UI/Menu/MenuCommands.cs`, one seat's semantic commands plus `IMenuInputSource`, the device-neutral seam every device sits behind.
- `src/UI/Menu/IMenuAudio.cs`, the shared menu audio contract: presentations ask for cues, narration and a mix preview, the service owns everything else.
- `src/UI/Menu/MenuExit.cs`, the one typed menu exit `Launcher` consumes: launch, campaign mission, quit, options-apply. No presentation builds a session.
- `src/UI/Menu/MenuReturnDestination.cs`, semantic return destinations (top level, cabin, debrief, career debrief) each presentation maps into its own graph.
- `src/UI/Menu/MenuChapters.cs`, the shared chapter roster: the eight chapter worlds, which carry Danger Zones, the per-mode filter, and the one name each chapter shows in every mode.
- `src/UI/Menu/DisplaySettingRows.cs`, the monitor, size, mode and V-Sync as rows, shared by both Options screens: a label per store word, the forgiving reads, the wrap.
- `src/UI/Menu/OptionsChoices.cs`, the Options settings the Original pages stage before the apply: the rules that couple them, and the exit.
- `src/UI/Menu/MenuLayout.cs`, the runtime reader of `menu_layout.json` from `Extraction/RofFiles.cs`: screens, widgets with typed fields, navigation edges.
- `src/UI/Menu/ControlsFeature.cs`, the shared rebinding screen: one seat's keymaps, the cursors, the capture, and the steal it names first.
- `src/UI/Menu/PlayerSetupFeature.cs`, the shared player setup: seats claimed by source identity, the roster, the two-stage pick, a local Dogfight's bot rows, the gate.
- `src/UI/Menu/HangarFeature.cs`, the shared hangar: one scratch build over a plane store and an optional wallet, and the purchase gate.
- `src/UI/Menu/HangarDescriptions.cs`, a construction tab's description box: the shipped figures string, the heading it ends with, and the component's own prose.
- `src/UI/Menu/CampaignFeature.cs`, the campaign as a shared feature: the profile roster, the seated player, the mission, and every write.
- `src/UI/Menu/CareerFeature.cs`, the career as a shared feature: the saved gangs, the one open, and every action a career screen offers, each saved.
- `src/UI/Menu/CampaignBriefing.cs`, one mission's briefing as the feature holds it: the state, the narration, the note, the reveal's progress.
- `src/UI/Menu/CampaignWallet.cs`, the seated profile as the hangar's wallet: funds, affordability, availability, the builds, purchase and sale.
- `src/UI/Menu/TypedCheat.cs`, one screen's typed-word latch: the click that arms it, the buffer, the reset on a character off the prefix, the case-sensitive fire.
- `src/UI/Menu/CampaignCheats.cs`, what the original's four menu cheats leave switched on: the mission pull-down and its pick, the gallery reveal, the unlock-everything flag.
- `src/UI/Menu/CampaignAidProfiles.cs`, the scratch profile store the campaign screenshot aids seat a player over, unable to reach the real one.
- `src/UI/Menu/MenuIdleSource.cs`, a seat's input source with no device behind it, idle every frame; the screenshot aid's extra players.
- `src/UI/Menu/FreeFlightFeature.cs`, Free Flight as a shared feature: the chapter roster, the pick, the launch gate and the typed exit.
- `src/UI/Menu/InstantActionFeature.cs`, Instant Action as a shared feature: the decoded option sets, the typed setup state, the built def, and Stunt Flying's Course option.
- `src/UI/Menu/NetPlayFeature.cs`, the multiplayer door as a shared feature: the port and address, the socket, the link readouts, the session advert, the wire a launch takes.
- `src/UI/Menu/NetIdentity.cs`, the door's answers from the Game and Player Information boxes: callsign, voice, game name, cap, password and listing, the last two for one session.
- `src/UI/Menu/InternetDoor.cs`, the door's master server link: the internet games list, the join by code, a host's listing with its code and why there is none.
- `src/UI/Menu/HostReach.cs`, what a host hands its guests to reach it: the address a guest types and the clipboard copy of it or the join code.
- `src/UI/Menu/LanDoor.cs`, the door's LAN discovery: the search for open doors and a host's answers to other machines' searches.
- `src/UI/Menu/NetAdmission.cs`, who a host seats: refusals by version, cap, password and boot with their grace, and a co-op host's seat grants.
- `src/UI/Menu/NetPlayerInfo.cs`, what the Game and Player Information boxes ask: the game's name, password and cap, the callsign and voice, the cap clamp and their remembered values.
- `src/UI/Menu/CoopHostFlow.cs`, what a co-op host names to its guests: its board, mission, progress, hangar with each plane's holder, debrief result and shared film, each guest's words sent again only when they changed.
- `src/UI/Menu/CoopGuestPick.cs`, a guest's own pick: airframe, fit, Ready and the walk-out mark, sent under the host's round.
- `src/UI/Menu/DogfightLobby.cs`, the Multiplayer Lobby's state over the network lobby: the host's options and rounds, the player list with the host's bot rows, picks and Ready, chat, and the launch gate.
- `src/UI/Menu/DogfightBots.cs`, the bot rows a Dogfight host keeps and their rules, shared by the network lobby and the local join board: add, fill, rename, edit, the newest yielding, the launch entries.
- `src/UI/Menu/CoopDoorText.cs`, the words the campaign's network door is drawn in: the host's band, the advertised session's name, the join and waiting boards' status lines.
- `src/UI/Menu/FolderButtonText.cs`, the words a folder button's screen shows when SteamOS Game Mode refused the open.
- `src/UI/Menu/NetDoorAid.cs`, the loopback multiplayer doors the screenshot aids stand on: no socket, no router, a campaign host already advertising.
- `src/UI/Menu/Original/OriginalShell.cs`, the Original presentation's screen graph over the decoded layout, its three partials below, and the dialog and cheats it holds.
- `src/UI/Menu/Original/OriginalShellDialog.cs`, the standing messagebox the shell holds: the box raised and taken down, the `DIALOG:*` answer keys, its rows and how it composes over the screen.
- `src/UI/Menu/Original/OriginalCheats.cs`, the three typed cheats the shell holds: each screen's authored region, its latch, the arming click and what a word fires.
- `src/UI/Menu/Original/OriginalScreenHost.cs`, the two sides of the screen-module seam: what a module reads off the shell, and the dispatch members the shell calls on a module.
- `src/UI/Menu/Original/BoardLayers.cs`, the eight lists a composed board is built out of, gathered into one collector every Original composer takes, and `AddPage`, which lays a page's own layers over the screen.
- `src/UI/Menu/Original/PageOverlayProbe.cs`, the `--debug-page-overlay` test board: notes under a laid page, a dialog over both, and the rows with the page's cover.
- `src/UI/Menu/Original/OriginalWidgets.cs`, the layout-widget readings two screen modules share: a numbered widget key's slot, a section's background pane, a strip's size, a board page's rows.
- `src/UI/Menu/Original/OriginalDropList.cs`, the one open-dropdown window rule every Original page stands on: the authored window, the hidden rows outside it, the arrows and the thumb.
- `src/UI/Menu/Original/SliderControl.cs`, the shell's continuous control: a slider row's hold-and-move under the pointer, and the clamped sideways step.
- `src/UI/Menu/Original/OriginalFocus.cs`, where a cursor press moves the focus on an Original screen: the spatial step over the rows on screen, scroll arrows skipped, a list scrolled where the press runs off it.
- `src/UI/Menu/Original/OriginalOptionsScreen.cs`, the form behind the Options hub's doors: the frame, each page's ACCEPT and CANCEL plaques, the page switch and the one apply exit, over five page modules.
- `src/UI/Menu/Original/KeysStickColumn.cs`, the KEYS AND BUTTONS page's split of a row's bindings between Control A/B and the port's Stick column.
- `src/UI/Menu/Original/OriginalCredits.cs`, the shell's credits screen (a `partial`): the painted background pane, ABOUT drawn disabled, the DONE plaque.
- `src/UI/Menu/Original/OriginalJoinBoard.cs`, the join board as one standalone module: the crew manifest, the articles of the crew, the one place a pad signs onto a seat, and a Dogfight's bot rows.
- `src/UI/Menu/Original/LogbookMotion.cs`, the career logbook's flat motion: one clock, the arrival a screen change plays, the prototype's timings and easing, settled under `--det`.
- `src/UI/Menu/Original/MapSheets.cs`, a map on paper: the painted political sheet with the nations and their names, the ports' names, a city per port and the gang's zeppelin, through linear latitude/longitude windows.
- `src/UI/Menu/Original/CareerMapContent.cs`, what the Chart writes of travel: a port's tag, the moored note's lines and whether TRAVEL can go.
- `src/UI/Menu/Original/CareerContractsPage.cs`, the contract board's keys and presses: the pick and its negotiation, ACCEPT, FLY and ABANDON.
- `src/UI/Menu/Original/CareerContractsContent.cs`, what the contract board shows: offers' heads, sides and terms, the reveals, THE JOB's lines, the negotiation's terms and ACCEPT's refusal.
- `src/UI/Menu/Original/CareerHangarPage.cs`, the hangar's keys and presses: the work queue's QUEUE, DROP, UP, FIRST and QUEUE ALL, and STRIP ALL.
- `src/UI/Menu/Original/CareerHangarContent.cs`, what the hangar shows: each plane's lines, which queue rows are live, the work tickets and the hold's stock.
- `src/UI/Menu/Original/CareerPortPage.cs`, the port's keys and presses: the shelf, the market and the sale with the prizes, and the zeppelin's modules, for four tabs.
- `src/UI/Menu/Original/CareerPortContent.cs`, what the port's shelf, market and sale pages show: the shelf's lines, the trade rows and the port's lines.
- `src/UI/Menu/Original/CareerPrizesContent.cs`, the prizes the port's sale settles: their rows and tags and KEEP's asking.
- `src/UI/Menu/Original/CareerZeppelinContent.cs`, what the Zeppelin tab shows: the modules' and the cells' rows with their tags, and the lines under them.
- `src/UI/Menu/Original/CareerCrewPage.cs`, the crew's keys and presses: FIRE after asking, a pilot's raises, HIRE and the Articles.
- `src/UI/Menu/Original/CareerCrewContent.cs`, what the crew shows: morale cells, caption lines, raise rows, recruits, HIRE's refusal and the Articles' words.
- `src/UI/Menu/Original/CareerLedgerContent.cs`, what the ledger shows: the entries' lines and the week's in and out, whole and by kind.
- `src/UI/Menu/Original/CareerSalvageContent.cs`, what the debrief's salvage sheet shows: the items' names, a take's refusal, the sale prices and the picks left.
- `src/UI/Menu/Original/CareerPlanePickContent.cs`, what the flight check's plane list shows: each plane's cells and its state.
- `src/UI/Menu/Original/CareerPoseAid.cs`, the `--menu=career[:page]` aid's state: a scratch career posed for each screen, which the logbook's `Pose` finishes.
- `src/UI/Menu/Original/CareerSortieHost.cs`, the career's sortie state: the draft FLY opens with its ammo content, LAUNCH's exit and the debrief and its way on, and each co-op guest's seat, result and debrief.
- `src/UI/Menu/Original/CareerBridgePage.cs`, the bridge's keys and presses: WAIT A DAY, the skip, the event sortie, a pending event's box and SCUTTLE's question.
- `src/UI/Menu/Original/CareerBridgeContent.cs`, what the bridge's rows say: the skip row's label, the event sortie's row, WAIT A DAY's state and the event box's text.
- `src/UI/Menu/Original/CareerRosterPage.cs`, the gang roster's keys and presses: a saved gang opened, the typed name and START.
- `src/UI/Menu/Original/CareerRosterContent.cs`, the roster's words and name rule: a gang's label, the name's refusal and the typed draft.
- `src/UI/Menu/Original/CareerRosterShelf.cs`, the logbook's gang roster: the gangs' logs standing spine out on a bookshelf, the last flown one leaning out on a ribbon, a picked one lying open with its figures, what's next, OPEN and SCUTTLE, the blank log last, opening on the name box.
- `src/UI/Menu/Original/OriginalLogbookScreen.cs`, the career's screens behind the CAREER door: the roster, the ten tabs as screens and cursor rows, the sortie's steps, the doors between them and the pose aids, over the action pages it holds.
- `src/UI/Menu/Original/CareerActionPage.cs`, the base of one career page's keys, state and presses with no drawing, which the logbook's spreads press through.
- `src/UI/Menu/Original/CareerLogbookPage.cs`, the base of one logbook tab: its rows, a press, Back and its drawing on the open log or the chart; as it stands, a blank spread.
- `src/UI/Menu/Original/CareerSortiePage.cs`, the base of one sortie step on the logbook's table: the sortie chart over the dimmed strategic chart, the stopwatches on its corners, the rail's steps (the sortie's four by default) and the document rectangle a step fills.
- `src/UI/Menu/Original/CareerSortieBriefing.cs`, the sortie's briefing on that frame: the objectives and known threats pinned on the sortie's map, and the typed orders slip beside it.
- `src/UI/Menu/Original/CareerClipboard.cs`, a clipboard in a sortie step's document column: the board, its sheets and clip, the sheet showing and a lifted sheet's scrolled list.
- `src/UI/Menu/Original/ScenarioEditorScreen.cs`, the scenario editor on the logbook's table (`--scenario-editor`): the scenario list, the order sheet beside the world's chart, markers placed on it, and Save, Import, Export, Duplicate and Remove.
- `src/UI/Menu/Original/CareerSortieFlightCheck.cs`, the sortie's flight check on that frame: the roster clipboard of four seats with their pilot, plane and load cells, and the pick lists a cell lifts it to.
- `src/UI/Menu/Original/CareerSortieDebrief.cs`, the sortie's debrief on that frame: the after-action report and the salvage sheet on a clipboard, beside the chart with each objective stamped met or missed, the wrecks and the ambush pencilled; a co-op guest's is its host's report, read-only.
- `src/UI/Menu/Original/CareerGuestPage.cs`, a co-op guest's page while its host flies a career: the session on a clipboard, the last sortie's result (kills, the fee), FLIGHT LOG onto the host's career read-only, and LEAVE.
- `src/UI/Menu/Original/CareerCoopPage.cs`, a career host's co-op page: the player list on a clipboard, each guest's ACTS switch, HOST CO-OP or CLOSE NETWORK, and CHART.
- `src/UI/Menu/Original/CareerChartPage.cs`, the logbook's Chart tab, the career's hub: the wide map, a port's tag with TRAVEL, the moored note over WAIT A DAY, the skip and the event sortie, the notes (COMING EVENTS opens the Timeline), the stopwatches, CO-OP and the closed log.
- `src/UI/Menu/Original/CareerChartContent.cs`, what the Chart hub writes on its paper: the standing-orders telegram, the coming events and the figures.
- `src/UI/Menu/Original/CareerTimelineContent.cs`, what the Timeline writes: every dated fact the career knows on its day, and the two weeks shown.
- `src/UI/Menu/Original/CareerContractsSpread.cs`, the logbook's Contracts tab: the offers on the left page, the job with its terms and ACCEPT, FLY and ABANDON on the right, on the contract board page's keys and actions.
- `src/UI/Menu/Original/CareerHangarSpread.cs`, the logbook's Hangar tab: the planes and the hold on the left page, the picked plane's condition and the shop queue's job tickets on the right, with QUEUE REPAIR, QUEUE ALL, REFIT (the refit visit on the table), STRIP ALL and the ticket's UP, FIRST and DROP on the hangar page's keys and actions.
- `src/UI/Menu/Original/CareerRefitBlueprint.cs`, REFIT's blueprint on the table: the plane's smoothed top view with its pins, the work order's slot lit, a one-line parts list and the armour and hardpoints.
- `src/UI/Menu/Original/CareerRefitPage.cs`, REFIT's visit on the Hangar tab: the blueprint and the work order's clipboard, its parts, presses and paint sheets, the name box, BOOK THE WORK and SCRAP IT.
- `src/UI/Menu/Original/CareerStandingSpread.cs`, the logbook's Standing tab: a gauge row per faction, the rival gangs with their aces on the right page, each page's list scrolled, on the reputation page's standing keys.
- `src/UI/Menu/Original/CareerCrewSpread.cs`, the logbook's Crew tab: the crew, scrolled, over the Articles and CHANGE on the left page, the recruits with HIRE on the right, or a picked member's personnel file laid over them with FIRE and the raises, on the crew page's keys and actions.
- `src/UI/Menu/Original/CareerMarketSpread.cs`, the logbook's Market tab: one Hold, Item, Shelf and Price table under four filter tabs on the left page, the picked line's text, figures, facts and BUY, BUY ALL, SELL and SELL ALL on the right, with the double-click and Shift-click trades.
- `src/UI/Menu/Original/CareerMarketContent.cs`, what the Market tab trades and says: one line a stock across the shelf and the hold, its prices, buys and sales, flavour text, figures and fits.
- `src/UI/Menu/Original/CareerMarketTexts.cs`, the Market tab's own flavour texts from `CSVM/data/market_texts.json`, overriding the original's prose.
- `src/UI/Menu/Original/CareerAircraftSpread.cs`, the logbook's Aircraft tab: BUY lists the shelf's airframes, SELL the found planes marked PRIZE and the gang's planes; the right page is the pick's sheet (fit, condition, price) with BUY, SELL or KEEP, and a KEEP on a full deck asks which plane to sell, on the port page's keys and actions.
- `src/UI/Menu/Original/CareerZeppelinSpread.cs`, the logbook's Zeppelin tab: the modules' table with the wrecked cells' repairs and the captured zeppelins on the left page, the picked module on the cutaway with its tag, refusals, UPGRADE and repairs on the right, on the port page's keys.
- `src/UI/Menu/Original/CareerLedgerSpread.cs`, the logbook's Ledger tab: the week's money in and out by kind on the left page, the cash, the debt and every entry, scrolled, on the right.
- `src/UI/Menu/Original/CareerTimelineSpread.cs`, the logbook's Timeline tab: this week's days from today on the left page, the next week's on the right, each fact on its day, later ones at the foot, the bridge's WAIT A DAY and skip as the right page's foot plaques.
- `src/UI/Menu/Original/CareerLogbookChrome.cs`, the logbook chrome: the table, the brass tab rail with the gang, day and cash, the tab plates, the open log's two pages and a spread's metrics, plaques, list rows, scrolled lists, tags, the stopwatch and the closed log.
- `src/UI/Menu/Original/CareerWords.cs`, the words every career page's content shares: money, an enum as words, stock names, table cells and the refusals.
- `src/UI/Menu/Original/OriginalBotPanel.cs`, the join board's bot rows: the Bots block with Add Bot and Fill to, and the Edit Bot panel in the lobby's bot faces.
- `src/UI/Menu/Original/OriginalSeats.cs`, the seat rules every Original screen shares (a `partial`): joining, a later seat's frame, the campaign strip.
- `src/UI/Menu/Original/OriginalLocalLobby.cs`, the local Free Flight and Dogfight screens on the Multiplayer Lobby's layout as one standalone module: the map, the rules, seat 0's aircraft, FLY.
- `src/UI/Menu/Original/OriginalSeatPlane.cs`, the shell's per-seat aircraft screen (a `partial`): one joined seat picking on the plane-selection board's shape.
- `src/UI/Menu/Original/OriginalInstantActionScreen.cs`, the Instant Action screen and its Weapon Loadout as one standalone module: the contents list, dropdowns, enemy pages, the Build door, and the decoded ammo chrome over one aeroplane's fit.
- `src/UI/Menu/Original/OriginalWrapupScreen.cs`, the Instant Action wrap-up page as one standalone module: one ended mission's frozen numbers on the notepad, prints that open full size, CONTINUE back to the screen.
- `src/UI/Menu/Original/OriginalPauseBoard.cs`, the Original presentation's pause screen: the mission's own `escape.zrd` sheet over the held world, on the same seam.
- `src/UI/Menu/Original/OriginalRaceTable.cs`, a stunt race's standings drawn on the lobby's Game Scores page at any page corner, the piece every Original race board composes.
- `src/UI/Menu/Original/OriginalScrollBar.cs`, the multiplayer scripts' scroll control, one implementation for Game Scores, the outlaw list and the race board's lists.
- `src/UI/Menu/Original/OriginalRaceResults.cs`, the Original end-of-race screen, engine-free: the lobby on Game Scores with the standings, zone key, splits and three plaques.
- `src/UI/Menu/Original/OriginalRaceBoard.cs`, the Original presentation's end-of-race board over the panes: wakes on the race's end, halts, retires on a new window.
- `src/UI/Menu/Original/OriginalHangarScreen.cs`, the hangar as one standalone module: the name screen, the tabbed hub, the totals page, the inventory.
- `src/UI/Menu/Original/OriginalCampaignScreen.cs`, the campaign as one standalone module: the ten decoded screens over the shared board component.
- `src/UI/Menu/Original/OriginalConnectionScreen.cs`, the Multiplayer Games list the Multiplayer plaque opens, a standalone module over the network door: the search, the Join by Code box, a join followed on a messagebox.
- `src/UI/Menu/Original/OriginalLobbyScreen.cs`, the Multiplayer Lobby as one standalone module: its four tabs, the player list and Ready, the bot controls, chat, LAUNCH! and Leave Game.
- `src/UI/Menu/Original/OriginalOutlawList.cs`, the lobby's outlaw list pane behind Select..., and the map from its rows to the outlaw flags.
- `src/UI/Menu/Original/OriginalTeamBox.cs`, the lobby's CREATE TEAM box behind Create Team.
- `src/UI/Menu/Original/OriginalNetInfoBox.cs`, the GAME INFORMATION and PLAYER INFORMATION boxes the shell stands over a page before a host or a join.
- `src/UI/Menu/Original/OriginalPresentation.cs`, the Original presentation node: the shell drawn through `ComposedBoardView`, seats polled.
- `src/UI/Menu/Original/OriginalArtSizes.cs`, the art measurer every `OriginalShell` host hands it: one art name answered with its pixel size, cached, a movie's read off its sequence header.
- `src/UI/Menu/Original/OriginalAvailability.cs`, Original's availability answer before entry: a refusal reason, or the loaded layout.
- `src/UI/Menu/Original/SyntheticShell.cs`, the synthetic tree's Original shell: the fixture layout decoded, invented string rows, one generated picture per recorded art size, and the whole tree's family list.
- `src/UI/Menu/Original/OriginalAssetManifest.cs`, the required/optional file manifest derived from the layout, the backdrop movies among the optional, and the check over a tree.
- `src/UI/Menu/Original/OriginalRosters.cs`, the Original local lobby's chapters and the eleven stock airframes with their nodes.
- `src/UI/Menu/Original/OriginalCues.cs`, the four cue names Original asks for: a rollover, a press, and an edit box's two sounds.
- `src/UI/Menu/Original/PointerSeat.cs`, seat 0 with the mouse as its `MenuPointer`, the click a press edge and the wheel's steps; device reads injected.
- `src/UI/Menu/InstantActionPresets.cs`, the Table of Contents: the 19 decoded preset scenarios (`Mech3.InstantAction.Presets`) resolved to the setup screens' own cursor positions.
- `src/UI/Menu/CampaignFlightField.cs`, a campaign sortie's humans: joined count, the check showing, and a copy of each guest's allocated plane.
- `src/UI/Menu/BriefingScript.cs`, the reveal script, engine-free: the `Briefing.zrd` reader and the interpreter that runs a state's beat sheet.
- `src/UI/Menu/EscapeDialog.cs`, the `escape.zrd` and `Loading.zrd` reader: the per-mission map with its crop and world window, the memento slot, and the shared parchment, icons and strips.
- `src/UI/Menu/BriefingObjectives.cs`, the briefing's parchment note from a mission's `objectives.zrd`, ordered by priority, which a reveal opcode indexes.

### `src/Display/`, the display rig shared by flight, HUD, boards and headset

- `src/Display/ControlGlyphs.cs`, the swappable per-control picture set, keyed by kind, index and sign the way a binding's control is.
- `src/Display/ControlLine.cs`, one prompt line with a control in the message table's own `%1` slot, as words or as a glyph, and the hint row boards draw.
- `src/Display/HudLayers.cs`, the canvas-layer order for everything drawn over the 3D view: flare, whiteout, cockpit pass, HUD, sun wash, debug overlays, labs, boards, cinemas.
- `src/Display/SplitScreen.cs`, the splitscreen rig: one SubViewport pane per player (2-4), a shared `World3D`, every pane a 3D audio listener.
- `src/Display/BoardFit.cs`, how the original's fixed 800x600 dialog space lands on any window: one uniform scale, the board centred, the rest letterboxed.
- `src/Display/ChromeType.cs`, the type scale for chrome the original never painted: one face, one size ladder in frame units, and metres for a printed distance.
- `src/Display/ChromeSize.cs`, the rungs of that ladder, largest first, from a board's page heading down to an in-flight marker label.
- `src/Display/HeadLockedQuads.cs`, a stereo session's whiteout, flash, sun wash and mission-end fade as head-locked quads copying the flat layers' colours.
- `src/Display/TheaterScreen.cs`, a stereo session's menus, boards, cinemas and cutscenes on a quad ahead of the seated eye, in a dark surround (drawing no world behind a cutscene) or over a dimmed flight.
- `src/Display/CanvasRehost.cs`, the root's canvas layers of chosen numbers drawn into a SubViewport, their controls left in the root's tree.
- `src/Display/TheaterLayout.cs`, the theater screen's seat, size, resolution, hosted layers, cutscene rect and pointer hit, engine-free.
- `src/Display/StereoPair.cs`, the 3D-cinema pair a cutscene plays as on the theater screen: eye cameras, converging frusta and the parallax law, engine-free.
- `src/Display/XrFade.cs`, the comfort fade's clock: every cut lands on a black frame, a view key darkening first, engine-free.
- `src/Display/PanelFocus.cs`, the one rule every flight-hosted panel applies: no widget takes keyboard focus, or a focused button eats the fire key.

### `src/Utils/`, session-wide services

The things every subsystem depends on: the clock, the log, the seed. Changing one of these changes
determinism repo-wide; read `docs/verification.md` first.

- `src/Utils/CullLayers.cs`, the visual-layer bits cameras and geometry agree on (sun, spyglass sun, flat sea, headset, head overlay, world flare band), below every layer that reads them.
- `src/Utils/AiStepCost.cs`, the wall cost of one AI walk over the flight roster and the aircraft it walked, the `--perf` term that attributes frame cost to the AI rather than to the whole frame.
- `src/Utils/AtomicFile.cs`, whole-file replacement through a sibling temp file and one rename, the write path every store of player data uses so a kill or a full disk never leaves a truncated save.
- `src/Utils/AudioBuses.cs`, the four bus names `CSVM/default_bus_layout.tres` ships, so every site that builds an audio player names its category instead of a string.
- `src/Utils/AudioMix.cs`, the player's mix: four 0..100 levels into one gain per category bus, Master multiplying the other three, bus 0 never written, no level read under `--det`, and the child gains captured and restored for a page's preview.
- `src/Utils/BuildVersion.cs`, the build's own version, read once from `application/config/version`; the log's first line and the menu's corner stamp state it.
- `src/Utils/ReleaseCheck.cs`, an exported build's once-per-launch ask of GitHub for a newer release, which the menu's corner stamp names; off with `updates.checkReleases`.
- `src/Utils/Config.cs`, dev tuning-override: typed getters over an optional sparse `config.json` (`res://` in the editor, beside the executable in an export), else the caller's in-code `const`.
- `src/Utils/DisplayModeSetting.cs`, the window's display mode: the saved word against the shipped borderless default, and the one place the window mode is set.
- `src/Utils/EffectPools.cs`, the `effect_pools.json` reader: how many copies of each effect-template root the two stages build, scaled by player count.
- `src/Utils/EffectsLevel.cs`, the original's EffectsLevel option and the clutter fade's squared distance scale it drives, plus the remake's far-fade switch.
- `src/Utils/FolderOpener.cs`, creates a folder if missing and shows it in the system file browser, logging the open or the failure, and refuses in SteamOS Game Mode, answering which of the three happened; the stamp's icons and the profiles folder button use it.
- `src/Utils/GameClock.cs`, the session sim clock every sim consumer takes dt from: run mode (realtime/fixed), halt and single-step, time scale, the holds.
- `src/Utils/GraphicsMode.cs`, the opt-in enhanced-lighting setting, resolved at launch into the one boolean every scene builder reads, and switched live after it.
- `src/Utils/HitchMonitor.cs`, the always-on frame-hitch detector: a frame far costlier than its recent neighbours gets a record; it logs nothing itself.
- `src/Utils/HitchSidecar.cs`, the hitch detector's write path: queues a tripped record and drains it to one `[perf] hitch` line plus one JSON sidecar line.
- `src/Utils/HoldToRepeat.cs`, tap-versus-hold timing for one button: an initial delay, then a repeat every interval until release.
- `src/Utils/HostAddress.cs`, the stable global IPv6 address and the LAN IPv4 address a host names to its guests, with the temporary, deprecated, ULA and link-local addresses excluded.
- `src/Utils/MasterAddress.cs`, a master server's address as the option and the flag spell it, and the URLs of its paths, the socket's under the WebSocket scheme.
- `src/Utils/LocalNetworks.cs`, the IPv4 address and mask of every adapter that is up, read from the system for the LAN search, outside `Net` because that may not name `System.Net`.
- `src/Utils/LineBreaks.cs`, where text may wrap: at spaces and between Japanese characters under the kinsoku rules, shared by the board and subtitle wraps.
- `src/Utils/Lines.cs`, the remake's own player-facing lines by key, from `data/text/<language>/<area>.json`, in the install's language with English as the fallback.
- `src/Utils/Log.cs`, the diagnostic log: a fixed category vocabulary over four levels, a filtered console and an always-complete file sink (`.scratch/logs/`, `logs/` in an exported build).
- `src/Utils/MeasuredRenderTime.cs`, the root viewport's measured render CPU and GPU times, published by the render thread so a frame reads them without waiting for it.
- `src/Utils/MasterVolume.cs`, the developer gain on bus 0: `--volume=` over the `audio.volume` key over silence in a repo run, resolution only, with the player's mix a separate product underneath it.
- `src/Utils/ModFolders.cs`, the folders a mod folder name reads: `Mods/<name>`, and the older `<name>` beside `Mods` before it.
- `src/Utils/MonitorSetting.cs`, the screen the window sits on: the machine's screens labelled, the saved index dropped where no screen answers to it, and the one place the window's screen is set.
- `src/Utils/UserData.cs`, the folder the player's own files live in: Godot's user folder, or `userdata/` beside the executable in portable mode (`portable.txt` or `--portable`).
- `src/Utils/OptionsStore.cs`, version-tolerant JSON persistence of the process-wide options (words, display settings, volume levels) in `user://options.json`, written atomically.
- `src/Utils/PaneReadback.cs`, one frame of a viewport read back off the frame path: an async GPU copy, the image built on a worker, handed to the Danger Zone cameras and the screenshot key.
- `src/Utils/PerfSample.cs`, ambient timed leaf scopes: `PerfSample.Scope(site)` accumulates per site per frame, and a hitch record carries the frame's named work.
- `src/Utils/PhaseCost.cs`, a row of named cost slots behind `--perf`'s `sim_ms=` (the physics tick split by session-simulation phase) and `proc_sites_ms=` (the process pass split by its heaviest consumers).
- `src/Utils/PhysicsTickCost.cs`, the wall cost of one whole physics tick and the tick count a wall second got, measured by a bracket pair spanning the tick.
- `src/Utils/GcTrace.cs`, the `--perf` GC readout: pause per wall second, collections, and the finalizable-object count that sets the pause, per ten-second window.
- `src/Utils/PresentationResolution.cs`, the requested-versus-active menu presentation resolver, force flag, then `--presentation=`, then Original, availability checked separately.
- `src/Utils/ProcessPassCost.cs`, the wall cost of one whole `_Process` pass and how many passes a window held, measured by a bracket pair spanning the pass.
- `src/Utils/EngineGapCost.cs`, the frame time outside every scene-tree callback, split into the engine step after a tick, the end-of-frame flush, the draw and the idle rest.
- `src/Utils/RenderPoses.cs`, the render half of the fixed-tick simulation: the pose a realtime session draws between two simulation steps.
- `src/Utils/RenderScaleSetting.cs`, the render scale: the saved/config `WordSetting` lookup over 50 to 200 percent of native, capped at native under FSR 2.2, resolved once at launch for the four 3D viewports.
- `src/Utils/VrRenderScaleSetting.cs`, the headset's render scale: the flag/saved `WordSetting` lookup over 50 to 125 percent of the runtime's eye size, applied live as OpenXR's multiplier.
- `src/Utils/VrVignetteSetting.cs`, the headset's comfort vignette (off, mild, strong): the flag/saved `WordSetting` lookup over off and the level the comfort quads read.
- `src/Utils/OthersDecalsSetting.cs`, whether other players' own decal pictures are drawn: the flag/saved `WordSetting` lookup over show, read as a seat's build is made.
- `src/Utils/HeadTrackingSetting.cs`, the Head Tracking option (off, on) and its port key: the flag/saved/config `WordSetting` lookup that lets opentrack aim the cockpit head.
- `src/Utils/SpyglassScaleSetting.cs`, the player's spyglass size (100 to 200 percent): the registered `WordSetting` and the factor the flat disc is drawn at.
- `src/Utils/BracketScaleSetting.cs`, the player's bracket size (100 to 200 percent): the registered `WordSetting` and the factor the flat on-screen target box is drawn at.
- `src/Utils/HudModeSetting.cs`, the HUD mode of the outside views (Full, Minimal, None): the saved `WordSetting` lookup, the process-wide mode every pilot pane follows, and the cycle key's step and save.
- `src/Utils/HudLayoutSetting.cs`, the HUD layout of the outside views (Original, Sides, Custom): the saved word and custom placement, the process-wide layout every pilot pane follows, and the editor's save.
- `src/Utils/HudLayout.cs`, a stored HUD layout: one edge-anchored placement in reference pixels per element, and its options-file spelling.
- `src/Utils/SoundModeSetting.cs`, the sound mode (Original or Enhanced Sound) and the Hit Confirm switch, resolved from the options file, Original with no confirm under `--det`.
- `src/Utils/CameraZoomMemory.cs`, the Keep Camera Zoom option and the external-view zoom it remembers in the options file, read by the chase camera.
- `src/Utils/VrQuality.cs`, the VR quality profile: the anti-aliasing, MSAA, shadow level, global illumination and foveation a headset session flies at in place of the flat words, each beaten by its own flag.
- `src/Utils/ResolutionSetting.cs`, the window size: the sizes a screen can hold, the saved one against the screen's own size, and the one place the window size is set.
- `src/Utils/ShaderCensus.cs`, every shader text a suite hands to Godot, as hashes in its report row, so a headless shard's shaders can be shown compiled by a windowed one.
- `src/Utils/Rng.cs`, the session's one master seed and the named subsystem generators every random draw derives from.
- `src/Utils/SceneCopy.cs`, a node subtree's copy in place of `Duplicate()`, which under the separate render thread corrupts memory on any geometry node.
- `src/Utils/ScriptedWindow.cs`, Win32-only window hiding for scripted runs; `ScriptedWindow.Hide()` uses `ShowWindow(SW_HIDE)` on the native window.
- `src/Utils/ShaderTime.cs`, the `csky_time` global uniform: the clock's GPU twin, replacing `TIME` in every generated shader; wraps at 3600 s.
- `src/Utils/LoadProgress.cs`, the load screen's progress under a blocking build: the authored milestone table, the monotonic setter and the throttled repaint pump.
- `src/Utils/LoadGate.cs`, the gate the load screen holds closed while it stands: no game sound, no input to the flight, the pause board or the menus.
- `src/Utils/StartCover.cs`, the session-start cover's ramp: the dark tone, the hold until the first real frame, the one-second fade, and nothing at all under `--det`.
- `src/Utils/StartupProfile.cs`, the always-on `[perf] startup …` line: every session build split into the phases it spends its time in.
- `src/Utils/TextureUpload.cs`, every Image handed to a texture, at creation or repaint, held until the render thread lets go so a queued upload never reads a refilled one or swaps a handle off the main thread.
- `src/Utils/SwitchProfile.cs`, the live graphics-mode switch's per-step stopwatch, written on the switch's log line.
- `src/Utils/TapHoldButton.cs`, one button carrying two actions split by how long it is held; the caller feeds it the button level and switches on the answer.
- `src/Utils/AntiAliasingSetting.cs`, the anti-aliasing method (off, FXAA, SMAA, TAA, FSR 2.2): the flag/saved/config `WordSetting` lookup over the graphics mode's own default, resolved once at launch.
- `src/Utils/ShadowQualitySetting.cs`, the Enhanced sun's shadow quality (off, low, medium, high, ultra): the flag/saved/config `WordSetting` lookup over ultra (high on an integrated GPU, off there at three or four panes), and what each level writes on the sun and the renderer.
- `src/Utils/WallCostBank.cs`, one `--perf` cost meter (bracket, banked milliseconds, worst span, count, tally) and the bracket node; the three cost facades are instances of it.
- `src/Utils/ViewDistance.cs`, enhanced mode's view distance: how much further clutter and puffers draw before their fades, the fog untouched, switched live on an apply.
- `src/Utils/WaterQualitySetting.cs`, the Enhanced sea's water quality (flat, waves): the flag/saved/config `WordSetting` lookup over waves (flat on an integrated GPU), which the session's wave ocean follows live.
- `src/Utils/VegetationQualitySetting.cs`, the Enhanced vegetation's quality (original, rich): the flag/saved/config `WordSetting` lookup over rich (original on an integrated GPU drawing two or more panes), and `RichOn`, what the clutter reads, recut live.
- `src/Utils/VegetationModelsSetting.cs`, how far the Rich vegetation draws its near 3D models (off, near, far): the flag/saved/config `WordSetting` lookup over near on every machine, re-ranged live.
- `src/Utils/CloudShadowSetting.cs`, whether Enhanced draws the cloud shadows (off, on): the flag/saved/config `WordSetting` lookup over on, off under `--det`, read every frame.
- `src/Utils/PostProcessingSetting.cs`, whether Enhanced grades the lit world (off, on): the flag/saved/config `WordSetting` lookup over on, off under `--det`, applied live.
- `src/Utils/VolumetricCloudsSetting.cs`, whether Enhanced draws the volumetric clouds and at which march resolution (off, quarter, half, full): the flag/saved/config `WordSetting` lookup over off, applied live, with an unsaved lab word.
- `src/Utils/GlobalIlluminationSetting.cs`, whether Enhanced lights with SDFGI plus SSIL (off, on): the flag/saved/config `WordSetting` lookup over on, off on an integrated GPU or under `--det`, applied live, with an unsaved lab word.
- `src/Utils/GroundCoverSetting.cs`, how the Rich vegetation draws grass and crops near the camera (off, shells, cards): the flag/saved/config `WordSetting` lookup over cards (off on an integrated GPU), applied live.
- `src/Utils/CloudGlowSetting.cs`, whether Enhanced's volumetric clouds glow round the frame's most significant point lights (off, on): the flag/saved/config `WordSetting` lookup over on (off on an integrated GPU), read every frame.
- `src/Utils/SpeedWispsSetting.cs`, whether Enhanced draws the authored speed cue wisps (off, on): the flag/saved/config `WordSetting` lookup over off, read every step; Original always draws them.
- `src/Utils/ReduceFlashingSetting.cs`, the Reduce Flashing accessibility option (off, on): the flag/saved/config `WordSetting` lookup that keeps the muzzle, round and gun-hit lights dark, read as each light is lit.
- `src/Utils/WordSetting.cs`, one word setting's descriptor: words, key, flag, options-file field, row, fallback, store and live-apply hook, and the flag/saved/config/fallback lookup they share.
- `src/Utils/WordSettings.cs`, the registry of word settings every settings site walks, and `WordValues`, one word per registered setting.
- `src/Utils/SunShadow.cs`, the shadow settings one directional light hands another, which the cockpit pass and the enhanced look share.
- `src/Utils/ViewportQuality.cs`, what the anti-aliasing method and the render scale write on a 3D viewport, in one call the four viewport construction sites share.
- `src/Utils/VSyncSetting.cs`, the frame pacing: the flag/saved/config ladder, and the one place the vsync mode and the frame cap are applied to the engine.
- `src/Utils/WorldBackdrop.cs`, the persistent environment's background: flat black while the menu owns the screen, the sky again at every launch.
- `src/Utils/ScreenKeyboard.cs`, Steam's on-screen keyboard by `steam://` URL, raised for a field a pad press or a tap armed, in SteamOS Game Mode only.
- `src/Utils/ScreenKeyboardField.cs`, one field the on-screen keyboard can be raised for: owner, id, label, live text and whether it is echoed.
- `src/Utils/SteamOs.cs`, whether the run is in SteamOS Game Mode, read once from the environment and settable for a suite.

### `src/Testing/`, the in-engine assertion harness

`--run-tests`'s suites and their fixtures. The units that need no running engine live in
`CSVM.Tests/` instead; the probes and capture tooling the suites share with the game live in
`src/Tooling/`.

- `src/Testing/TestHarness.cs`, `--run-tests`: the suite registry, `TestContext`, the PASS/FAIL/SKIP table, `test-report.json` and the process exit code.
- `src/Testing/FinalizerGate.cs`, `--debug-finalizers`: parks the finalizer thread for a suite and drains it at the suite's end, so a late wrapper finalizer errors beside the suite that dropped it.
- `src/Testing/SuiteShards.cs`, the `shard:<index>/<count>` term and the deterministic weighted division behind it, over `analysis/engine-suite-weights.json`.
- `src/Testing/SuiteRender.cs`, the `render:<kind>` term: which suites run windowed, headless or on synthetic data, from `analysis/headless-limits.json`.
- `src/Testing/SuitePorts.cs`, where each socket-opening suite opens its socket: an offset into this process's `--net-port-base` block, so concurrent shards never share a port.
- `src/Testing/ScreenKeyboardRecorder.cs`, a suite's stand-in for the on-screen keyboard: available, its URLs recorded, the detected state put back on dispose.
- `src/Testing/OriginalWalk.cs`, the shortest cursor walk onto one row of an Original screen, planned over the shell's own spatial step.
- `src/Testing/LoopbackMaster.cs`, the master server's socket side in one process: codes, guest numbers and signal routing, with no ICE servers, for the WebRTC suites.
- `src/Testing/PhaseAttribution.cs`, buckets a build's `StartupProfile` phases into archive/decode, sound preparation and world construction for the report.
- `src/Testing/CountingEmitterFactory.cs`, the no-GPU `IEmitterFactory` fake a suite installs to observe `PUFFER_STATE` emitter lifetime.
- `src/Testing/RecordingEmitterRenderer.cs`, the no-GPU `IEmitterRenderer` fake: keeps a `Puffer`'s particles instead of drawing, so its modes are testable.
- `src/Testing/SuiteCatalog.cs`, the registry of the in-engine suites, discovered from the `[Suite]` attribute on each body and ordered by name, and the checked-in `quick` and `ci` tiers.
- `src/Testing/*Suites.cs`, the domain scenario modules holding the marked suite bodies: puffer, combat, ordnance, Instant Action, AI, campaign, zeppelins.
- `src/Testing/SuiteConstants.cs` / `BurstTimeline.cs` / `SuiteViewers.cs` / `EffectStageSuiteHelper.cs` / `BotSuiteHelper.cs` / `CourseFlight.cs`, shared golden inputs, timeline values and fixtures.
- `src/Testing/MenuSuiteHost.cs`, what a menu suite's host is built from: the launcher's features, silent audio and the suite's scratch stores.

### `src/Tooling/`, runtime and editor tooling

The `--dump-*` probes, capture loop, golden-image hash, glTF export, synthetic-data tree and Godot
editor extensions. The game and `src/Testing/` both depend on it; it reaches into the harness only
to dispatch `--run-tests`.

- `src/Tooling/Probes.cs`, the assertion cores behind the `--dump-*` reports: one pass yields the report text and the verdict a suite asserts on.
- `src/Tooling/EnvelopeMargins.cs`, one flight scenario's distance from every term that could bound it, plus the decoded branches it drove.
- `src/Tooling/GoldenShot.cs`, the engine half of the golden-image tripwire: raw-pixel md5 + GPU adapter, printed on every `--screenshot`.
- `src/Tooling/MemoryAdmission.cs`, the engine's side of the machine-wide memory ledger: a scripted launch below the floor refuses to start, an unadmitted one registers itself.
- `src/Tooling/ProbeRunner.cs`, the `--dump-*`/`--run-tests`/`--*-test`/`--destroy=` probe wrappers the Launcher and the session node quit into.
- `src/Tooling/ShaderDiagnostics.cs`, `--debug-shaders`: the shader census, the frames after a live switch and every frame over 33 ms.
- `src/Tooling/CaptureDirector.cs`, the `--screenshot=`/`--shots=`/`--frames=` capture state machine, F11's camera-pose print and F12's save, ticked from `_Process`.
- `src/Tooling/GltfExporter.cs`, exports the viewer plane subtree to glTF (mesh + livery + baked damage) and its `cockpit1` interior beside it for `--export-gltf=`/F10, on a throwaway duplicate.
- `src/Tooling/CampaignRawList.cs`, the shared exact-index lookup over alternating key/list reader data.
- `src/Tooling/CampaignMissionDocument.cs`, one campaign mission's lossless raw reader document, edit history and verified complete-scope ZIP export.
- `src/Tooling/CampaignMissionEdit.cs`, immutable raw before/after operations and document-bound replay sessions.
- `src/Tooling/CampaignMissionUndoBridge.cs`, the Godot editor-history bridge and its document-lifetime guard.
- `src/Tooling/CampaignMissionDependencyBundle.cs`, one selected mission's materialized read-only dependencies and exact-path availability states.
- `src/Tooling/CampaignMissionImport.cs`, strict complete-scope import from an existing mission ZIP or unpacked directory.
- `src/Tooling/CampaignReferenceRecords.cs`, immutable source locations, reference rules, verdicts, issues and snapshots.
- `src/Tooling/CampaignReferenceExtractor.cs`, source-preserving reference projections and nonblocking unverified-family coverage.
- `src/Tooling/CampaignObjectiveReferences.cs`, exact objective, target-path, world-path and briefing-message references.
- `src/Tooling/CampaignReferenceIndex.cs`, scope-correct field-specific reference indexes and resolvers.
- `src/Tooling/CampaignReferenceDiagnostics.cs`, revision-aware aggregation and inherited-versus-new failure ownership.
- `src/Tooling/CampaignMissionTargets.cs`, exact target flags and label edits with explicit chapter-to-mission copy.
- `src/Tooling/CampaignMissionZeppelins.cs`, exact runtime-selected zeppelin placement, behavior, and damage fields.
- `src/Tooling/CampaignMissionGenerators.cs`, exact generator timing and reference fields with host-relative origin projection.
- `src/Tooling/CampaignMissionObjectives.cs`, ordered objective views, validated directive leaves and atomic number swaps.
- `src/Tooling/CampaignMissionStartAnimations.cs`, revision-bound ordered startup names and exact entry moves.
- `src/Tooling/CampaignMissionReaderSummaries.cs`, read-only map, multiplayer-spawn and effective-animation projections.
- `src/Tooling/CampaignMissionDangerZones.cs`, mission-local danger-zone overrides and read-only chapter ribbon projections.
- `src/Tooling/CampaignDangerRibbonPreview.cs`, a non-interactive top-down chapter ribbon plot.
- `src/Tooling/CampaignMissionPreview.cs`, revision-aware mission overlay projections and exact source selections.
- `src/Tooling/CampaignMissionPreviewWorld.cs`, disposable chapter-world construction, setup and scoped spatial resolution for the editor.
- `src/Tooling/CampaignMissionPreviewPanel.cs`, the opt-in Godot viewport, derived handles and source navigation.
- `src/Tooling/CampaignPlayerInit.cs`, the exact-index typed view that edits a mission's complete `PLAYER_INIT` record without rebuilding its raw objectives tree.
- `src/Tooling/CampaignRosterStarts.cs`, exact-index typed views over roster starts and independently supported AI fields.
- `src/Tooling/CampaignWeatherColor.cs`, shared source-encoding validation for typed weather colors.
- `src/Tooling/CampaignWeatherCloudBand.cs`, the exact-index typed view over `weather.zrd`'s cloud-band geometry and existing colors.
- `src/Tooling/CampaignWeatherPrecipitation.cs`, the exact-index typed view over `weather.zrd`'s top-level precipitation fields.
- `src/Tooling/CampaignWeatherFog.cs`, dynamic exact-index views over `weather.zrd`'s runtime fog-zone fields.
- `src/Tooling/CampaignWeatherLighting.cs`, dynamic exact-index views over `weather.zrd`'s runtime clip and sunlight-zone fields.
- `src/Tooling/CampaignWeatherDiagnostics.cs`, the runtime-derived read-only weather labels and plot values over the editable mission document.
- `src/Tooling/CampaignWeatherPreview.cs`, the Godot control that draws the campaign weather summary's numeric cloud-band and fog-range plots.
- `src/Tooling/CampaignWeatherWind.cs`, the exact-index typed view over `weather.zrd`'s static and random-walk wind fields.
- `src/Tooling/CampaignMissionEditorPlugin.cs`, the Godot editor dock for loading, inspecting, editing and exporting campaign mission reader scopes.
- `src/Tooling/SyntheticData.cs`, `--synthetic-data`: writes an invented `extracted/` tree (the Original shell's files) into scratch, marked synthetic.
- `src/Tooling/SyntheticTextures.cs`, the synthetic run's C1 texture archive, built in memory: one checker record per entry.
- `src/Tooling/SyntheticPlane.cs`, the synthetic run's stand-in aircraft `probe_plane` and nine more: their box-built model in memory.
- `src/Tooling/SyntheticPlaneRecords.cs`, the stand-in aircraft archive's records as code: every node in flat order and one box per mesh.
- `src/Tooling/SyntheticGameData.cs`, the game data a `--synthetic-data` run reads, every model built in memory with no game-file source.
- `src/Tooling/SyntheticMessages.cs`, the synthetic run's invented message table, built in code.
- `src/Tooling/SyntheticImages.cs`, the flat-block JPEG and uncompressed TGA writers the synthetic menu art needs beside PNG.
- `src/Tooling/SyntheticSounds.cs`, the synthetic run's sounds: an in-memory `SoundZbd` of one generated ADPCM WAV per row.
- `src/Tooling/SyntheticZrdr.cs`, the synthetic run's reader scopes built in code: the root's invented records, the empty C1 chapter and the invented missions.
- `src/Tooling/SyntheticMission.cs`, the synthetic run's invented mission addresses: `C1/PROBE1` and the campaign's one story position at `C1/M09`.
- `src/Tooling/SyntheticEffects.cs`, the synthetic run's anim and effect models: a box-built template gamez and a compiled anim archive in memory.
- `src/Tooling/WavWriter.cs`, encodes mono samples as a PCM or MS ADPCM WAV in the layout `WavFile` decodes.
- `src/Tooling/DumpGameFiles.cs`, `--dump`: the game files read through the C# readers, their models written as JSON, PNG and WAV for analysis scripts; never read back.

### `src/Launch/`, the composition root

The process and the per-launch session: the top family bar `Testing`, so nothing else names it.

- `src/Launch/Launcher.cs`, Main.tscn's root: the once-per-process bootstrap, what outlives a session, the menu host, and every path a session starts or ends.
- `src/Launch/FrameInstruments.cs`, the process's frame instruments on wall time: the hitch monitor and sidecar, the rate line, the F14 readout, and the opt-in `--perf`, `--debug-mem` and `--hitch-inject`.
- `src/Launch/NetFlight.cs`, the multiplayer door and the wire a flight carries: the command line's socket, a menu launch's wire and field, the in-flight door upkeep, the lobby landing and the wire's end.
- `src/Launch/SeatFields.cs`, who sits where at a launch: the co-op, lobby Dogfight, command-line and local-bot seat rosters, with each seat's fit and custom plane.
- `src/Launch/LiveSettings.cs`, the Options page's settings on the running process: the pacing, window, graphics mode and word settings at launch, the Options apply's save, and the live graphics switch.
- `src/Launch/LaunchBoards.cs`, the boards the launcher stands with no flight in front of them: the load screen, the graphics switch's blackboard and the `--menu=pauseboard` doors.
- `src/Launch/LaunchAudio.cs`, the process's sound outside a flight: the music channel, the cinemas and boot sequence over it, and the master bus's gain and focus mute.
- `src/Launch/ProcessEnd.cs`, the end of a player's own quit: the process ends after the game's teardown instead of waiting out Godot's.
- `src/Launch/ProcessMenu.cs`, the process's one menu: its host with the presentation and the shared features, seat 0's pointer, the menu's audio, the Original layout and the pause Preferences leaf.
- `src/Launch/GameSession.cs`, the per-launch session node: ordered build steps over one `BuildState`, composing the step modules and mode directors and owning the clock, world root, panes and tick order.
- `src/Launch/BuildState.cs`, the per-build state the session's ordered steps share: paths, archives, the world build's outputs and the running counts.
- `src/Launch/SkyStage.cs`, the sky build step: the weather rig with each rig's domes and deck, the cloud field and banks, and the lens flare (screen rig or world rig).
- `src/Launch/VegetationStage.cs`, the vegetation build step: the clutter, canopy clumps and ground cover, and the one follow every vegetation setting and the graphics switch take.
- `src/Launch/OceanStage.cs`, the wave ocean build step: the chapter's sea and the ocean built or dropped with the graphics mode and Water Quality.
- `src/Launch/SessionProbes.cs`, the build's scripted probes that report and quit, and the `--destroy=`/`--debug-objective=` build-time forces.
- `src/Launch/InspectionLabs.cs`, the build's inspection steps: the parked-plane view and its labs, freecam, anim lab, selection labs, the ocean and vegetation labs, flight labs and debug overlays.
- `src/Launch/SessionBoards.cs`, the whole-window boards over a flight: the pause board and options leaf, the results boards, the menu readers and photo mode.
- `src/Launch/SessionSoundPause.cs`, the game's sound and score held where they stopped while the pause menu halts the clock, and left running under a network match's overlay pause.
- `src/Launch/SessionNet.cs`, the session's end of the wire: the join, the seat list, the state relay, combat, chat, the clock and start gate, and the world links.
- `src/Launch/ProjectileStage.cs`, the flight's shared projectile pool build step and its world, crater, scorch and wash sinks.
- `src/Launch/SessionVoices.cs`, the mission radio and combat voice build step, with the AI skills table the voice and the activation floor read.
- `src/Launch/KillLines.cs`, the kill and crash lines each pane's message stack posts, the roster's AI included.
- `src/Launch/OppositionStage.cs`, the opposition build steps: the `--ai` squadrons, zeppelins, enemy generators and world AA emplacements.
- `src/Launch/ObjectiveReadouts.cs`, the objectives readouts and the objective-site feed on the target cycles, campaign or mission table.
- `src/Launch/EnhancedLook.cs`, the enhanced mode's sun shadows, screen-space passes, tonemap and sky on a sun and an Environment, on or back to the faithful defaults.
- `src/Launch/SwitchCover.cs`, a live graphics switch over a flying world: the flight held, a load board over the window, the switch run once it presents, both dropped when frames settle.
- `src/Launch/TuningWarmup.cs`, the startup pass that registers every `Config` key before the orphan report and `--dump-config` read the registry.
- `src/Launch/MenuAudioService.cs`, the menus' audio host: the music channel, the briefing narration player, the cue player behind `MenuCueTable`, and the AUDIO page's live mix preview.
- `src/Launch/MenuCueTable.cs`, the menu cue table: cue name to wav under the rof tree's `ASSETS/SOUNDS`, the four the globals script binds.
- `src/Launch/MasterServerLink.cs`, the shipped way to the master server over .NET's HTTP and WebSocket clients: the games list fetch and the socket with its two loops.
- `src/Launch/MasterFrames.cs`, the master server socket's read of one whole message, shared by the game and the server.
- `src/Launch/XrSession.cs`, the stereo path when Godot started OpenXR or `--xr-sim` asked for the stand-in: the viewport to the interface, the VR seat's rig placed each frame, the recenter on focus, the boot and frame-pacing log lines.
- `src/Launch/XrRelaunch.cs`, VR mode's restart rules: when a boot or a menu apply restarts the game, the child's arguments, the flat-only runs, the menu's notices.
- `src/Launch/XrShaderCache.cs`, a headset launch's shader cache writes swept as it ends, with a marker that covers a crash, so flat launches never misread them.
- `src/Launch/XrSimInterface.cs`, the `--xr-sim` stand-in headset: an XR interface with a pinned head and no runtime, drawing both eyes side by side.
- `src/Launch/XrEyeFeed.cs`, a tracking-only XR interface whose render-thread pre-render writes the frame's own eye poses into the stereo interior's global uniforms.
- `src/Launch/XrFrameWindow.cs`, the headset's frame pacing in wall-second windows: mean and worst interval, late frames and skipped refreshes.

### `src/Session/`, the session-build layer

The session-build clusters `GameSession` delegates to, in six sub-namespaces, one folder each.
`Objectives` sits at the bottom and names one other (`Campaign`, once).

**`Session.InstantAction`**, one Instant Action mission.

- `src/Session/InstantAction/InstantActionDirector.cs`, the engine side of one Instant Action mission: the actor phases, the sequencer tick and the end-condition wiring.
- `src/Session/InstantAction/IaWrapupSnapshot.cs`, the final numbers an ended Instant Action mission hands its wrap-up, and the in-flight board seam the director drives.
- `src/Session/InstantAction/InstantActionRuntime.cs`, one Instant Action mission's actor set and its end, engine-free: the ace, wingmen, wave draws and objective zeppelin.
- `src/Session/InstantAction/InstantActionWaves.cs`, the decoded wave sequencer, engine-free: the wave counter, the spawn draw against live humans, the fan geometry.

**`Session.Campaign`**, the campaign director, the profile and what a mission leaves in it.

- `src/Session/Campaign/CampaignDirector.cs`, the engine side of a campaign mission: the graph armed against the built world, the roster spawned and launched off its hooks, the attempt recorded.
- `src/Session/Campaign/CampaignRoster.cs`, the engine-free plan of a campaign mission's `aiv` roster: each block's airframe, and its net or its netless escort.
- `src/Session/Campaign/CampaignHumanField.cs`, the human field's rules, engine-free: what a condition naming one aeroplane asks once two to four humans fly.
- `src/Session/Campaign/CampaignDangerZones.cs`, a campaign mission's own danger zones: the `dzpathN` gates its script arms, tracked per human by the stunt gate rule, each carrying its mission's objective number.
- `src/Session/Campaign/CampaignSnapshot.cs`, the Danger Zone photograph a campaign mission writes into the flying profile's directory under the scrapbook row's own `Snap_<mission>_<objective>` name.
- `src/Session/Campaign/CampaignProfileStore.cs`, JSON persistence for one named campaign profile: funds, owned planes, mission records, awards and the destruction log.
- `src/Session/Campaign/CoopPlanePool.cs`, the rule settling each co-op seat's own plane pick: one seat to a plane in seat order, the earlier seat winning a clash, the stock Devastator shared, and the wingman after every human.
- `src/Session/Campaign/CampaignProgression.cs`, the rules that write a profile: an attempt's best-of merge, the monotonic position, the rewards and the skip offer.
- `src/Session/Campaign/CampaignMementos.cs`, the cabin-wall pictures a profile may hang: the award table, which rows a profile holds, and the one bitmap name every screen draws.
- `src/Session/Campaign/CampaignPersistLog.cs`, the cross-mission state log: what a mission left destroyed, carried silently into later missions of the same chapter.
- `src/Session/Campaign/CampaignLoadout.cs`, the bridge between a profile's stored ammunition and ordnance picks and the `LoadoutChoice` a launch hands the session.
- `src/Session/Campaign/ChapterCinema.cs`, which film plays before a campaign chapter, when it plays, and the single handoff to the passenger cabin that follows it.
- `src/Session/Campaign/ClosingCinema.cs`, whether the campaign's closing film plays before the scrapbook a flown mission opens, and the single handoff to that book.
- `src/Session/Campaign/LandingApproachRuntime.cs`, the mid-mission cutscene trigger: `landings.zrd` rows tested against each flying human, and the auto-land offer.
- `src/Session/Campaign/LadderSwitch.cs`, the rope-ladder switch as an engine-free rule and state machine, plus the co-op holder rule deciding which human owns it.
- `src/Session/Campaign/LadderSwitchRuntime.cs`, that switch flown against the built world: the per-human attitude and sensor read, and the definitions it starts.
- `src/Session/Campaign/NetPositionalStartLink.cs`, the landing rows, the ladder switch and the code-raising range gates over the wire: the host decides over the whole field and a guest replays its decision.

**`Session.Roster`**, who is flying and how each got an aeroplane.

- `src/Session/Roster/FlightRoster.cs`, the session's aircraft set: builds the human field in player order and introduces AI aircraft later through one assembly seam.
- `src/Session/Roster/FlightRosterInputs.cs`, the roster's grouped dependency contracts: aircraft resources, world bindings, human-session bindings and the policy.
- `src/Session/Roster/HumanFlightAdapter.cs`, the roster's private seat path, a person's or a network bot's: painted plane, controller, loadout, instruments, damage visuals, spawn, crash rig.
- `src/Session/Roster/AiFlightAssembler.cs`, the roster's private AI path: pilot preparation (a network bot seat's too), model, controller, loadout, damage and crash runtime, and placement.
- `src/Session/Roster/BotSeats.cs`, a network bot seat as its host seats it: a named plane checked, Random resolved (plane mods included off the wire), the pilot-name callsign draw, the rolled personality and the tier's offset.
- `src/Session/Roster/AiAirframePool.cs`, the wave aeroplanes built in the loading screen and held out of the tree, so a launch binds one instead of building it.
- `src/Session/Roster/CrashRigQueue.cs`, the queue of crash rigs for aeroplanes already flying, advanced one build step a frame so a launch costs less on its frame.
- `src/Session/Roster/LiveryResolver.cs`, each player's livery from a `SessionSpec`: the paint catalog, the pattern-mask library and the per-player scheme pick.
- `src/Session/Roster/HumanFieldPlanes.cs`, each human's aircraft from a `SessionSpec`: the per-player pick and the Instant Action override.
- `src/Session/Roster/SpawnPicker.cs`, each player's flight spawn: the shared spawn-list index and the per-player point; also the plain `IFlightStarts`.
- `src/Session/Roster/IFlightStarts.cs`, the spawn-placement seam: one call answering for the whole field, and the `FlightStart` pair every rig is placed from.
- `src/Session/Roster/StartGrid.cs`, the abreast starting grid: every pilot fanned about one anchor spawn, the whole field lifted as one to clear terrain.
- `src/Session/Roster/SharedSpawnStarts.cs`, a race's start: every pilot respawns on player 1's one spawn point and start state, and opens on its own place round the start circle.
- `src/Session/Roster/SpectateHandoff.cs`, the shared pane handoff for a downed pilot whose teammates fly on: the wreck pinned, a spectator camera in the freed pane.
- `src/Session/Roster/RaceSpectate.cs`, a race's final-run spectators: a pane with no run left watches a racer still in one, after the crash camera's time.
- `src/Session/Roster/AirframeSwap.cs`, the three `CALLBACK` codes that hand the player a different airframe in mid mission, and the def and node each names.
- `src/Session/Roster/GeneratorCycle.cs`, the decoded egen launch timing law for one generator, pure and engine-free: composed periods, hold-not-cancel, the credit.
- `src/Session/Roster/AiGeneratorRuntime.cs`, runs a mission's egen generators (`--generators`): the load drops, the cycle stepping, each launch's spawn or release, and a guest's replay of the host's launches.
- `src/Session/Roster/AiVoiceRuntime.cs`, wires the combat-voice dispatcher into a session: the speakers, the damage sources, and the flat radio queue every line plays on.

**`Session.World`**, the simulation step and the non-aeroplane things in the world.

- `src/Session/World/SessionSimulation.cs`, the plain-C# owner of one haltable, ordered session-simulation step; `GameSession` maps its named phases to their owners.
- `src/Session/World/WeatherRig.cs`, loads the mission's weather and drives the per-rig skydome, whiteout, deck and zone gate each frame.
- `src/Session/World/BiomeSky.cs`, a generated biome's own weather state: its weather file as the reader, and the dome, the chapter sky's code takes.
- `src/Session/World/VolumetricClouds.cs`, the raymarched cloud slab in place of the deck, the cloud field and the placed cloud sprites (the Volumetric Clouds option), with rifts in a deck and light shafts under them.
- `src/Session/World/LightingTable.cs`, the shipped Enhanced lighting tune in `CSVM/data/lighting.json`: per chapter, mission and zone sparse blocks with their `clouds` and `gi` layers and the mission `night` flag, read with warnings and written by the lighting lab.
- `src/Session/World/FogViewTable.cs`, the per-view fog and vertex-light table the atmosphere shaders search, so each pane wears its own zone's.
- `src/Session/World/LensFlareRig.cs`, the sun's lens flare: screen-space sprites along the sun-to-centre line plus the wash, one instance per pane.
- `src/Session/World/WorldFlareRig.cs`, the same flare as world quads at sky depth, depth-tested core, Enhanced ring gain; every stereo session and flat Enhanced (`--screen-flare` for the A/B).
- `src/Session/World/WorldEffectsFactory.cs`, builds the impact/destruction effect stages and the per-plane crash runtime.
- `src/Session/World/CutsceneController.cs`, the host a cutscene definition raises its `CALLBACK` codes to, and the session state those codes describe.
- `src/Session/World/ScriptedPathVehicles.cs`, one mission's scripted-path vehicles: the snap onto waypoint 0, the freeze, `START_TAXI`'s release, the handoff back.
- `src/Session/World/SurfaceVehicleRuntime.cs`, builds and steps a mission's `mode ship` hulls: a library-root copy placed on the water, indexed on the runtime.
- `src/Session/World/ZeppelinRuntime.cs`, runs a mission's zeppelins (`--zeppelins`): the placement, the net flight, the per-part damage and kill, the script's arms.
- `src/Session/World/NetWorldLink.cs`, the host-owned world over the wire: AI aircraft as launch, pose, fire, hit, presence and death messages, zeppelin and surface-vehicle paths as periodic samples, destructible health, stage changes and deaths as events, and warp picks.
- `src/Session/World/VersusDirector.cs`, the engine side of one Dogfight: the match and its scoring, the respawn rotation and grants, the host's match state, the rematch and the team modes.
- `src/Session/World/FlagRuntime.cs`, Capture the Flag in a network match: the mission's flags moved, asked for, decided, scored, spoken and posted on every machine.
- `src/Session/World/FlagBanner.cs`, the carried flag under Enhanced: a banner towed behind the carrier in the flag's art, in place of the billboard.
- `src/Session/World/BotOrderLog.cs`, which bot order changes a team mode's host logs, a capped line per seat.
- `src/Session/World/StuntRaceBots.cs`, the stunt race bots a machine flies, stepped on their objectives and rerun while the window is open.
- `src/Session/World/ZeppelinVersusRuntime.cs`, Zeppelin vs Zeppelin in a network match: the two hulls on their sides, the host scoring every dead part and ending on a lost hull.
- `src/Session/World/RearmRuntime.cs`, the multiplayer rearm bases in a Dogfight: each machine's own seats restored in full on entering a base that serves them.
- `src/Session/World/NetCutsceneLink.cs`, the cutscene skip over the wire: a guest's skip asks the host, and the host's skip ends the named episode on every guest.
- `src/Session/World/NetChatLink.cs`, the in-flight chat over the wire and its keys: an all-chat to every machine, a team line to the typist's lobby team alone.
- `src/Session/World/StuntRaceDirector.cs`, the engine side of one stunt race: the race and its window, its bots, spectators, best times and reruns, driving the race link.
- `src/Session/World/NetRaceLink.cs`, a stunt race over the wire: each machine reports its own runs, the host keeps the window, board and ending, and a guest's race replicates them.
- `src/Session/World/ZeppelinRuntime.Cannons.cs`, the broadside half of that partial: the cannon wiring, the target and arc gate, the anims and the rounds fired.
- `src/Session/World/TurretEmplacementRuntime.cs`, the world AA emplacements: placed against the built world, in the shared aim pool, stepped after the airships.

**`Session.Objectives`**, the mission script, the rules it runs and the targets it names.

- `src/Session/Objectives/ObjectiveScript.cs`, one mission's parsed `objectives.zrd`: the contiguous `OBJECTIVEn` blocks, in the typed shape the graph runs.
- `src/Session/Objectives/ObjectiveGraph.cs`, the objectives runtime, engine-free: the four-state machine, the rotating completion scan, the conditions, the four endings.
- `src/Session/Objectives/ObjectiveSites.cs`, the flown campaign mission's flagged target sites as targeting candidates, rebuilt from their live source every frame.
- `src/Session/Objectives/ObjectZoneGate.cs`, gives each flown object the zone its own altitude earns against the cloud band, so the band hides what is on its far side.
- `src/Session/Objectives/NetTrailerTargets.cs`, resolves a patrol net's trailer name (`player`, a zeppelin) to a live position, so an anchored net rides its target.
- `src/Session/Objectives/NetDirectorLink.cs`, the objectives graph over the wire: the host publishes every event its graph raises, stamped with its clock, and a guest's replicated graph replays them in order.
- `src/Session/Objectives/NetDirectorCatchUp.cs`, a guest's catch-up on a late director event: applies it, then advances the timers, cutscenes and sounds it started by how late it arrived.

**`Session.Career`**, the career mode's state, engine-free: money, time, planes, crew, stock and contracts.

- `src/Session/Career/CareerState.cs`, one career's state, composing its owned modules (Notoriety, Zeppelin, Voyage, Workshop, Market, Spoils, Hands, Jobs, Legends), and its operations: the day loop with its paydays, restocks and board refreshes, travel, and completing a sortie.
- `src/Session/Career/CareerStore.cs`, JSON persistence for careers under `user://Careers/`, one file each with the previous save kept as a backup.
- `src/Session/Career/CareerTunes.cs`, every economy number the career uses, each a tune, in one class, and a career's tunes derived from its options.
- `src/Session/Career/CareerOptions.cs`, the options a career starts with and saves: starting region and position, economy, pilot death, second chances and Ironman.
- `src/Session/Career/CrewMember.cs`, one crew member: the captain, a pilot with six stats, three hidden ones, a level and its points, traits and injury, or ground crew with one skill; each with an asking wage and morale.
- `src/Session/Career/Articles.cs`, how the crew is paid (wages, shares or mixed) and the morale lines: the paid wage and share, the low-morale skill step, leaving, anger and the traitor chance.
- `src/Session/Career/Heat.cs`, heat's and fame's rules: a sortie's heat and fame, the four heat lines, lawful ports and their fee, the hunted trip's roll, and fame's lift on the board and the recruits.
- `src/Session/Career/Notoriety.cs`, the gang's heat and fame as an owned module of the career state: the region and week a gain marks, the lines' facts, the law's fee and the weekly decay.
- `src/Session/Career/CareerDice.cs`, the career's keyed randomness: a pure function of the career's seed, a stream name and integer keys.
- `src/Session/Career/Ledger.cs`, cash, debt and every entry that moved them; a bill cash cannot cover becomes debt.
- `src/Session/Career/PlaneInstance.cs`, one owned plane: its hangar build, the armour each zone has lost, damaged parts, its kept rockets and the repair quote.
- `src/Session/Career/Hold.cs`, the zeppelin's hold: gun rounds per calibre and kind, rockets per weapon id.
- `src/Session/Career/CareerPorts.cs`, the ports read from `CSVM/data/career_ports.json`, one per original chapter world, Barstow over the generated desert, Waimea over the generated islands, Amarillo over the generated plains and Bluefield over the generated ridge-and-valley, with their regions, positions, owner nations and each region's start port, and `PortState`, what a career keeps of each: shelf, recruits and board.
- `src/Session/Career/Zeppelin.cs`, the gang's zeppelin as an owned module of the career state: nine modules at levels 1 to 3 with their caps and factors, the upkeep, the shipyard's upgrades and gas cell repair, and the wrecked gas cells.
- `src/Session/Career/CareerTravel.cs`, travel's arithmetic between ports: the great-circle km, a trip's days before the factors, the ambush chance and roll, and the `Trip` a quote or a trip returns.
- `src/Session/Career/Voyage.cs`, the gang's ports and travel as an owned module of the career state: every port's state, the mooring and the moored port's shelf, recruits and board, the trip's quote and refusal, the ambush roll.
- `src/Session/Career/Market.cs`, the port's trade as an owned module of the career state: buy and sell prices with the quartermaster and standing, the weekly brokers, and every purchase and sale of rounds, rockets, airframes, guns, engines, planes and crates.
- `src/Session/Career/Hands.cs`, the gang's crew as an owned module of the career state: the roster and the captain, the wage bill and the Articles, morale, hiring and dismissal, experience, levels and stat raises, injury, the best fit skills other rules read, and the traitors.
- `src/Session/Career/Jobs.cs`, the gang's work as an owned module of the career state: the contract taken and its negotiation and reveals, the pending events and their answers, base defences, the moneylender's collectors, and event sorties with their rebels.
- `src/Session/Career/Spoils.cs`, what sorties bring home as an owned module of the career state: the salvage pool and its picks, the cargo hold's crates, found planes, captured zeppelins, and the brig's captives with their ransom, recruiting and release.
- `src/Session/Career/Workshop.cs`, the gang's work queue and the hangar's fitting as an owned module of the career state: every repair and refit in one queue, its daily work and bills, the gas cells' job, and the engines, guns, armour, hardpoints and paint fitted from the hold.
- `src/Session/Career/PortShelf.cs`, one port's shelf: weekly-rolled specialist rounds and rockets, the market's planes and parts, and crates of the port's cheap goods.
- `src/Session/Career/RecruitPool.cs`, one port's weekly recruit pool: seeded pilots and ground crew at their asking wage, hired for nothing.
- `src/Session/Career/ContractBoard.cs`, one port's contract board: daily refill of seeded offers on the port's world within its region's threat floor, each naming an employer and a target faction.
- `src/Session/Career/ContractModifiers.cs`, a contract's weather, night, hidden ambush and hidden bonus objectives, pure in its seed, and the committed per-world weather table.
- `src/Session/Career/Cargo.cs`, the goods a crate holds, each port's price for them, a captured zeppelin's sale and ransom, and the fitted-plane find a captured transport rolls.
- `src/Session/Career/Brig.cs`, a captive held in the brig for ransom: its rank, its fixed ransom and its name, pure in its seed.
- `src/Session/Career/RolledAce.cs`, a bounty's or a duel's ace, pure in its contract's seed: a name from the committed remake-authored list, a stock airframe, a militia's paint, skills 7 to 9 and its budget value.
- `src/Session/Career/SiteCatalogue.cs`, the places on one chapter a generated sortie can use: fixed patrol nets, ground candidates, mission starts, zeppelin starts.
- `src/Session/Career/GeneratedSites.cs`, a site catalogue filled from a generated world's solved ground: lanes joined from the tiles' path pieces over its middle, the lane points on flat ground as candidates, the borrowed chapter's zeppelins re-placed on lane routes, and the world's landmarks, a volcano with a route circling it.
- `src/Session/Career/MissionSpec.cs`, a generated sortie as plain data: the flight's start, wingman seats, enemies by wave, ground targets, objectives, the reserve trigger.
- `src/Session/Career/MissionGenerator.cs`, a contract and a site catalogue into a `MissionSpec`: patrol and strike templates, enemies bought against a threat budget.
- `src/Session/Career/GroundPlacer.cs`, stands a spec's ground targets on the built world through `IGroundProbe`: land, slope, clearance and spacing, searched outward or dropped.
- `src/Session/Career/WorldGroundProbe.cs`, the placer's probe over a built world: rays down, water by surface id, ground by the build's terrain sheets, anything else occupying.
- `src/Session/Career/SortieResult.cs`, what a flown sortie hands back (objectives met, per-plane damage, crashes and bail-outs, kills, stock fired, a record per enemy down) and the outcome the debrief shows.
- `src/Session/Career/SortieOrder.cs`, what the flight check hands the launch: the contract and each seat's plane and full loads, checked against the hold.
- `src/Session/Career/CareerDirector.cs`, the session's career sortie on its contract's world: generates the spec, refusing what that world cannot place, and builds its start, wingmen, enemy waves, copied targets, objectives and ending.
- `src/Session/Career/CareerSorties.cs`, a career sortie's pure builders: the world a contract flies and what it can place, the generated spec, the launch spec and seats, and the in-flight rules the director asks.
- `src/Session/Career/CareerCoop.cs`, a career sortie carried to co-op guests: the host's launch spec as one JSON word, a guest's launch in the seat its host gave it, and the host's debrief as its guests show it.
- `src/Session/Career/Relaunch.cs`, a career captain's relaunch after a down: the spares, the refusal or the standing offer and its pick, and each gang plane's injury roll.
- `src/Session/Career/Site.cs`, a career sortie's targets, hulls and prize: the placed copies, each hull's arming, the broadside, the surrender, boarding and docking, and each objective's test.
- `src/Session/Career/Mooring.cs`, a near career sortie's mooring on the gang's zeppelin: the hull's stow, the cargo-bay drop, the trapeze launch and its film, and the hookup's arming, opening and marker.
- `src/Session/Career/Opposition.cs`, a career sortie's opposition: the enemies, rebels and third parties spawned and counted down, the waves, the double-cross and the raiders' picks.
- `src/Session/Career/Pickup.cs`, a rescue's pickup plane: landed at the site on the path follower, held for its wait, and flown away.
- `src/Session/Career/Train.cs`, a train on a generated world's rail: the rolling stock's copies posed car by car along the line, each a target, stopped by a dead locomotive.
- `src/Session/Career/TrainWorlds.cs`, the generated worlds a train job may fly per biome: a table of the seeds whose solved rail gives a route.
- `src/Session/Career/GangFlight.cs`, a career sortie's gang in the air: the captain's and wingmen's planes, their carried damage and the part rolls of each hit, stock and kills, the captain's orders and the traitor.
- `src/Session/Career/FlightOrders.cs`, the captain's orders to a sortie's AI wingmen: each wingman's standing order, the Talker delay before it obeys, the Hothead's refusal of Cover.
- `src/Session/Career/CareerBriefing.cs`, a campaign-style briefing written from a `MissionSpec`: job, bearing, waves, targets, objectives.
- `src/Session/Career/CareerProse.cs`, a contract's story from the committed prose pool: the employer's pitch for the board and its briefing words, drawn on the contract's seed.
- `src/Session/Career/CareerLandSites.cs`, the committed per-chapter list of land ground candidates that keeps a generated strike off the sea, and of those holding a rescue pickup's run.
- `src/Session/Career/CareerNations.cs`, the committed North American nation polygons in lat/long and which nation a position lies in, or none at sea.
- `src/Session/Career/Factions.cs`, the committed faction table (kind, livery, enemies, jobs offered) and the employer and target faction every contract draws from its seed.
- `src/Session/Career/Scenario.cs`, an authored scenario as a record and its `format: 1` file: the reader that refuses an untrusted file field by field, and the writer.
- `src/Session/Career/ScenarioLibrary.cs`, shipped and player scenario discovery: what loaded with its content hash, and what was skipped with its reason; the player's save, import and removal.
- `src/Session/Career/ScenarioTestFlight.cs`, a scenario's test flight with no career: the flight check's seats, every one a loan, and the launch spec that writes nothing.
- `src/Session/Career/ScenarioMission.cs`, a scenario flown as a career sortie: its flights as the enemies over the generated spec, and its markers (start, entries, targets, assets, waypoints, checkpoints, drop) where it is placed by hand.
- `src/Session/Career/UniqueContracts.cs`, the Instant Action presets and then the loaded scenarios as unique board contracts from a fame line, each flown once and paid by a threat computed from its opposition, a stunt preset as an exhibition paid by the danger zones flown.
- `src/Session/Career/Standing.cs`, the gang's standing with each faction, what a contract moves, and the tiers that set board terms, negotiation points, port prices and stock, and mooring.
- `src/Session/Career/Rivals.cs`, the active rival gangs rolled from the pirate-gang factions and the hated security companies and nations, their named aces' saved roster, the weekly simulation at payday (strength, succession, an offer taken off a board) and the grudge.
- `src/Session/Career/CareerEvents.cs`, the committed table of events between sorties (trigger, conditions, weight, text, choices and their outcomes) and the draw that fires one on arrival, at payday or on a trip.
- `src/Session/Career/Legends.cs`, the Legends acts on the calendar as an owned module of the career state: the committed act table, each act's day and outcome, starting or skipping it on its day, the running act's next mission, the events and base defences it holds until it ends, giving it up, and a met mission's pay, fame, standing and story plane.

### `src/Bindings/`, the input binding model

What a binding is, how one resolves against hardware, and the named actions a polling site asks
for. The registry that turns a device identity into a live pad and the map that holds the actions
both sit on top of these types.

- `src/Bindings/DeviceId.cs`, which device a binding is on, as a value: the one keyboard, the one mouse, a headset's hand controllers, or a joypad named by its stable hardware string.
- `src/Bindings/XrControls.cs`, the hand controllers' buttons and axes by role, each one action of the OpenXR action map on one hand, with the Touch captions; engine-free.
- `src/Bindings/XrControllers.cs`, the hand controllers as an `IDeviceState` and their aim poses, reading zero for an absent hand and with no stereo session.
- `src/Bindings/BindingControl.cs`, the tagged control: a key, a button, a mouse button, one signed half of an axis past a deadzone, a whole axis over an action pair, or one hat direction.
- `src/Bindings/AxisPairs.cs`, the four action pairs a full-axis binding drives and which member is the positive side, plus the absolute lever row, shared by the map, the store and capture.
- `src/Bindings/LeverTakeover.cs`, when a bound throttle lever commands the throttle: only after it moves, until another command arrives while it is still.
- `src/Bindings/Binding.cs`, one control on one named device, plus `ControlValue`, the held/how-far pair every resolution returns.
- `src/Bindings/IDeviceState.cs`, the tick's raw hardware state addressed by device identity; the seam that keeps resolution engine-free.
- `src/Bindings/GodotDeviceState.cs`, the live `IDeviceState` over Godot's `Input` singleton, resolving an identity to an index through a `DeviceRegistry`.
- `src/Bindings/DeviceRegistry.cs`, the joypad index-to-identity table, rebuilt from the connected-pad list rather than trusting an index across a replug.
- `src/Bindings/SeatDeviceState.cs`, the `IDeviceState` a seat reads: the platform's keyboard and mouse, plus the seat's pad set behind a placeholder.
- `src/Bindings/BindingSet.cs`, the bindings one action holds, ORed the way the original ORs its four slots, the deepest deflection winning the analogue read.
- `src/Bindings/InputAction.cs`, the enum of named actions, one per binding a polling site holds, contiguous because the snapshot indexes arrays by it.
- `src/Bindings/ActionMap.cs`, one player's keymap: which control fires which action, with assignment taking a control off every action that held it.
- `src/Bindings/ControlCapture.cs`, what a rebinding screen may capture, and the release-first scan that turns a press into a binding on the seat's identity.
- `src/Bindings/ICaptureDevices.cs`, the hardware a capture reads through: one reader per context, with the pad identity that context's bindings sit on.
- `src/Bindings/StickCapture.cs`, the stick half of a capture: 128 buttons, hat directions, and axes measured from where they rested, a full axis on a pair or lever row.
- `src/Bindings/IStickDevices.cs`, the seam a capture learns a seat's stick identities through, so this namespace never names the stick library.
- `src/Bindings/SeatCaptureDevices.cs`, one seat's capture readers, a `SeatDeviceState` per context over one pad list, on that context's placeholder identity.
- `src/Bindings/BindingLabels.cs`, what a rebinding screen prints: an action's name, a control's keycap name, and a row that counts what it is not showing.
- `src/Bindings/ActionSnapshot.cs`, the tick's resolved values, so two consumers reading one action in one tick get the same answer. No edges and no history.
- `src/Bindings/PlayerActions.cs`, the seam a polling site holds: a map, the tick's snapshot, and the pad-only keyboard gate for splitscreen players.
- `src/Bindings/HandoverLatch.cs`, a control held through a handover reads released until let go: flight's re-entry latch over whole actions.
- `src/Bindings/InputContext.cs`, which set of controls a seat is reading (flight, menu, camera), because one control means different things per mode.
- `src/Bindings/DefaultBindings.cs`, the shipped keymap as data, one map per context, reproducing `docs/controls.md`, and the placeholder a pad default uses.
- `src/Bindings/FlightOrderKeys.cs`, the four flight orders as a seat reads them: a key alone, a pad control only pressed under the held respawn button, which takes the d-pad from its flight actions.
- `src/Bindings/BindingProfile.cs`, one seat's whole input: a map and a `PlayerActions` per context, plus the keyboard gate that applies to all of them.
- `src/Bindings/ControlScheme.cs`, a seat's two remake-only flying choices: the control scheme (Original or Assisted) and the chase camera (Original or Level).
- `src/Bindings/ActiveDevice.cs`, which side of a seat's hardware produced its last real input, and which of an action's bindings a prompt on that side names.
- `src/Bindings/BindingStore.cs`, the versioned JSON keymap file, one per player under `user://`, falling back per action to the shipped default.
- `src/Bindings/SnapLookRows.cs`, the original's eight snap-look direction rows, composed into one head direction, and the move of an old four-row keymap onto them.
- `src/Bindings/LaunchBindings.cs`, where a seat's keymap comes from when the seat is built: the player's saved file, or the shipped defaults, plus seat 1's stick rows.
- `src/Bindings/IStickRows.cs`, the seam seat 1's keymap is completed through from the stick profiles, so this namespace never names the stick library.
- `src/Bindings/PadRumble.cs`, one seat's controller rumble on the original's own effect table, routed to the pads that seat's bindings read.
- `src/Bindings/Pads.cs`, single owner of "which gamepads exist": the phantom-device policy, the launch-time roster split, the focus gate and `--no-pads`.

### `src/Sticks/`, flight sticks through SDL2

The DirectInput-only sticks Godot's SDL3 does not see, read through the pinned `SDL2.dll` and
filling only the models Godot's pad roster lacks.

- `src/Sticks/StickModel.cs`, a stick's identity as a value: the USB vendor and product id every unit of one model reports, printed `231D/0201`.
- `src/Sticks/Stick.cs`, a device listed but unopened (`StickListing`), and an opened one with its axis, button and hat counts (`Stick`).
- `src/Sticks/IStickNative.cs`, the stick library as the roster sees it: pump, list, open, close and raw reads, the seam a test fakes.
- `src/Sticks/Sdl2Sticks.cs`, `SDL2.dll` loaded by absolute path and reduced to its DirectInput joystick backend, behind `IStickNative`.
- `src/Sticks/StickRoster.cs`, the gap-filling roster: hot-plug, the input gate, normalised reads, identical units merged per model, the roster log.
- `src/Sticks/StickQuirks.cs`, the built-in per-model axis corrections (the VKB twists read negated), applied at the roster's one native axis read.
- `src/Sticks/StickDeviceState.cs`, the sticks as an `IDeviceState` keyed by model identity (`stick:231D/0201`), read by seat 1 alone.
- `src/Sticks/StickPump.cs`, the node that loads SDL2 once per process, publishes the live roster and pumps it each frame; hosts `--dump-sticks`.
- `src/Sticks/StickProfile.cs`, one model's bindings in one layout: companions, short name, the ignore flag, rows per context, and rows kept unread.
- `src/Sticks/StickProfileStore.cs`, the profile files: shipped texts read-only, the user directory the only save target, atomic and versioned.
- `src/Sticks/StickProfileResolver.cs`, which file is active per connected model (companions, then user over shipped, then name), and the rows it yields.
- `src/Sticks/StickProfileSet.cs`, the profiles in force, re-selected on every roster change; merges seat 1's keymap and saves an accepted screen.
- `src/Sticks/StickSkip.cs`, seat 1's stick skip press and held state for cinemas, boot cards and in-world cutscenes, read off the stick rows alone.
- `src/Sticks/StickProfiles.cs`, the engine side: `res://data/stick_profiles/`, `user://stick_profiles/`, and the one live set.
- `src/Sticks/StickScreens.cs`, the rebinding screens' save split (player 1's stick rows to the profile files, never the keymap file) and the profiles folder opener.
- `src/Sticks/StickLabels.cs`, a stick's caption prefix for the rebinding screens: its profile's short name, else `Stick` and its model (the Stick column keeps the model only when two unnamed sticks share a row).
- `src/Sticks/StickShape.cs`, the flight-stick shape test: three axes or more, axes 0 and 1 resting near centre in the roster's rest sample.
- `src/Sticks/GenericStickDefault.cs`, the in-memory default for the one stick-shaped unprofiled model: X, Y, Rz, Z lever, two fire buttons, hat menus.
- `src/Sticks/StickSplit.cs`, a device-state filter passing a seat's flight sticks alone or everything but them, so pad and stick rows of one keymap resolve apart.

### `src/Video/`, the MPEG-1 cinema decoder

The managed decoder for the install's ten `.mpg` files, from the container down to pixels and PCM.
It holds no engine type, so it runs in a plain unit test; formats and evidence are in
[`formats/cinemas.md`](formats/cinemas.md).

- `src/Video/MpegMovie.cs`, one cinema opened from its own bytes: the file's declared parameters, the next picture and the next block of sound.
- `src/Video/MpegSystemStream.cs`, the system-stream demultiplexer: each elementary stream joined into one buffer, with the audio packets and their timestamps kept.
- `src/Video/MpegVideoDecoder.cs`, the video decoder: sequence, picture, slice and macroblock, yielding frames in display order on the container's clock.
- `src/Video/MpegAudioDecoder.cs`, the layer II decoder: frame header, bit allocation, scale factors and requantisation, yielding 1152 samples per channel at a time.
- `src/Video/MpegBitReader.cs`, the bit reader every symbol is read through: bit fields, alignment, start-code scanning, the variable-length code walk.
- `src/Video/VideoVlcTables.cs`, the video variable-length code tables as data, each a flattened binary tree walked one bit at a time.
- `src/Video/AudioLayer2Tables.cs`, the layer II tables as data: the header's rates, the four-step lookup to a bit allocation table, and the quantisers it selects.
- `src/Video/DctBlock.cs`, the 8x8 block: scan order, the default quantiser matrices, dequantisation, and the integer inverse transform.
- `src/Video/AudioSubbandSynthesis.cs`, one channel's polyphase synthesis filter bank: 32 subband samples in, 32 PCM samples out, over a 1024-sample history.
- `src/Video/MotionCompensation.cs`, half-pel motion-compensated prediction of one macroblock of one plane, written or averaged into the current picture.
- `src/Video/VideoFrame.cs`, one decoded picture: three 4:2:0 planes, its presentation time, and the BT.601 conversion to RGBA.
- `src/Video/AudioFrame.cs`, one decoded sound frame: 1152 interleaved samples per channel as floats, and the moment the first of them is heard.
- `src/Video/MoviePlayback.cs`, a movie on a clock: the picture due now as RGBA, timed by the frames' own timestamps, looping endlessly on a play count of zero.
- `src/Video/CinemaPlayback.cs`, a cinema playing with its sound: clamped PCM out, the picture clocked by what the device has played, the two streams' start times taken against each other.
- `src/Video/CinemaHandoff.cs`, what every cinema flow shares: the shape of the call that puts a film on screen, the skip-press set, and the latch that opens the next screen once however many times the film says it stopped.

### `src/Extraction/`, the player's game files read in place

Finding the player's game files (install, disc or image), then one module per container and format,
the optional copy, and the layout of unzbd's output a modding folder holds. Only `RememberedInstall` touches the engine, so every decoder runs in a plain unit
test; entries are in [`architecture/Extraction.md`](architecture/Extraction.md), the output layout
in [`formats/extraction.md`](formats/extraction.md).

- `src/Extraction/InstallLocator.cs`, the case-insensitive install lookup: the segment walk, the picked-folder check with its mis-pick messages, and the per-platform candidate list.
- `src/Extraction/RememberedInstall.cs`, the last-used install folder, kept in `user://options.json` to pre-fill the next picker.
- `src/Extraction/GameFileSource.cs`, the one seam loaders read the original's files through: a game-relative path opened case-insensitively from an install folder, and the session's install located in order.
- `src/Extraction/GameFileCopy.cs`, the files a session reads copied out of any source into `<data root>/CrimsonSkiesGame`, written under a temporary name and renamed into place, with progress and cancel.
- `src/Extraction/IsoImage.cs`, the game disc's `.iso` read in place as a game-file source: the primary volume walked once, 8.3 names without versions, each file a window onto the image.
- `src/Extraction/CabinetSource.cs`, the cabinet layer over a disc, `.iso` or raw image: each chapter's paths answered from its `.CAB`, unpacked in memory on first use, the `rtextureN` names restored.
- `src/Extraction/Cabinet.cs`, a Microsoft cabinet's tables and one folder's unpacked output, stored or LZX.
- `src/Extraction/LzxDecoder.cs`, the LZX decompressor behind `Cabinet`, with the E8 call translation.
- `src/Extraction/RawCdImage.cs`, a raw CD image (`.cue`/`.bin`/`.img`, CloneCD `.ccd`/`.img`) read in place: its first data track's sectors translated to the 2,048-byte volume `IsoImage` reads.
- `src/Extraction/CueSheet.cs`, the `.cue` sheet read for its first track: the image file found beside it without regard to case, the track's mode and extent in that file.
- `src/Extraction/ZbdArchive.cs`, the named-entry `.zbd` container of `zrdr.zbd` and the sound archives: the table read and checked, each payload read on demand, and the collision rename of a repeat.
- `src/Extraction/RofFiles.cs`, the UI half read in place: both archives' members, the `.BM` PNGs, the cinemas, `ui_strings.json` and `menu_layout.json`, bound to the launch's data root.
- `src/Extraction/RofTree.cs`, the one upper case every `RofFiles` path is held in and the name mapping its readers share.
- `src/Extraction/RofArchive.cs`, the `.rof` UI archive read from memory: the directory tree walked without inflating, each member inflated on demand.
- `src/Extraction/BmTexture.cs`, one paint-shop `.BM` split into its shading map and its three paint-region masks as RGB.
- `src/Extraction/PngWriter.cs`, a managed 8-bit RGB and RGBA PNG encoder, so no image library or engine type is needed to write the `.BM` PNGs and `--dump`'s textures.
- `src/Extraction/PeStringTable.cs`, the Win32 `STRINGTABLE` resources read out of a PE file's bytes, with no Win32 call.
- `src/Extraction/UiStringTable.cs`, the `ui_strings.json` rows: string-table text joined to its `RESOURCE.H` symbol and split from its `[FONTID]` tag.
- `src/Extraction/MenuLayoutDecoder.cs`, `LAYOUT.CSV`, `SCRAPBOOK.CSV`, `RESOURCE.H` and the GUI scripts decoded into `menu_layout.json`.
- `src/Extraction/ZbdManifest.cs`, the 184 ZBD archives a complete install holds, the list the copy and `--dump` walk.
- `src/Extraction/ZbdTree.cs`, the one case unzbd's output tree takes (folders upper, file names lower) and the chapter and mission path mapping under the folder holding it.
- `src/Extraction/SessionPaths.cs`, where unzbd's per-chapter and per-mission output sits under a modding folder or the tests' oracle, in `ZbdTree`'s case, unpacked folder or `.zip`.
- `src/Extraction/PackIndex.cs`, the HD pack folder enumeration both lookups share: zips and subfolders in name order, top folder dropped, an extension filter, a later file winning its key.
- `src/Extraction/HdTextures.cs`, the HD texture packs over `PackIndex`: archive textures by archive and name, `rimage` art, the UI archive's `rof/` paths, a chapter's own entry beating the bare name.
- `src/Extraction/HdModels.cs`, the HD model packs over `PackIndex`: a `.glb` or loose `.gltf` per gamez node name, by airframe, chapter or bare name.
- `src/Extraction/HdSounds.cs`, the sound packs over `PackIndex`: a `.wav` or `.ogg` per original WAV name, and the pack's Enhanced Sound override.

### `src/Net/`, the network seam

What carries bytes between peers: the in-process carrier the suites run on, the ENet carrier a
match ships over, the WebRTC carrier internet play rides, and the one place a build picks between
them. Only the ENet and WebRTC carriers and the port mapping name an engine type, so a session cannot learn
what it is being carried by. The
original's own message set, with ids and guarantees, is in [`org/multiplayer-messages.md`](org/multiplayer-messages.md).

- `src/Net/INetTransport.cs`, the carrier a session sends bytes over: the peer roster, one send per payload with its reliability class and channel, and the listener arrivals are reported to.
- `src/Net/LoopbackConditions.cs`, one direction's wire conditions as a value: a latency, a symmetric jitter about it and a loss probability, every draw from a caller-supplied `Random`.
- `src/Net/SoakCells.cs`, the soak's three shaped link cells, which the loopback suites fly and `--net-shape` takes by name.
- `src/Net/LoopbackTransport.cs`, transports wired to each other in one process through delivery queues: nothing arrives until a step, so a suite owns delivery time and makes its own reorders.
- `src/Net/EnetTransport.cs`, the shipped carrier: the seam over Godot's ENet peer, hosting on a port or joining by address, with every roster change and payload reported out of one poll.
- `src/Net/NetLink.cs`, where a real socket's link stands (`NetLinkState`) as a board reads it through `INetLink`, and how many payloads a link holds before a listener binds.
- `src/Net/NetCarrier.cs`, which carrier a match runs over, chosen once: the door's registration and the command line both open through it, so no edit above the seam changes carrier.
- `src/Net/WebRtcTransport.cs`, the WebRTC carrier: a host listed on the master server and a guest joining by code, negotiated through its socket with STUN and a TURN fallback, the third type allowed to name a Godot networking type.
- `src/Net/WebRtcFraming.cs`, the frame a WebRTC payload rides in: the session channel and a per-channel sequence, with the sequenced discard a WebRTC data channel lacks.
- `src/Net/BoundedQueue.cs`, the one drop-oldest cap on a queue of arrivals held for a later reader.
- `src/Net/MergedTransport.cs`, several host carriers as one roster, so a host takes ENet and WebRTC guests in one session, each guest renumbered from 2.
- `src/Net/ShapedTransport.cs`, a real carrier shaped both ways at one end under the loopback's latency, jitter and loss model, what `--net-shape` puts on the command line's socket.
- `src/Net/NetEndpoint.cs`, a host and port parsed from a typed or command-line address, a bare IPv6 address all host, and written back with the host bracketed.
- `src/Net/NetPorts.cs`, the game and LAN discovery ports this process opens by default: the shipped pair, or the pair `--net-port-base` moves for a test process.
- `src/Net/UpnpPortMap.cs`, a best-effort port mapping through Godot's UPnP client: five outcomes a host can show, never a throw, and never required for a match to be joinable.
- `src/Net/UpnpLease.cs`, the router mapping's rules behind a gateway seam: no add behind a non-public external address, a finite lease, the stale mapping cleared by exact port, and when the door renews.
- `src/Net/IgdAddress.cs`, a gateway's external address read without the engine: its kind (public, private, carrier-shared, reserved) and the description and SOAP text a direct question is made of.
- `src/Net/UpnpPortMemory.cs`, the one port this machine last mapped, kept in the user directory so the next run can clear what a crash left.
- `src/Net/UpnpPinholeMap.cs`, a best-effort IPv6 pinhole in the host's router through the IGD v2 firewall service, found by SSDP and asked over SOAP: never a throw, never required.
- `src/Net/UpnpPinhole.cs`, the IPv6 pinhole's rules behind a gateway seam: no add without a global address, a service and a status that allows it, a finite lease renewed by UniqueID, a crashed run's pinhole cleared only inside its lease.
- `src/Net/IgdPinhole.cs`, the IPv6 firewall service's SSDP, description and SOAP text read without the engine, and the global-address check a pinhole needs.
- `src/Net/UpnpPinholeMemory.cs`, the one IPv6 pinhole this machine last opened, with its lease end, kept in the user directory so the next run can clear what a crash left.
- `src/Net/RouterAccess.cs`, a host's hold on its router: the port mapping and the IPv6 pinhole, each a lease renewed on its own thread and given back on close.
- `src/Net/NetLobby.cs`, a carrier's first listener before any session binds it: the host's session advert and closing word out, the latest of each in, every other payload held for the session.
- `src/Net/NetBuildVersion.cs`, the build's MAJOR.MINOR two peers compare before they play, patch ignored and unknown playing only with unknown, and the lobby's `0x56` message that carries it.
- `src/Net/NetModSet.cs`, a host's plane mods by id, hash and parent, the session's airframe rows a lobby byte names, the join rule a guest checks, and the `0x6E` message.
- `src/Net/LanDiscovery.cs`, the LAN search's datagram pair outside the carrier: a query and a reply of one width, so a responder never amplifies, and the `ILanSocket` seam.
- `src/Net/LanResponder.cs`, an open door's answer to a LAN search: each well-formed query answered with the advert and game port, a bounded count per frame.
- `src/Net/LanSearch.cs`, a guest's broadcast search in rounds under fresh tokens, one query to each target a round: the games that answered, dropped after a round without an answer.
- `src/Net/LanBroadcast.cs`, where a search asks: the limited broadcast and each IPv4 network's directed broadcast once, since Windows sends the limited one out of one adapter.
- `src/Net/LoopbackLan.cs`, the in-process datagram network the suites and aids search on: broadcast to a port, no real socket, no firewall dialog.
- `src/Net/LanDiscoverySocket.cs`, the shipped `ILanSocket` over Godot's UDP peer with broadcast allowed, the second type allowed to name a Godot networking type.
- `src/Net/MasterProtocol.cs`, the master server's wire, compiled by the game and the server alike: paths, type words, limits, the join code and the JSON.
- `src/Net/MasterSocket.cs`, the master server's socket as the carriers speak it, whole messages polled from the frame, with no socket API named.
- `src/Net/MasterRegistration.cs`, a host's listing on the master server: the first send once the socket opens, a change at once, the rest on the heartbeat, and the code back.
- `src/Net/MasterDirectory.cs`, the games list's master-server half: a fetch at most every five seconds, each listed game a row joined by its code, and the listing a host's advert makes.
- `src/Net/NetMessages.cs`, the message vocabulary: one struct per message, each declaring its type word and reliability class, over a shared four-byte header.
- `src/Net/NetDecalMessages.cs`, a seat's own decal picture in up to five parts, and the inbox that takes them in order and hands a whole picture to that seat's build.
- `src/Net/NetWorldMessages.cs`, the host-owned world's messages: an AI's pose, fire and hit claim, a generator launch, a zeppelin's and a surface vehicle's path sample, and the world event.
- `src/Net/NetCoopMessages.cs`, the co-op boards' lobby messages: the host's flow one guest follows (screen, mission, round, Ready mask, hangar, result), the host's campaign films, its hangar with each plane's holder, and a guest's plane pick and Ready under a round.
- `src/Net/NetDogfightMessages.cs`, the Multiplayer Lobby's messages: the host's options under a round, the player list, one chat line, the team action and team list, a Stunt Race host's course, and Capture the Flag's ask and flag table.
- `src/Net/NetRaceMessages.cs`, a network stunt race's messages: an owner's run report to the host, the host's race clock, and one racer's leaderboard line with its splits.
- `src/Net/NetTeams.cs`, the team core every team mode shares: a host's free-form named teams and the team launch check.
- `src/Net/NetPositionalMessages.cs`, the positional start: a landing row the host started and for which seat, the ladder holder, and a guest's held auto-land button.
- `src/Net/NetMessageWriter.cs`, the writer and reader cursors every message is packed and unpacked through: little-endian primitives, quantised unit fields, fixed-width text and one counted string form.
- `src/Net/NetClockSlew.cs`, a guest's offset onto host time, walked to each fresh reading over a bounded window rather than written, with one-way readings read forward by half the measured round trip.
- `src/Net/NetClockPing.cs`, the guest's question and the host's answer that measure the round trip, asked every ten seconds as the original's ping is.
- `src/Net/NetHandshake.cs`, what a host hands a joining guest before either flies: the master seed every stream derives from, and the host's session clock at send.
- `src/Net/NetSeat.cs`, one pilot's place in a match: peer, team, person or bot with a bot's skill, flown here and has a pane as two claims, callsign, airframe, paint, seat index and signed score, with the seat index as the whole identity.
- `src/Net/NetSeats.cs`, the roster's rules: sixteen pilots admitted behind sixteen-wide tables, the original's authored seat colours, a host's bot seats, and what makes a roster well formed.
- `src/Net/RemotePoseBuffer.cs`, one remote aircraft's received samples and the pose to draw it at now: placed by sequence on the sender's timeline, played out a fixed delay behind at the fitted sender clock rate, extrapolated along the newest velocity up to a cap, then held, with a tally of its reads and misses.
- `src/Net/AircraftStateCadence.cs`, when an owner puts its own aeroplane on the wire, in simulation steps, and the per-seat sequence each sample carries.
- `src/Net/MatchStateCadence.cs`, when a host repeats the match clock, in simulation steps: a second between ticks, and every change sent where it happens instead.
- `src/Net/NetChannels.cs`, which channel a message rides: one per seat for state and another per seat for fire, since sequenced discard is per sender and channel, and one for the join and every reliable event.
- `src/Net/NetSession.cs`, a session's own end of the wire: typed sends under each type's declared class, dispatch to per-type handlers, the join a host answers with and a guest checks, the host's relay between guests, and the counters a suite reads.
- `src/Net/NetInstruments.cs`, one machine's desync counters over its own traffic: sequence gaps as drops, stale and late arrivals, and reliable events out of their causal order.

### `src/Spec/`, the launch spec

- `src/Spec/SessionSpec.cs`, the launch args as one immutable, engine-free value: `Parse` parses **and** resolves, plus the pure arg parsers the tests reach.
- `src/Spec/HostSpec.cs`, the part of the launch spec about the process: data root, packs and mods, audio, vsync, focus, the control port, logging and the perf probes.
- `src/Spec/LookSpec.cs`, the part of the launch spec about how the world is rendered: sky zone, fog, flare, clutter, enhanced passes, shadows, the map-edge fold, graphics mode, MSAA, mips and texture drop-ins.
- `src/Spec/ProbeSpec.cs`, the part of the launch spec that captures a session or drives and ends it: screenshots, glTF export, the dumps, the headless tests and the texture census.
- `src/Spec/LabSpec.cs`, the part of the launch spec that opens an overlay or a lab: the debug readouts, the weapon lab and the collision views.
- `src/Spec/PlacementSpec.cs`, the part of the launch spec that says where the subject and camera start and how they are seated: the seed and spawn pick, `--pos`/`--direction` and their routing, the view, the look stick and the headset's options.
- `src/Spec/MatchSpec.cs`, the part of the launch spec that holds a match's rules and its network endpoints: co-op, the Dogfight limits, the bot field, the lobby type, the race window, and the host, join, shaping, port and master server flags.
- `src/Spec/AircraftSpec.cs`, the part of the launch spec about the aircraft flown and fought: the planes and panes, weapons and fire, the AI opposition, the assists, the scripted stick and lever, and the liveries.
- `src/Spec/WorldSpec.cs`, the part of the launch spec that says which world and mission a session loads and what populates it: the chapter, mission and scenario, the Instant Action and campaign picks, the stage and node, and the zeppelins, generators, turrets and craters.
- `src/Spec/ModeSpec.cs`, the part of the launch spec that says what kind of session this is and how it starts: the mode votes and their arbitration, the stunt, versus and damage-lab modifiers, the course and course lab, the world build, and the menu, movie, presentation and intro flags.
- `src/Spec/XrSimSpec.cs`, the `--xr-sim[=spec]` stand-in headset as one value: head pose, IPD, eye size, field of view and what a screenshot saves.
- `src/Spec/BasePaths.cs`, the repo and data roots, the located game-file source and the game data read through it, as one value.
- `src/Spec/GameData.cs`, the models a launch reads from the game files (boot scripts, message table, `rimage` art, `planes.zbd`, `soundsh.zbd`, the root `zrdr.zbd`, the UI half's `RofFiles`) and its per-session chapter part (the chapter's textures, world and reader scopes), handed down in place of paths.
- `src/Spec/ModdingFolder.cs`, the opt-in folder of unzbd output read in place of the game files archive by archive: its layout, and the flag-over-saved-option rule.

### `CSVM.Tests/`, the unit tests

- `CSVM.Tests/`, the xUnit project (`dotnet test`): engine-free reader units on hand-authored fixtures + `extracted/` golden counts, skipped when absent; plus eight former in-engine suites moved here as `Probes.*`/plain-static/`StuntMission`/`GaugeCluster` facts.
