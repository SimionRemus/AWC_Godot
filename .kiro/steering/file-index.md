---
inclusion: always
---

# File index (what is what, so you don't have to open every file)

Verified 2026-12-16 against the working tree. Paths are `res://` relative. "Used" = referenced by a scene/script (by text scan, not a guarantee).

## Entry points
- Main scene: `Scenes/World.tscn` (project.godot `run/main_scene`). Autoloads: `NetworkManager`, `SignalRouter`, `CyclopsAutoload`.
- Physics: Jolt (built in). Renderer: Forward+. Window 1920x1080, vsync off.

## Scripts (`Scripts/`, ~940 lines total)
| File | Lines | Attached to | Purpose / key members |
|---|---|---|---|
| `Player.gd` | 347 | `Scenes/player.tscn` root (CharacterBody3D, `class_name Player`) | Everything player: `_enter_tree` (authority=int(name)), `_process` (skill tree toggle, IK stop while in `Death`), `_input` (mouse look, Aim/Shoot RPC triggers, Esc pause), `_physics_process` (movement + AnimationTree params, `L` sets `is_dead`), `shoot_arrow()`, `respawn_timer()` (clears aim state), RPCs `updateAim(id,aim)`, `spawnBullets()`, `request_spawn_point`, `set_spawn`. State: `is_dead`, `score`, `aiming`, `aim_started_ms`, `draw_time`, `reloading`, `pause_mouse_movement`. Not synced: `aiming`, `is_dead`. Since 2026-12-21: signals connected once in `_ready`; `skill_tree.visible=false` for every copy, Tab only on the authority; joiner has physics off until `set_spawn`; `respawn_timer` awaits `World.get_free_spawn_transform()` (authority only, velocity reset). `spawn_rand_point()`/`spawn_points` unused. Debug prints `[spawn:*]`/`[FAST]`/`[FELL]`/`[SPAWNDBG]` still in (~390 lines now) |
| `arrow.gd` | 82 | `Scenes/arrow.tscn` (RigidBody3D) | Flight (`apply_impulse` after `ready_to_shoot`), `_integrate_forces` (turn along velocity + ray from tip, `tip_offset`), `stick_to` (world hit), `_on_body_entered` + `attach_to_bone` (player hit), 100 s timer |
| `Target.gd` | 16 | `Head/IK_Target_Slot/Target` (Marker3D) | Copies head pitch to IK target. Wrong node path to Camera3D |
| `World.gd` | ~55 | World root | `instance_player()` (awaits a free point, then adds the node), `get_free_spawn_points()`, `get_free_spawn_transform()` (coroutine: returns a point's `global_transform`, waits `spawn_retry_delay` 0.5 s and rechecks while all are taken), exports `use_full_stage`, `spawn_clear_distance` (2.0 m), `spawn_retry_delay`; plays menu animation |
| `MainMenu.gd` | 56 | `UI/CanvasLayer` menu control | show/hide panels, pause/unpause, quit, `_on_server_lost` (back to the menu) |
| `PlayMenu.gd` | ~30 | PlayMenu control | `_on_host_local_pressed`, `_on_join_local_pressed` (blank IP -> 127.0.0.1), `_on_host_steam_pressed`; buttons `HostLocal_btn`, `HostLSteam_btn`, `JoinLocal_btn`; IP not validated |
| `OptionsMenu.gd` | 8 | Options control | Return button |
| `Environ_Options.gd` | 30 | GFX options GridContainer | SDFGI/SSAO/glow/shadow toggles on WorldEnvironment (`%WorldEnvironment`, `%DirectionalLight3D`) |
| `FPS_Counter.gd` | 4 | Label | FPS text |
| `Autoloads/NetworkManager.gd` | 112 | autoload | Steam init + `run_callbacks`, `host_local`/`join_local` (ENet), `host_steam`/`_on_lobby_created` (Steam lobby + `SteamMultiplayerPeer`), `add_player`, signals `disable_ui`, `instance_player`; `remove_player` frees a player node on `peer_disconnected` (UPnP removed); `_on_server_disconnected` + signal `server_lost` (client side host quit) |
| `Autoloads/Signal_Router.gd` | 34 | autoload | signals `pause`, `unpause`, `player_disguise_finished` + relay funcs |
| `Skills/BaseSkill.gd` | 23 | `Scenes/Skills/BaseSkill.tscn` | `class_name BaseSkill`: `skill_name`, `icon`, `is_activateable_skill`, unused `_temp_code_holder` |
| `Skills/Disguise.gd` | 39 | `Scenes/Skills/Disguise.tscn` | RPC `use_skill`/`skill_ended`, speed scaling, visibility swap Archer/Decoy; `skill_level=3` hard-coded |
| `Skills/base_skill_button.gd` | 56 | `Scenes/Skills/base_skill_button.tscn` | `class_name SkillNode`: level 0..3, left/right click, unlock children, Line2D connector |
| `Skills/skill_tree.gd` | 18 | skill_tree root | `class_name SkillTree`; key `Trigger_Skill_1` -> `Disguise.rpc("use_skill")` |
| `UI/hotkey_rebind_item.gd` | 90 | `Scenes/UI/hotkey_rebind_item.tscn` | rebind InputMap actions (first event only) |
| `UI/resolution_control.gd`, `window_mode_control.gd` | 22, 32 | option controls | DisplayServer size / mode |
| `UI/sound_item_slider.gd`, `sound_item_top.gd` | 18, 9 | `Scenes/UI/sound_item.tscn` | bus volume slider (`bus_name` export) |

## Scenes (`Scenes/`)
- `World.tscn` (29 KB): everything menu + level wiring. Node paths: `MultiplayerSpawner` (spawnable `player.tscn`, limit 8), `Environment/{WorldEnvironment,DirectionalLight3D,FogVolume}` (unique names), `Stage` (3 CSG placeholder boxes), `Stage2` (= Stage_1.tscn), `UI/CanvasLayer/{MainMenu,PlayMenu,Options,GameplayUI}`, `Cam_Pivot/Camera3D`, `AnimationPlayer` (MainScreenAnimation), `AudioStreamPlayer` (Music bus), `Arrow_Holder` (empty, unused), `SpawnPoints/SP_1..3` (the `SpawnPoints` node sits at y=+6; spawn code uses each point's local transform and ignores that offset).
- `player.tscn` (6.8 MB, skeleton + 22 animations embedded inline; do not read whole). Paths: `Reload_Timer` (`RPC_Timer` removed), `AP_container/{AP_nock,AP_release}`, `CollisionShape3D`, `CollisionShape3D_crouch`, `RayCast3D`, `Decoy` (oak_1 instance, hidden; its StaticBody layer/mask overridden to 0), `Archer_packed/Armature/GeneralSkeleton/{Akai (skeleton=".." fix), BoneAttachment3D_head, BA3D_ArrowHand/ArrowSlot/Nocked_arrow, BA3D_BowHand/BowSlot/Bow, Aim_IK}`, `Archer_packed/AnimationPlayer`, `Head/{Camera3D, IK_Target_Slot/Target}`, `AnimationTree`, `Name`, `Score` (Label3D), `MultiplayerSynchronizer`, `ArrowsHit`, `Skill_tree`. Group `Players`. Collision layer/mask 255.
- `arrow.tscn` (24 KB): RigidBody3D, `Arrow_mesh/{Shaft,Tip,Fearhers}`, `Arrow_Collision`, `Timer` (100 s). (`MultiplayerSynchronizer` removed 2026-12-21.) Mass 0.5, continuous CD, contact monitor.
- `Stage_1.tscn` + `Stage_1.tres` (13 MB scatter cache): CSG ground `Ground`, ProtonScatter groups Rocks/Grass/Flowers/Trees, uses `addons/proton_scatter/demos/assets/*.tscn`.
- `Skills/{BaseSkill,Disguise,base_skill_button,skill_tree}.tscn`, `UI/{hotkey_rebind_item,resolution_control,sound_item,window_mode_control}.tscn`.
- Stale (unreferenced, remove when `Main.tscn` exists): `UI/main_menu.tscn`, `UI/play_menu.tscn`. Duplicate unused FBX copies: `Scenes/Arrow 1.fbx`, `Scenes/FirstBow 1.fbx` (the used ones are in `_Assets/ArcherAssets/Bow_and_arrow/`).
- Leftover temp files: `Scenes/*.tmp`, `Scenes/Skills/skiF95A.tmp`, `_Assets/Props/Tre8BDD.tmp`, `*.blend1` (owner: clean later).

## Assets (`_Assets/`, 383 MB)
- Used: `ArcherAssets/Archer_packed_akai_diffuse.png` (the only archer texture used), `ArcherAssets/Bow_and_arrow/*.fbx`, `Props/oak1-3.fbx` + `Props/scenes/{oak_1,oak_2,oak_3,maple_autumn_1,maple_autumn_2}.tscn` (node paths fixed after ufbx import), `Textures/kisspng-reticle.png`, `UI/Theme_1.tres` (5 MB), UI textures, `World.tres` (Environment, panorama sky `Sky_HDRI.exr` 97 MB source, imported as 11 MB BPTC texture, no measurable startup cost), `Game_icon.png/.ico`.
- Candidates to delete or dedupe (text scan found no reference; verify before removing): most of `ArcherAssets/*_diffuse/_normal/_StdNM.png` (same images repeated per Mixamo animation), `Archer_packed.glb`, `AnimationLibrary.res`, `akai_e_espiritu.*`, `Props/TreeSet.*`, `Props/scenes/autumn_tree.tscn` (40 MB), `Textures/slot*_*.png` (old terrain splat slots), `Terrain_heightmap.raw`, extra ground/rock PBR textures.
- `audio/`: `sfx/Bow_draw.wav`, `sfx/arrow_fly.mp3`, `sfx/Skills/Disguise/*.wav`, `music/Be Forest - Florence_NOT COMMERCIAL USE.mp3` (license: not for commercial use, replace before any release). Buses (`default_bus_layout.tres`): Master, Music, SFX.
- `Shaders/GlobalScaleShader.gdshader` (world-space measurement grid, used by World's CSG boxes), `GridShader.gdshader` (unused).

## Addons
- `godotsteam` 4.24 GDExtension (Steam API + `SteamMultiplayerPeer`; trimmed to `linux64`/`win64`, `godotsteam.gdextension` edited to match; editor plugin not enabled), `proton_scatter` 4.2.0 (replaced; needed by Stage_1), `cyclops_level_builder` 1.0.1 (KEEP, see below), `ScreenSwitcher` 1.0 (editor window placement helper). Removed: godot-jolt, zylann.hterrain.

## Cyclops (owner decision, 2026-12-16)
- Kept on purpose: used to block out mock maps to test mechanics and skills quickly.
- **It must stay out of shippable builds.** Release checklist item: exclude the addon and the mock maps from the export, and deal with the `CyclopsAutoload` autoload entry (it points at an addon scene, so an export without the addon needs that entry removed; test this when the first export is made, not verified yet). `export_presets.cfg` is git-ignored, so presets are not in the repo.
- Convention: put mock/test maps in `res://dev/maps/` so a single export exclude filter (`dev/*`) covers them.

## Input actions
Forward Backward Left Right (WASD + arrows), Jump, Sprint, Crouch, Dance (P), Die (L, debug), ToggleMouseCaptured (Esc), Aim (RMB), Shoot (LMB), Skills (Tab), Trigger_Skill_1..4 (1..4).

## Dev helpers (`dev/`, not shipped, headers explain usage)
`smoke_host_shoot.gd` (headless host + shoot), `two_peer_move.gd` (host/client processes, movement), `inspect_animation.gd` (animation state dump), `screenshot_player.gd` (windowed screenshot of player 1; needs a display). Also `time_startup.gd`, `steam_init_check.gd`, `steam_host_check.gd` (`-- button` presses the real Steam host button), `spawn_stress.gd` (host + client processes, join/leave loop, one `[RUN]` line per join; add the `nosteam` user arg to skip Steam init). Run with `~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 [--headless] --path . -s res://dev/<file>.gd`.
