# AWC architecture (current state)

This describes how the game works today (Godot 4.7, after the 4.1 upgrade; updated 2026-12-28). For the planned changes, see [refactor-plan.md](refactor-plan.md).

## Detailed diagrams

- [architecture-detail.svg](architecture-detail.svg): every script and node group, with the calls, signals, RPCs and replication between them.
- [skill-tree.svg](skill-tree.svg): the 26 skills defined in `skill_tree.tscn`, their levels, descriptions and which ones have code (Blink, Disguise, Hide, Dodge, Arrow Swap, Athlete, Uncanny Reflexes, Blur, Draw Strength).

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
- **player.tscn** (6.8 MB) has the character controller, the Mixamo skeleton and its animations embedded inline, bow and arrow attachments, IK, two audio players, a name label (debug, to be removed: it makes players easy to spot), a skill tree UI, and a decoy tree.
- **arrow.tscn** is a `RigidBody3D` with a lifetime timer (no synchronizer, arrows are local). Collision layer is 10 (512), mask 511: players (layer 9, mask 511) no longer see arrows through their own mask, so Dodge (player layer 0) lets arrows pass.

## Networking model

- Listen server. The host is peer `1`. Two transports, both used through Godot's high-level multiplayer API:
	- **Local**: ENet on port 12121 (`host_local` / `join_local`, blank IP = `127.0.0.1`). For tests on one machine.
	- **Steam**: GodotSteam `SteamMultiplayerPeer` over Steam's relay, AppID 480 (Spacewar) until the game has its own. The host creates a friends-only lobby tagged with the project name (`host_steam`); friends join by Steam invite (`join_requested` -> `joinLobby` -> `lobby_joined` -> `connect_to_lobby`). No IPs or port forwarding. `Steam.run_callbacks()` runs every frame in `NetworkManager._process`.
	- Steam does not work when Godot runs as a Flatpak (the sandbox's PID namespace makes the Steam client kill the game). Use the official Godot binary or an exported build.
- UPnP port mapping was removed (it blocked startup for 8 s on this network; Steam relay replaces it).
- The host creates every player node (`NetworkManager.add_player`, called for itself and on `peer_connected`). `MultiplayerSpawner` copies it to the clients.
- Each player node is named after its peer id. `_enter_tree` sets the multiplayer authority to that id, so **each client simulates its own movement** and the `MultiplayerSynchronizer` sends it to the others.
- The synchronizer replicates position, rotation, head pitch, the name label text and seven gameplay facts (`on_floor`, `input_dir`, `crouching`, `sprinting`, `dancing`, `is_dead` on `Player`, `aiming` on `Bow`; On Change and reliable). Every peer derives its AnimationTree conditions, the aim IK and the nocked arrow from those facts (`AnimationDriver.update_synced()`, `Bow.update_aim_state()`; D3, done 2026-12-28).
- **Combat RPCs** (phase 4, done 2026-12-28; all reliable and event-driven):
	- `Bow.fire(tf, shot_id)` (authority, call_local): the shooter sends the arrow's start `Transform3D` and a per-shooter counter (`Bow.shot_counter`) once per shot; every peer spawns a local arrow from it, named `Arrow_<shot_id>` under the shooter, so all copies start at the same place and have the same node name.
	- `World.arrow_ignores(shooter, shot_id, victim, skill)` (authority = host, call_local): Uncanny Reflexes or Blur verdict (`skill` names which one, so the right flash plays), see the skills list. Stored in `World.pending_ignores` when it arrives before that peer has spawned the arrow, applied by `World.apply_ignores` from `Bow.shoot_arrow`.
	- `World.arrow_hit(victim, shooter)` (authority = host, call_local): only the host's arrow copy decides a player hit; this RPC sets `is_dead` on every peer and adds 1 to the shooter's score. A hit on an already dead player is ignored.
	- `World.report_suicide()` (any_peer, call_local): the owner sends it when it kills itself (`L` key or falling below `kill_height`); the host subtracts 1 from the sender's score. The sender id comes from the network layer, so a client cannot change someone else's score.
	- `World.set_scores(dict)` (authority = host, call_local): the host pushes the whole score dictionary after every change, and to each new peer on `peer_connected` (late joiners).
	- `Player.snap_back(pos)` (any_peer, accepted only from peer 1): see the plausibility check below.
- **Scores** live in `World.scores` (player name -> int), owned by the host. The HUD `Scoreboard` label (top right of `GameplayUI`) is rebuilt every frame from the players in group `Players`, highest first. A leaver's entry is currently erased; keeping it for rejoins needs a stable identity (Steam ID), because ENet gives a rejoining client a new peer id.
- **Gold and skill purchases** (vertical slice, 2026-12-28): the host owns `World.gold`, `World.streak` and `World.skills`. Kills and suicides change gold in `arrow_hit` / `report_suicide`; each player receives only their own balance (`set_my_gold` by `rpc_id`, private on purpose). Clicking a skill sends `request_buy` / `request_refund` to the host, which checks price, gold and the parent rule and answers the owner with `set_skill_level`. The host also owns the hotkey slots (`World.slots`, pushed with `set_slot`) and the skill cooldowns (`World.cooldowns`, pushed as a length in seconds with `set_cooldown`, because each process's tick clock starts at its own launch). Rules and numbers: [gold-economy.md](gold-economy.md). Known gap: late joiners do not get the skill state (a hidden or disguised player looks normal to them).
- **Movement plausibility check** (D1). On the host, `Movement.host_check()` runs for every remote player. Once per `check_interval` (1 s) it compares the position with the last good one: more than `runSpeed * speed_margin` (15 m/s) horizontally, `jumpVelocity * speed_margin` (9 m/s) upwards or `max_fall_speed` (40 m/s) downwards is logged as `[PLAUSIBILITY]` and the host asks the owner to snap back to the last good position. Grace windows skip the check after a spawn (`spawn_grace_ms`, 3 s), while dead and after a respawn or snap-back (`respawn_grace_ms`, 2 s); both values are guesses, not measured over the internet. The host's own player is not checked (the host is the referee).
- If the host quits, a client swaps in an offline peer, frees all player nodes and returns to the main menu (`server_lost`).
- Arrows are not spawned through the network. Every peer creates its own local arrow when it receives `fire`. Flight and sticking are simulated on every copy (cosmetic); only the host's copy decides player hits.

## Gameplay flow

1. Main menu, then Play, then Host Local / Join Local (IP field) or Host Steam (join by Steam invite).
2. The host places each new player at a free spawn point (none within 2 m, else any). A joining player asks the host for one (`request_spawn_point` / `set_spawn` RPCs).
3. Hold RMB to aim (IK bends the chest towards the camera target). After the draw animation (1.07 s) LMB fires one arrow. The shot lowers the bow; RMB must be pressed again for the next arrow. A reload timer runs between shots.
4. An arrow hitting a player (decided by the host) kills it and gives the shooter +1. The arrow sticks to the nearest bone and follows the death animation. The player respawns after the animation plus 5 s at a free spawn point (`L` is a debug kill). Falling below `kill_height` (-30 m, about 2.5 s of freefall from y = 0) kills the player the same way. A suicide (`L` or a fall) costs the player 1 point.
5. Tab opens the skill tree. Left click buys the next level of a skill, right click refunds one (both checked by the host; the gold is shown top left of the HUD). Unimplemented skills show a grey icon. Buying an active skill puts it in the first free slot of the 4-slot hotkey bar (bottom of the HUD, keys `Trigger_Skill_1..4`, rebindable); a refund to 0 empties its slot without shifting the others; buying is refused when all slots are full. A slot shows a clock-style cooldown shade and the seconds left. Coded skills (all checked by the host, cooldowns counted from the start):
	- **Blink** (cooldown 5 s): teleport along the aim line up to 8 / 12 / 16 m. The line passes through obstacles and stops on the ground layer (2, `grounds`); the end point steps back until the body fits and is not inside an obstacle. Refused while aiming. Ends Disguise.
	- **Disguise** (cooldown 5 s): the key toggles it. Level 1 / 2 / 3 gives 0% / 50% / 100% of walk, sprint and crouch speed. Your archer is hidden and a tree is shown instead. Ends when you press the key again, aim, dance, die, blink or use Hide.
	- **Hide** (cooldown 15 s): invisible to the others for 3 / 4.5 / 6 s at full speed (arrows still hit, the start sound is positional). Ends early on aim, dance, death or Disguise.
	- **Dodge** (cooldown 25 s): for 1 / 1.5 / 2 s the player's collision layer is 0 on every peer, so arrows (own layer 10) fly through and the player cannot be hit; a blue overlay tints the mesh. Aiming, shooting and moving still work. Other players also walk through the dodger.
	- **Arrow Swap** (cooldown 30 / 20 / 10 s by level, child of Blink): the key teleports the owner to the tip of their latest arrow (`Bow.last_arrow`), flying or lodged, at any distance. The host reads its own copy of that arrow, searches back along the arrow's line (up to 2.5 m) for a spot where the capsule fits (Blink's `is_free`/`is_inside`), then sends `apply_swap` to the owner. Refused when the arrow no longer exists, the shooter is dead or dancing. `last_arrow` is cleared while `is_dead`.
	- **Passive skills** (no slot, no key; bought and refunded like the others). Each has a node under `Skill_container` that holds its tunables and effect. The host reads the level from `World.skills`; the owner's own copy reads `World.my_levels` (filled by `set_skill_level`).
	- **Uncanny Reflexes** (3 / 5 / 7 % per arrow, `chance_by_level`) and **Blur** (an identical copy, own node and level): when a shot is created, the host (only) rolls once for every other player in `World.roll_reflexes`. For each player it rolls Uncanny Reflexes first and Blur only if that roll failed (`UncannyReflexes.roll(level)`, `Blur.roll(level)`), and broadcasts `arrow_ignores` for the first success. A player with both skills at level 3 survives about 13.5 % of the hits (1 - 0.93 x 0.93). Each peer then calls `add_collision_exception_with(victim)` on its own arrow copy, so the arrow flies on with no damage and stays valid for Arrow Swap. When the arrow's tip passes within `pass_radius` (0.4 m) of the victim, `play_fx()` flashes the victim gold on that peer. The host's `_on_body_entered` also ignores victims in the arrow's `ignored` list. The chance per hit equals the table value because the roll only matters if the arrow reaches that player.
	- **Draw Strength** (arrow speed x 1.5 / 2 / 2.5, `DrawStrength.mult_by_level`): every peer simulates every arrow, so every peer needs the shooter's level. The host sends it with `World.set_draw_level(player_name, level)` (authority, call_local, `.rpc()` to all peers) from `request_buy` / `request_refund`, and each peer stores it in the plain variable `Player.draw_level` (not in the synchronizer: it belongs to the owner's peer, so a host-written value would not replicate). `Bow.shoot_arrow` sets `arrow.arrow_speed = base_speed * mult(player.draw_level)` (`base_speed` 10 m/s).
	- **Athlete** (walk, sprint and crouch speed x 1.1 / 1.25 / 1.5, table in `Athlete.mult_by_level`): applied by the owner in `Movement.update`; the host's plausibility check (`Movement.host_check`) scales its horizontal limit with the host's record of the level.
5b. **Late joiners.** Right after `Player.set_spawn` (joiner only), the joiner calls `World.request_skill_state` on the host. The host answers with `rpc_id(joiner, ...)` for every player: `set_draw_level`, and `set_hidden(true)`, `set_disguised(true, level)` or `set_dodging(true)` for skills that are active. The same RPCs that started the skill are reused, so the joiner also hears the activate sound. Tested by `dev/late_skill_net_test.gd`.
5c. **Feedback for refused buys and sells.** The host refuses a request with `World.show_message.rpc_id(owner, text)` (max level, parent not maxed, no gold, no free slot, nothing to sell, child still has points); the owner's HUD label `GameplayUI/Message` shows it for 2 s. Locked child buttons still send their click so the host can explain. Each skill button shows its next price (`Price` label, gold, for example `2●`); the host computes the real price.
6. `P` starts a taunt (dance). It is refused while crouched. While it plays (about 20 s), movement, jump, mouse look, aiming, shooting and skills are blocked. Starting a dance ends an active Disguise or Hide.
7. Under a low roof (crouch ray hits) you stay crouched, cannot aim, shoot or stand up in the animation.

## Scripts

| Script | Role | Lines |
|---|---|---|
| `Scripts/Player.gd` | player root: shared state (`is_dead`, `disable_movement`, `crouch_raycast`, synced facts), pause and skill-tree toggle, Aim input and the `fire` RPC call, suicide report, `snap_back` RPC, per-frame call order in `_physics_process`, fall kill, respawn, spawn RPCs, `is_dancing()` / `is_crouching()` | ~270 |
| `Scripts/Bow.gd` | child node `Bow`: aim state, draw time, reload, nocked arrow, IK start/stop, `shoot_arrow`, synced `aiming`, `update_aim_state()` (IK, `Aim`/`NotAim`, nocked arrow, on every peer), RPC `fire(tf, shot_id)`, `can_shoot()`, `cancel_aim()`, aim sound | ~110 |
| `Scripts/Movement.gd` | child node `Movement`: mouse look, speeds, crouch collider and head height, gravity, jump, `update(delta)` returns the input direction, `apply_lock()`, host-side `host_check()` (plausibility check) | ~140 |
| `Scripts/animation_driver.gd` | child node `AnimationDriver`: `update_synced()` derives every AnimationTree condition from the synced facts on all peers; `update(crouching)` (owner only) arms the dance request | ~45 |
| `Scripts/arrow.gd` | arrow flight (turn along velocity, ray from the tip), world sticking, bone attachment on player hits; on the host a player hit calls `World.arrow_hit` | ~80 |
| `Scripts/Autoloads/NetworkManager.gd` | Steam init, local (ENet) and Steam host/join, player creation and removal, host-quit handling | ~110 |
| `Scripts/Autoloads/Signal_Router.gd` | relays pause/unpause/disguise signals | ~30 |
| `Scripts/World.gd` | places new players at free spawn points, stage switch, menu animation, host-owned `scores` with RPCs `arrow_hit` / `report_suicide` / `set_scores`, scoreboard text | ~100 |
| `Scripts/arrow.gd` null-collider rule | rays and shape queries against the forest map can return `collider = null` (ProtonScatter creates one raw physics-server body with no node); `arrow.gd` treats that as a world hit and `stick_to(null)` freezes the arrow in place | rule |
| `Scripts/MainMenu.gd`, `PlayMenu.gd`, `OptionsMenu.gd`, `Environ_Options.gd`, `UI/*` | menus and settings | small |
| `Scripts/Skills/*` | skill tree buttons (`base_skill_button.gd`, `is_active` flag), `skill_tree.gd` (slot keys -> `use_slot`), `BaseSkill` (`skill_name`, `cooldown`), `Blink`, `Disguise`, `Hide`, `Dodge`, `arrow_swap.gd`, passives `UncannyReflexes`, `Blur`, `Athlete` and `DrawStrength`. Active-skill pattern: the owner calls `try_use(level)`, the host checks level (`World.skills`), cooldown and state and starts the cooldown (`World.start_cooldown` -> `set_cooldown` to the owner); Disguise, Hide and Dodge are then broadcast by the host (`set_disguised` / `set_hidden` / `set_dodging`, accepted only from peer 1); Arrow Swap sends only the owner `apply_swap(dest)` and ended by the host's per-frame check; Blink teleports first and the host accepts it or snaps back | small |

## Player components (D4, done 2026-12-22)

`player.tscn` has three child nodes under the `Player` root: `Bow`, `Movement`, `AnimationDriver`. Rules of the pattern:

- **Call down, signal up.** The root calls its components (`bow.can_shoot()`, `movement.update(delta)`, `animation_driver.update(...)`). A component reaches the root through `@onready var player: Player = get_parent()` and only through it.
- **The root owns the shared state and the call order.** Components have no `_physics_process` of their own. `Player._physics_process` runs, in this order: fall kill, `movement.update`, dance/die handling, `animation_driver.update`, `bow.update_aim_sound`, `movement.apply_lock`, `move_and_slide`. A child's own `_physics_process` would run after the parent's, which would put it after `move_and_slide` and break the order.
- **RPCs on components** work because `player.tscn` is identical on every peer, so `Player/Bow` has the same path everywhere. The authority is inherited from the root (`set_multiplayer_authority` is recursive). Callers use `bow.rpc("fire", ...)`.
- **`signal ready_to_shoot` stays on `Player`.** `arrow.gd` awaits `get_parent().ready_to_shoot`, so an arrow must stay a child of the player root.
- **Only the authority knows `crouch_raycast`** (the other peers return early in `_physics_process`). Rules that depend on it, like "no aim under a roof", are therefore decided on the authority and sent as part of the RPC value.
- **"Dancing" is read from the AnimationTree** (`playback` node is `Dance`, plus the press frame), not from a flag, so it cannot get stuck. Same idea for `Bow._process`, which reads `Death`.

## Combat details

- **Arrow flight.** The arrow is a `RigidBody3D` launched with one impulse along its local Y axis (20 m/s). While in flight `_integrate_forces` rotates it to follow its velocity (so it arrives tip first) and casts a ray from the tip along the distance it will cover in the next physics step. On a world hit the tip is placed on the hit point, the arrow is frozen and parented to what it hit. Reason: `body_entered` is emitted after the physics solver has resolved the contact, so the arrow had already bounced and spun before any script could freeze it.
- **Player hits.** Handled in `_on_body_entered`: on the host, `World.arrow_hit` (death and score for everyone); on every peer: freeze, collision off, then the arrow is attached to a `BoneAttachment3D` on the nearest bone of the victim's skeleton, so it moves with the death animation. A single bone can look floating or clipped during some frames.
- **Aim and death states.** The player `AnimationTree` has Onground (nested), Aim, Dance, Death, Jump, Land. Death is reachable from Aim, and `respawn_timer` is triggered by a method track at the end of the Death animation. The aim state (IK, nocked arrow, `aiming`) is cleared on death and respawn.

## Problems found

The upgrade-specific items are tracked in `.kiro/steering/upgrade-notes.md`. Architectural problems (status as of 2026-12-28):

1. ~~**Authority is mixed.**~~ Fixed 2026-12-28 (phase 4): the host decides player hits and owns the scores; the fire RPC carries the start transform; the host checks movement plausibility. Still trusted: the shooter's start transform (not checked) and the host itself.
2. **Network traffic.** ~~100 reliable RPCs per second per player~~ Fixed: RPCs are event-driven. The animation parameters are no longer replicated; six gameplay facts are, only when they change (D3, steps 1 to 6). `aiming` is synced too (D3 done 2026-12-28).
3. ~~**Player spawn position is not authoritative.**~~ Fixed: the joiner asks the host (`request_spawn_point` / `set_spawn`). The host picks free spawn points. Open: respawn after death still uses a random point, and `SpawnPoints` has a y offset of +6 that the code ignores.
4. ~~**Player removal is broken.**~~ Fixed: `NetworkManager.remove_player` on `peer_disconnected`, and a client returns to the menu when the host quits.
5. ~~**Signals connected repeatedly.**~~ Fixed 2026-12-21: connected once in `_ready`.
6. ~~**`Player.gd` does everything.**~~ Split into the `Bow`, `Movement` and `AnimationDriver` child nodes (D4, done 2026-12-22, see "Player components" below). D3 (synced gameplay state) is done.
7. **Arrows depend on their parent.** An arrow is added as a child of the shooter, waits for the shooter's `ready_to_shoot` signal, then detaches. Its speed is hard-coded in `shoot_arrow`. *Open (not needed for the thin phase 4).*
8. **UI lives inside the level scene.** *Open (D5).* Standalone `Scenes/UI/main_menu.tscn` and `play_menu.tscn` exist but are stale and unused.
9. **Dead code and runtime baggage.** The Cyclops level-builder autoload loads in the shipped game (kept on purpose, excluded from release builds later). There is an unused `world_environment` variable in `OptionsMenu.gd`. The wrong node paths in `Player.gd` and `Target.gd` are fixed.
10. ~~**UPnP blocks startup**~~ The UPnP code and scene were deleted (2026-12-16); Steam's relay replaces port mapping for internet play.
11. ~~**Late joiners do not see an ongoing aim.**~~ Fixed: `aiming` is synced (D3).

## Synced gameplay state (D3, done 2026-12-28)

The owning peer publishes six plain values on `Player` (`on_floor`, `input_dir`, `crouching`, `sprinting`, `dancing`, `is_dead`) and `aiming` on `Bow`. They are `@export` so the synchronizer can list them, and use the On Change mode, which sends reliably and only when the value changes. Every peer, the owner included, runs `AnimationDriver.update_synced()` on them. `Bow.update_aim_state()` derives the aim IK, `Aim`/`NotAim` and the nocked arrow visibility from `aiming`, `reloading` and `is_dead` the same way. Late joiners receive the current values when the player spawns, so they see an ongoing aim, dance or death.

**Levels, not pulses.** A condition that is true for a single physics tick is lost when several physics ticks run before the AnimationTree evaluates once, which happens at 30 fps or less. The symptoms were a player stuck in the falling pose after landing, a dance that never started, and a player stuck in the death pose after respawn. All transitions are now driven by levels: `landed` is `on_floor`, `respawn` is "alive while in the Death state", `dance` stays true until the tree has entered Dance (for the owner, for 500 ms after the key press), and `outside` is `not on_floor or dance_wanted or aiming`.

**Testing.** `dev/watch_death.gd` runs scripted two-process scenarios (`late`, `aimkill`, `hostkill`, `dance`, `suicide`, `teleport`); `dev/agent_test.sh` runs them on a copy of the project in `/tmp`. Add `--max-fps 30` to emulate a slow machine. The header of the script has the commands.

`docs/architecture-detail.svg` was redrawn on 2026-12-28 and shows D3 and the phase 4 combat RPCs.
