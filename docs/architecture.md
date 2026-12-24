# AWC architecture (current state)

This describes how the game works today (Godot 4.7, after the 4.1 upgrade; updated 2026-12-17). For the planned changes, see [refactor-plan.md](refactor-plan.md).

## Detailed diagrams

- [architecture-detail.svg](architecture-detail.svg): every script and node group, with the calls, signals, RPCs and replication between them.
- [skill-tree.svg](skill-tree.svg): the 26 skills defined in `skill_tree.tscn`, their levels, descriptions and which one has code (only Disguise).

## Scene and node layout (overview)

```mermaid
flowchart TD
	subgraph Autoloads
		NM[NetworkManager<br/>ENet or Steam peer, add_player]
		SR[SignalRouter<br/>pause / unpause / disguise relay]
		CY[CyclopsAutoload<br/>editor addon, unused at runtime]
	end
	subgraph World.tscn [World.tscn - main scene]
		MS[MultiplayerSpawner<br/>spawns player.tscn under World]
		ENV[Environment<br/>WorldEnvironment, light, fog]
		ST[Stage2 = Stage_1.tscn<br/>CSG ground + ProtonScatter props]
		UI[UI/CanvasLayer<br/>MainMenu, PlayMenu, Options, GameplayUI]
		SP[SpawnPoints SP_1..3]
		P1[Player '1' host]
		P2[Player '&lt;peer id&gt;' client]
	end
	NM -- instance_player signal --> World.tscn
	UI -- host / join --> NM
	MS -. replicates .-> P1
	MS -. replicates .-> P2
```

- **World.tscn** is a single big scene: level, lighting, all menus, spawn points, the menu camera animation and music.
- **player.tscn** (6.8 MB) has the character controller, the Mixamo skeleton and its animations embedded inline, bow and arrow attachments, IK, two audio players, name and score labels, a skill tree UI, and a decoy tree.
- **arrow.tscn** is a `RigidBody3D` with a lifetime timer and its own synchronizer.

## Networking model

- Listen server. The host is peer `1`. Two transports, both used through Godot's high-level multiplayer API:
	- **Local**: ENet on port 12121 (`host_local` / `join_local`, blank IP = `127.0.0.1`). For tests on one machine.
	- **Steam**: GodotSteam `SteamMultiplayerPeer` over Steam's relay, AppID 480 (Spacewar) until the game has its own. The host creates a friends-only lobby tagged with the project name (`host_steam`); friends join by Steam invite (`join_requested` -> `joinLobby` -> `lobby_joined` -> `connect_to_lobby`). No IPs or port forwarding. `Steam.run_callbacks()` runs every frame in `NetworkManager._process`.
	- Steam does not work when Godot runs as a Flatpak (the sandbox's PID namespace makes the Steam client kill the game). Use the official Godot binary or an exported build.
- UPnP port mapping was removed (it blocked startup for 8 s on this network; Steam relay replaces it).
- The host creates every player node (`NetworkManager.add_player`, called for itself and on `peer_connected`). `MultiplayerSpawner` copies it to the clients.
- Each player node is named after its peer id. `_enter_tree` sets the multiplayer authority to that id, so **each client simulates its own movement** and the `MultiplayerSynchronizer` sends it to the others.
- The synchronizer replicates position, rotation, head pitch, the nocked arrow visibility, the name and score label texts, the `Aim`/`NotAim` conditions (to be retired with D3 step 7) and six gameplay facts (`on_floor`, `input_dir`, `crouching`, `sprinting`, `dancing`, `is_dead`, On Change and reliable). Every peer derives its AnimationTree conditions from those facts in `AnimationDriver.update_synced()` (D3, steps 1 to 6 done 2026-12-24).
- Two **reliable** RPCs are sent only when something happens (the 100 Hz `RPC_Timer` was removed): `updateAim(id, aim)` when Aim is pressed or released, and `spawnBullets()` once per shot. `aiming` is still set by the RPC only, so a late joiner does not see an ongoing aim (D3 step 7). `is_dead` is synced; `score` is only shown through its label text.
- If the host quits, a client swaps in an offline peer, frees all player nodes and returns to the main menu (`server_lost`).
- Arrows are not spawned through the network. Every peer creates its own local arrow when it receives `spawnBullets`. Every peer runs the hit logic on its own copy.

## Gameplay flow

1. Main menu, then Play, then Host Local / Join Local (IP field) or Host Steam (join by Steam invite).
2. The host places each new player at a free spawn point (none within 2 m, else any). A joining player asks the host for one (`request_spawn_point` / `set_spawn` RPCs).
3. Hold RMB to aim (IK bends the chest towards the camera target). After the draw animation (1.07 s) LMB fires one arrow. The shot lowers the bow; RMB must be pressed again for the next arrow. A reload timer runs between shots.
4. An arrow hitting a player sets `is_dead` and increments the shooter's `score`. The arrow sticks to the nearest bone and follows the death animation. The player respawns after the animation plus 5 s at a free spawn point (`L` is a debug kill). Falling below `kill_height` (-30 m, about 2.5 s of freefall from y = 0) kills the player the same way, without a score for anyone.
5. Tab opens the skill tree. Level the Disguise button (left click +1, right click -1), then key 1 toggles Disguise. Level 1 / 2 / 3 gives 0% / 50% / 100% of walk, sprint and crouch speed. Your archer is hidden and a tree is shown instead. Disguise ends when you press 1 again, aim, dance or die (at the respawn). The key is the input action `Trigger_Skill_1` (rebindable); slots 2 to 4 do nothing yet.
6. `P` starts a taunt (dance). It is refused while crouched. While it plays (about 20 s), movement, jump, mouse look, aiming, shooting and skills are blocked. Starting a dance ends an active disguise.
7. Under a low roof (crouch ray hits) you stay crouched, cannot aim, shoot or stand up in the animation.

## Scripts

| Script | Role | Lines |
|---|---|---|
| `Scripts/Player.gd` | player root: shared state (`is_dead`, `score`, `disable_movement`, `crouch_raycast`), pause and skill-tree toggle, input for Aim/Shoot RPCs, per-frame call order in `_physics_process`, fall kill, respawn, spawn RPCs, `is_dancing()` / `is_crouching()` | ~270 |
| `Scripts/Bow.gd` | child node `Bow`: aim state, draw time, reload, nocked arrow, IK start/stop, `shoot_arrow`, RPCs `updateAim` / `spawnBullets`, `can_shoot()`, `cancel_aim()`, aim sound | ~110 |
| `Scripts/Movement.gd` | child node `Movement`: mouse look, speeds, crouch collider and head height, gravity, jump, `update(delta)` returns the input direction, `apply_lock()` | ~110 |
| `Scripts/animation_driver.gd` | child node `AnimationDriver`: `update_synced()` derives every AnimationTree condition from the synced facts on all peers; `update(input_dir, crouching)` (owner only) arms the dance request; temporary `[ANIMSTUCK]` diagnostic | ~55 |
| `Scripts/arrow.gd` | arrow flight (turn along velocity, ray from the tip), world sticking, bone attachment on player hits | ~80 |
| `Scripts/Autoloads/NetworkManager.gd` | Steam init, local (ENet) and Steam host/join, player creation and removal, host-quit handling | ~110 |
| `Scripts/Autoloads/Signal_Router.gd` | relays pause/unpause/disguise signals | ~30 |
| `Scripts/World.gd` | places new players at free spawn points, stage switch, menu animation | ~50 |
| `Scripts/MainMenu.gd`, `PlayMenu.gd`, `OptionsMenu.gd`, `Environ_Options.gd`, `UI/*` | menus and settings | small |
| `Scripts/Skills/*` | skill tree buttons, `BaseSkill`, `Disguise` | small |

## Player components (D4, done 2026-12-22)

`player.tscn` has three child nodes under the `Player` root: `Bow`, `Movement`, `AnimationDriver`. Rules of the pattern:

- **Call down, signal up.** The root calls its components (`bow.can_shoot()`, `movement.update(delta)`, `animation_driver.update(...)`). A component reaches the root through `@onready var player: Player = get_parent()` and only through it.
- **The root owns the shared state and the call order.** Components have no `_physics_process` of their own. `Player._physics_process` runs, in this order: fall kill, `movement.update`, dance/die handling, `animation_driver.update`, `bow.update_aim_sound`, `movement.apply_lock`, `move_and_slide`. A child's own `_physics_process` would run after the parent's, which would put it after `move_and_slide` and break the order.
- **RPCs on components** work because `player.tscn` is identical on every peer, so `Player/Bow` has the same path everywhere. The authority is inherited from the root (`set_multiplayer_authority` is recursive). Callers use `bow.rpc("updateAim", ...)`.
- **`signal ready_to_shoot` stays on `Player`.** `arrow.gd` awaits `get_parent().ready_to_shoot`, so an arrow must stay a child of the player root.
- **Only the authority knows `crouch_raycast`** (the other peers return early in `_physics_process`). Rules that depend on it, like "no aim under a roof", are therefore decided on the authority and sent as part of the RPC value.
- **"Dancing" is read from the AnimationTree** (`playback` node is `Dance`, plus the press frame), not from a flag, so it cannot get stuck. Same idea for `Bow._process`, which reads `Death`.

## Combat details

- **Arrow flight.** The arrow is a `RigidBody3D` launched with one impulse along its local Y axis (20 m/s). While in flight `_integrate_forces` rotates it to follow its velocity (so it arrives tip first) and casts a ray from the tip along the distance it will cover in the next physics step. On a world hit the tip is placed on the hit point, the arrow is frozen and parented to what it hit. Reason: `body_entered` is emitted after the physics solver has resolved the contact, so the arrow had already bounced and spun before any script could freeze it.
- **Player hits.** Handled in `_on_body_entered`: `is_dead`, score, freeze, collision off, then the arrow is attached to a `BoneAttachment3D` on the nearest bone of the victim's skeleton, so it moves with the death animation. A single bone can look floating or clipped during some frames.
- **Aim and death states.** The player `AnimationTree` has Onground (nested), Aim, Dance, Death, Jump, Land. Death is reachable from Aim, and `respawn_timer` is triggered by a method track at the end of the Death animation. The aim state (IK, nocked arrow, `aiming`) is cleared on death and respawn.

## Problems found

The upgrade-specific items are tracked in `.kiro/steering/upgrade-notes.md`. Architectural problems (status as of 2026-12-17):

1. **Authority is mixed.** Movement belongs to each client, but hits, deaths and scores are computed on every peer separately (each peer's own arrow copy marks its copy of the victim). Peers can disagree, and any client could cheat. *Open (D1, D2).*
2. **Network traffic.** ~~100 reliable RPCs per second per player~~ Fixed: RPCs are event-driven. The animation parameters are no longer replicated; six gameplay facts are, only when they change (D3, steps 1 to 6). Still open: `aiming` (D3 step 7).
3. ~~**Player spawn position is not authoritative.**~~ Fixed: the joiner asks the host (`request_spawn_point` / `set_spawn`). The host picks free spawn points. Open: respawn after death still uses a random point, and `SpawnPoints` has a y offset of +6 that the code ignores.
4. ~~**Player removal is broken.**~~ Fixed: `NetworkManager.remove_player` on `peer_disconnected`, and a client returns to the menu when the host quits.
5. ~~**Signals connected repeatedly.**~~ Fixed 2026-12-21: connected once in `_ready`.
6. ~~**`Player.gd` does everything.**~~ Split into the `Bow`, `Movement` and `AnimationDriver` child nodes (D4, done 2026-12-22, see "Player components" below). D3 (synced gameplay state) steps 1 to 6 are done, `aiming` is open.
7. **Arrows depend on their parent.** An arrow is added as a child of the shooter, waits for the shooter's `ready_to_shoot` signal, then detaches. Its speed is hard-coded in `shoot_arrow`. *Open (D2).*
8. **UI lives inside the level scene.** *Open (D5).* Standalone `Scenes/UI/main_menu.tscn` and `play_menu.tscn` exist but are stale and unused.
9. **Dead code and runtime baggage.** The Cyclops level-builder autoload loads in the shipped game (kept on purpose, excluded from release builds later). There is an unused `world_environment` variable in `OptionsMenu.gd`. The wrong node paths in `Player.gd` and `Target.gd` are fixed.
10. ~~**UPnP blocks startup**~~ The UPnP code and scene were deleted (2026-12-16); Steam's relay replaces port mapping for internet play.
11. **Late joiners do not see an ongoing aim**, because `aiming` is not synchronized. *Open.*

## Synced gameplay state (D3, steps 1 to 6 done 2026-12-24)

The owning peer publishes six plain values on `Player` (`on_floor`, `input_dir`, `crouching`, `sprinting`, `dancing`, `is_dead`). They are `@export` so the synchronizer can list them, and use the On Change mode, which sends reliably and only when the value changes. Every peer, the owner included, runs `AnimationDriver.update_synced()` on them. Late joiners receive the current values when the player spawns, so they see an ongoing dance or death.

**Levels, not pulses.** A condition that is true for a single physics tick is lost when several physics ticks run before the AnimationTree evaluates once, which happens at 30 fps or less. The symptoms were a player stuck in the falling pose after landing, a dance that never started, and a player stuck in the death pose after respawn. All transitions are now driven by levels: `landed` is `on_floor`, `respawn` is "alive while in the Death state", `dance` stays true until the tree has entered Dance (for the owner, for 500 ms after the key press), and `outside` is `not on_floor or dance_wanted or aiming`.

**Testing.** `dev/watch_death.gd` runs scripted two-process scenarios (`late`, `aimkill`, `dance`). Add `--max-fps 30` to emulate a slow machine. The header of the script has the commands.

**Still open:** `aiming` (replaces the `updateAim` RPC and the replicated `Aim`/`NotAim` rows), the nocked arrow visibility row, and the leftover `[ANIMSTUCK]` print. `docs/architecture-detail.svg` was redrawn on 2026-12-24 and shows the current structure; redraw it again once step 7 is done.
