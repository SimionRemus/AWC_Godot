# AWC architecture (current state)

This describes how the game works today (Godot 4.7, after the 4.1 upgrade). For the planned changes, see [refactor-plan.md](refactor-plan.md).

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
- UPnP port mapping is disabled (it blocked startup for 8 s on this network).
- The host creates every player node (`NetworkManager.add_player`, called for itself and on `peer_connected`). `MultiplayerSpawner` copies it to the clients.
- Each player node is named after its peer id. `_enter_tree` sets the multiplayer authority to that id, so **each client simulates its own movement** and the `MultiplayerSynchronizer` sends it to the others.
- The synchronizer replicates 22 properties: position, rotation, head pitch, 15 `AnimationTree` parameters, nocked arrow visibility, and the name and score label texts.
- A 0.01 s timer (`RPC_Timer`) sends two **reliable** RPCs from every player at up to 100 Hz: `updateAim` and `spawnBullets`.
- Arrows are not spawned through the network. Every peer creates its own local arrow when it receives `spawnBullets`. Every peer runs the hit logic on its own copy.

## Gameplay flow

1. Main menu, then Play, then Host Local / Join Local (IP field) or Host Steam (join by Steam invite).
2. The player spawns at a random spawn point. A joining player asks the host for one (`request_spawn_point` / `set_spawn` RPCs).
3. Hold RMB to aim (IK bends the chest towards the camera target), press LMB to shoot, then a reload timer runs.
4. An arrow hitting a player sets `is_dead` and increments the shooter's `score`. There is a 5 s respawn at a random spawn point.
5. Tab opens the skill tree. Key 1 triggers Disguise: you get slower, your archer is hidden, and a tree is shown instead. Disguise ends when you aim.

## Scripts

| Script | Role | Lines |
|---|---|---|
| `Scripts/Player.gd` | input, movement, crouch, animation conditions, aim/IK, shooting, respawn, pause, RPCs | ~300 |
| `Scripts/arrow.gd` | arrow flight and hit handling | ~30 |
| `Scripts/Autoloads/NetworkManager.gd` | Steam init, local (ENet) and Steam host/join, player creation, (broken) player removal | ~90 |
| `Scripts/Autoloads/Signal_Router.gd` | relays pause/unpause/disguise signals | ~30 |
| `Scripts/World.gd` | places new players at spawn points, menu animation | ~20 |
| `Scripts/MainMenu.gd`, `PlayMenu.gd`, `OptionsMenu.gd`, `Environ_Options.gd`, `UI/*` | menus and settings | small |
| `Scripts/Skills/*` | skill tree buttons, `BaseSkill`, `Disguise` | small |
| `Scripts/UPNP.gd` | port mapping; currently not instantiated (blocked startup for 8 s) | ~40 |

## Problems found

The upgrade-specific items are tracked in `.kiro/steering/upgrade-notes.md`. Architectural problems:

1. **Authority is mixed.** Movement belongs to each client, but hits, deaths and scores are computed on every peer separately and then partly synced. Peers can disagree, and any client could cheat.
2. **Too much network traffic for too little state.** It sends 100 reliable RPCs per second per player for two booleans, and replicates 15 animation-tree parameters every tick instead of the few gameplay states they come from.
3. **Player spawn position is not authoritative.** Joining players appear at (0, 0, 0). Cause not yet confirmed.
4. **Player removal is broken.** `delete_player` looks for `"player " + id`, but nodes are named `id`. `peer_disconnected` is connected only inside `exit_game`, which nothing calls.
5. **Signals connected repeatedly.** `Player.gd` connects `pause`, `unpause` and `player_disguise_finished` to the router every time they fire. This raises "already connected" errors and adds duplicate calls.
6. **`Player.gd` does everything.** Input, physics, animation, combat, networking and UI toggling are interleaved in `_physics_process` and the RPC handlers, so a change in one area easily breaks another.
7. **Arrows depend on their parent.** An arrow is added as a child of the shooter, waits for the shooter's `ready_to_shoot` signal, then detaches. Its speed is hard-coded in `shoot_arrow`.
8. **UI lives inside the level scene.** Menus, settings and gameplay HUD are all in `World.tscn`. Standalone `Scenes/UI/main_menu.tscn` and `play_menu.tscn` exist but are stale and unused.
9. **Dead code and runtime baggage.** The Cyclops level-builder autoload loads in the shipped game. (The HTerrain addon, `GFX_other` and the empty `Draw_Strength` stub were already removed.) There is an unused `world_environment` variable in `OptionsMenu.gd`, and wrong node paths in `Player.gd` and `Target.gd`.
10. ~~**UPnP blocks startup**~~ Measured 8 s here (the router does not answer). The UPnP node creation is now commented out; Steam's relay replaces port mapping for internet play.
