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
- `RPC_Timer` (0.01 s, physics callback) in the player calls `_on_timer_timeout` which RPCs `updateAim` (any_peer, reliable, call_local) and `spawnBullets` (authority, reliable, call_local) at ~100 Hz.
- Arrows are NOT spawner-replicated. Each peer instantiates its own arrow via the `spawnBullets` RPC and simulates it locally; arrow has a synchronizer for position/rotation/visible.

## Player (`Scripts/Player.gd`, `CharacterBody3D`, group `Players`)
- FPS controller: walk/run/crouch, jump, mouse look (Head pitch, body yaw), crouch with ceiling `RayCast3D`.
- Mixamo archer skeleton (`GeneralSkeleton`), `AnimationTree` state machine driven by `conditions/*` params set every physics frame; `SkeletonIK3D` (`Aim_IK`, chest -> head top, target `Head/IK_Target_Slot/Target`, script `Target.gd` copies Head pitch) for aim pose.
- Bow and arrow on `BoneAttachment3D` nodes (`BA3D_BowHand`, `BA3D_ArrowHand/ArrowSlot`).
- Death: `is_dead` set by arrow hit, 5 s `respawn_timer`, random spawn. Score = arrows that killed a player.
- `Decoy` (oak tree instance) is shown by the Disguise skill.

## Arrow (`Scripts/arrow.gd`, `RigidBody3D`)
- Child of the shooting player, waits for `ready_to_shoot`, then `top_level=true` and `apply_impulse` along local Y. On body hit: players -> `is_dead=true`, `score+=1`, reparent to victim `ArrowsHit`; world -> freeze and reparent to body. Timer (100 s) frees it if it never hit anything.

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
