---
inclusion: always
---

# Architecture (as found, Godot 4.1 code)

## Networking (high-level multiplayer API, listen-server; updated 2026-12-16)
- `NetworkManager.gd` (autoload): two transports. **Local**: `ENetMultiplayerPeer`, `PORT=12121`, `host_local()` (`create_server`, `add_player()` for itself and on `peer_connected`) and `join_local(ip)` (`create_client`). **Steam**: `steamInitEx(480,false)` in `_ready` (`steam_ok`), `Steam.run_callbacks()` in `_process`, `host_steam()` -> `createLobby(FRIENDS_ONLY, 8)` -> `_on_lobby_created` (lobby data `game`, `SteamMultiplayerPeer.host_with_lobby`, then as host_local). Join via invite in progress (see handover). UPnP was removed entirely (it blocked startup 8 s; deleted 2026-12-16).
- `add_player(id)` instantiates `player.tscn`, names it `str(id)`, emits `instance_player`. `World.gd` adds it as child of World at a free `SpawnPoints/SP_*` (`get_free_spawn_transform`: no player within 2 m, falls back to any). The host frees a player node on `peer_disconnected` (`NetworkManager.remove_player`); the spawner removes it on clients.
- `World.tscn` has a `MultiplayerSpawner` (spawn_path `..`, scene `player.tscn`, limit 8) which replicates the host-added players to clients.
- Authority: `Player._enter_tree` sets `multiplayer_authority = name.to_int()`. Only the authority processes input/physics.
- `Player.tscn` `MultiplayerSynchronizer` replicates: position, Head rotation, rotation, AnimationTree condition params (dance/death/jump/...), and others (see `SceneReplicationConfig_ngspo`).
- RPCs are event-driven (updated 2026-12-17; the 100 Hz `RPC_Timer` is gone): `updateAim(id, aim)` (any_peer, reliable, call_local) is sent from `_input` when Aim is pressed or released, with `aim` = RMB held and not `pause_mouse_movement`; `spawnBullets()` (authority, reliable, call_local) is sent once per shot and runs `shoot_arrow()` on every peer. Shot condition: aiming, drawn for `draw_time` (1.07 s), not reloading, not under a ceiling, not dead, skill tree closed. A shot ends the aim state on every peer (RMB must be pressed again).
- Not synced by the `MultiplayerSynchronizer` (only position, rotation, head rotation, AnimationTree conditions are): `aiming`, `is_dead`, `score`. Each peer keeps its own copy, set by RPC or by its own arrow hit logic. A late joiner does not see an ongoing aim.
- `NetworkManager` connects `multiplayer.server_disconnected` once; on a client it swaps in an offline peer, a fresh ENet peer, frees all `Players` nodes and emits `server_lost`; `MainMenu` then shows the main menu and releases the mouse.
- Arrows are NOT replicated. Each peer instantiates its own arrow via the `spawnBullets` RPC and simulates it locally (arrow synchronizer removed 2026-12-21: names differ per peer and reparenting broke its paths). Landing spots agree closely, not exactly.
- Spawning (2026-12-21): `World.get_free_spawn_transform()` is a coroutine (waits while all points are taken) and returns global transforms (`SpawnPoints` sits 6 m up on purpose, players drop in). The joiner keeps physics off until `set_spawn` arrives, otherwise it can land on the host's copy at the origin and get launched by the moving-platform velocity.

## Player (`Scripts/Player.gd`, `CharacterBody3D`, group `Players`)
- FPS controller: walk/run/crouch, jump, mouse look (Head pitch, body yaw), crouch with ceiling `RayCast3D`.
- Mixamo archer skeleton (`GeneralSkeleton`), `AnimationTree` state machine driven by `conditions/*` params set every physics frame; `SkeletonIK3D` (`Aim_IK`, chest -> head top, target `Head/IK_Target_Slot/Target`, script `Target.gd` copies Head pitch) for aim pose.
- Bow and arrow on `BoneAttachment3D` nodes (`BA3D_BowHand`, `BA3D_ArrowHand/ArrowSlot`).
- Death: `is_dead` set by an arrow hit (or by the debug key `L`), which triggers the `death` condition. The state machine has `Aim -> Death` too. `respawn_timer` is called by a method track at the end of the Death animation on every peer; it waits 5 s, then (authority only) awaits `World.get_free_spawn_transform()`, teleports and zeroes velocity, then clears `is_dead` and the aim state. While in the `Death` state `_process` stops `aim_ik` and hides the nocked arrow on every peer. Score = arrows that killed a player.
- Aim: hold RMB; `updateAim` starts `aim_ik` and sets the `Aim` condition (Onground -> Aim); a shot or releasing RMB sets `NotAim`. The Onground `outside` condition only fires on a real aim start (`not pause_mouse_movement`), otherwise the sub-machine would end with no animation (T-pose).
- `Decoy` (oak tree instance) is shown by the Disguise skill.

## Arrow (`Scripts/arrow.gd`, `RigidBody3D`, 82 lines)
- Child of the shooting player, waits for `ready_to_shoot`, then `top_level=true` and `apply_impulse` along local Y (tip is +Y; speed = impulse/mass = 20 m/s with mass 0.5).
- Flight: `_integrate_forces` turns the arrow along its velocity every step and casts a ray from the tip (`tip_offset` 0.3828 = `Arrow_Collision` local Y) along `velocity*state.step`, excluding the arrow and the shooter. Reason: `body_entered` fires after the physics solver has already deflected and spun the arrow (tiny capsule shape, default friction 1.0), so reacting in the signal is one step too late.
- World hit (ray): tip placed on the hit point, velocities zeroed, then `stick_to` (deferred): `freeze=true`, `top_level=false`, `reparent(body)`. Colliders in group `Players` are ignored by the ray.
- Player hit (`_on_body_entered`, guarded by `hit_something`): `is_dead=true`, shooter `score+=1`, freeze, then `attach_to_bone` (deferred): collision disabled, nearest bone to the arrow tip in `%GeneralSkeleton`, a `BoneAttachment3D` (external skeleton) under the victim's `ArrowsHit`, arrow reparented into it with a hand-computed local transform. The arrow follows the death animation; `respawn_timer` frees the `ArrowsHit` children.
- A 100 s timer frees arrows that hit nothing.

## Skills
- `skill_tree.tscn` (Control, child of Player) with `SkillNode` buttons (`base_skill_button.gd`, parent/child unlock tree, Line2D connectors). `Skills` key toggles it and the mouse mode.
- `BaseSkill` (Node) -> `Disguise` (rpc `use_skill`/`skill_ended`, scales speeds, swaps visibility of archer and decoy). Triggered by `Trigger_Skill_1`; ends when the player aims (via `SignalRouter.player_disguise_finished`). Only Disguise is implemented. `Draw_Strength.tscn` is an empty stub.

## UI (all inside `World.tscn` under `UI/CanvasLayer`)
- `MainMenu.gd` (menu/pause switching), `PlayMenu.gd` (host/join, IP LineEdit), `OptionsMenu`: hotkey rebinding (`hotkey_rebind_item`), resolution, window mode, SDFGI/SSAO/glow/shadow toggles (`Environ_Options.gd`), audio bus sliders (`sound_item*`), FPS counter, reticle.
- `Signal_Router.gd` relays pause/unpause/disguise signals between Player and UI (player connects its own signals to router methods each time).

## Level / content
- `Stage_1.tscn`: CSG ground + 4 ProtonScatter groups (rocks, grass, flowers, trees) + `Stage_1.tres` scatter cache. World also holds 3 CSGBox3D placeholders in `Stage`.
- Physics engine set to `JoltPhysics3D` in project.godot while ALSO shipping the `godot-jolt` GDExtension addon.
- Environment `_Assets/World.tres`: panorama sky, volumetric fog, tonemap mode 2. Directional light and FogVolume in World. Audio buses: Master, Music, SFX.

## Update 2026-12-22: Player is split into components (D4 done; the older text above still says "Player.gd" for things that moved)
- `Player.gd` is the root: shared state (`is_dead`, `score`, `disable_movement`, `crouch_raycast`), the per-frame call order, spawn RPCs, respawn, fall kill (`kill_height` -30). Children: `Bow` (aim, shoot, reload, RPCs `updateAim`/`spawnBullets`, called as `bow.rpc(...)`), `Movement` (mouse look, speeds, crouch, gravity, jump, `update(delta)` and `apply_lock()`), `AnimationDriver` (all AnimationTree conditions). Pattern: component reads the root via `get_parent()`, root calls components, components have no `_physics_process`. Full description in `docs/architecture.md` ("Player components").
- Rules worth remembering: `crouch_raycast` is only computed on the authority, so roof rules are decided there and sent in the RPC value; "dancing" and "dead" are read from the AnimationTree playback node / `is_dead`; `ready_to_shoot` stays on `Player`; `Disguise.call_rpc_skill_ended()` is gated by authority + `active` because every player's Disguise node is connected to the global SignalRouter.
- Gameplay rules added: dance (taunt) blocks movement, jump, mouse look, aim, skills until the animation ends and is refused while crouched; no aim/stand/run animation under a low roof; Disguise toggles on key 1 (Tab-menu level 1/2/3 = 0/50/100% speed), ends on aim, dance, key 1 or respawn; falling below `kill_height` kills.

## Update 2026-12-24: synced gameplay facts (D3 steps 1-6 done; the "Not synced ... `aiming`, `is_dead`" bullet above is outdated)
- `Player` exports `on_floor`, `input_dir`, `crouching`, `sprinting`, `dancing`, `is_dead` (On Change, reliable, Spawn on). Remote copies run `_physics_process` but return early, so everything remote peers need comes from these facts. `AnimationDriver.update_synced()` derives all AnimationTree conditions from them on every peer; the 15 old animation-parameter rows were removed from the synchronizer. Still replicated: position, rotations, `Nocked_arrow:visible`, name/score text, and (until step 7) the `Aim`/`NotAim` conditions. `aiming` is still set by the `updateAim` RPC only (step 7 replaces it).
- Rule: AnimationTree transitions must be driven by levels read at evaluation time. A one-physics-tick pulse is lost when several physics ticks run per rendered frame (30 fps is enough); this caused the stuck falling/dance/death animations.

## Update 2027-01-01: passives, late joiners, feedback (see `docs/architecture.md` for the full text)
- Passives now coded: Athlete, Uncanny Reflexes, Blur (rolled after Uncanny), Draw Strength (host sends the level to all peers with `World.set_draw_level`, stored in `Player.draw_level`, not synced by the synchronizer). Arrow speed is `Bow.base_speed` x the Draw Strength multiplier.
- Late joiners: `Player.set_spawn` -> `World.request_skill_state` on the host -> per-player `set_draw_level` / `set_hidden` / `set_disguised` / `set_dodging` with `rpc_id(joiner, ...)`.
- Refused buys/sells answer with `World.show_message`. Skill buttons show the next price (`Price` label).
- Rule: a ray query against the forest map can return `collider = null` (ProtonScatter's raw physics body); always guard it.
