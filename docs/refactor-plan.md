# Refactor plan

## Decisions taken (owner)

| | Decision |
|---|---|
| D1 | **A** (host is the referee) plus a periodic plausibility check of client movement on the host: compare the distance moved since the last check with what speed and time allow, and correct or flag the player if it is far off. It is not meant to stop a determined cheater (teleport, shoot, teleport back can slip between checks); it is meant to catch accidents and casual cheating. |
| D2 | **A** (one `fire` RPC, local cosmetic arrows, host checks hits) |
| D3 | **A** (sync gameplay state, not animation parameters). Idea to evaluate: pack the state flags into one integer bitmask and sync that. The host can leave hidden states (decoy, disguise) out of what it announces to other peers. Status 2026-12-24: option A, six of seven facts done; the bitmask was not needed. |
| D4 | **B** (child-node components) |
| D5 | **A** (menus in `Main.tscn`, level in its own scene, so more maps can be added) |
| D6 | **Open, to be discussed item by item** |

## Working mode

The owner makes all code changes to learn the codebase. The agent proposes a small step, explains what it does and why, points to the exact files and lines, and waits. The agent only edits code when explicitly asked for a specific change. The agent can run checks (headless tests, screenshots) and read results.

## Proposal text (original, for reference)

Goal: a leaner structure where each piece of state has one owner, so multiplayer bugs become easier to find. The scope is a playable POC with friends over the internet. Gameplay features (decoy objects, more skills) come afterwards.

Phase 1 and most of phase 2 are done; phases 3 to 6 are not started (the arrow flight and aim/death fixes of 2026-12-17 are bug fixes inside the current structure, not the D2/D3 redesign). Each phase is small enough to test with two instances before moving on.

## Decisions needed

### D1. Who decides what (authority model)
- **A (recommended): the host is the referee.** Each client still moves its own character (as now, so it feels responsive), but only the host decides hits, deaths, respawns and scores, then tells everyone. It's close to the current code and removes the desync. A cheating client could still teleport, which is acceptable for friends.
- **B: full server authority.** Clients send only their inputs and the host simulates everyone. This blocks movement cheats, but needs client-side prediction to feel good, which is several times the work. Not worth it for a POC.

### D2. How arrows are networked
- **A (recommended): fire event plus local simulation.** The shooter sends one RPC `fire(origin, direction, power)` to everyone. Every peer spawns a cosmetic arrow and simulates it locally. Only the host's copy checks hits and announces `arrow_hit(victim, shooter, point)`. The cost is one small message per shot, and it looks smooth everywhere.
- **B: host spawns real networked arrows** with `MultiplayerSpawner` and a synchronizer each. This is simpler to reason about, but clients see arrows with network delay, and every arrow costs bandwidth for its whole flight.

### D3. How remote animations are driven
- **A (recommended): sync a few gameplay states.** Replicate `input_dir`, `is_crouching`, `is_sprinting`, `is_aiming`, `is_dead` and `on_floor` (on change). Each peer feeds its own `AnimationTree` from those, with the same code for local and remote players. This removes the 15 replicated animation parameters, the 100 Hz RPC timer and the `updateAim` RPC.
- **B: keep replicating AnimationTree parameters**, and only fix the timer. Less change, but the animation logic stays split between "local" and "remote" code paths.

### D4. How `Player.gd` is structured
- **A: one script, reorganized** into clear sections (input, movement, animation, combat, network). Duplicate paths and wrong node lookups removed. Minimal new concepts.
- **B (recommended): small child-node components**, which is a common Godot pattern. The player root keeps the shared state (`is_dead`, `is_aiming`, …) and the network setup. Child nodes each own one job:
	- `Movement` (walk/run/crouch/jump, local player only)
	- `Bow` (aim, fire, reload)
	- `AnimationDriver` (state to AnimationTree, all peers)

	Each child has its own script of 50–100 lines. It's easier to read and change one area without breaking another. It's a new pattern for this project, which is why it's a decision.

### D5. Scene structure
- **A (recommended): split menus from the level.** A small `Main.tscn` holds the menus and HUD. `World.tscn` becomes "level plus spawner plus spawn points" and is loaded when you host or join. The existing stale `main_menu.tscn` and `play_menu.tscn` get replaced. This also makes a second map possible later.
- **B: keep everything in `World.tscn`** and only clean up the scripts.

### D6. Removals (low risk, can go first)
- ~~HTerrain addon, `TerrainData/` and its plugin entry.~~ Done.
- Cyclops autoload from runtime. The editor plugin can stay if you still want it for level blocking.
- ~~`GFX_other` and the empty `Draw_Strength` skill stub.~~ Done. Stale `Scenes/UI/main_menu.tscn` and `play_menu.tscn` go when `Main.tscn` replaces the menus (D5).
- `SignalRouter` relay methods: emit the router's signals directly (`SignalRouter.pause.emit()`), with no per-call connects.

## Phases

1. **Cleanup** (D6). No behavior change. Removes compile errors and noise.
2. **Network core.** Mostly done (2026-12-17). Host-chosen spawn point (request/answer RPC pair; `spawn_function` can replace it later), Steam transport via GodotSteam (host and join work, tested Linux host and Windows client), ENet kept as the "local" path, working disconnect and player removal, client returns to the menu when the host quits, `RPC_Timer` removed (event-driven `updateAim` / `spawnBullets`), UPnP dropped in favour of the Steam relay. Done 2026-12-21: each signal connected once in `Player.gd`, respawn at a free spawn point (waits and rechecks when all points are taken), arrow synchronizer removed, joiner launch bug fixed (no physics before `set_spawn`). Syncing `aiming`/`is_dead` for late joiners moved to phase 3 (D3 covers it).
3. **Player structure and animation** (D3, D4). Local and remote players animate from the same synced state. **D3 done 2026-12-28** (facts `on_floor`, `input_dir`, `crouching`, `sprinting`, `dancing`, `is_dead`, `aiming`; the `updateAim` RPC is gone). **D4 done 2026-12-22:** `Bow`, `Movement` and `AnimationDriver` child nodes (pattern in `docs/architecture.md`, "Player components"). Along the way: dance (taunt) blocks movement, aim and skills; no aim or standing animation under a low roof; Disguise toggle on key 1 with the skill level from the Tab menu; fall kill below -30 m. Players moved to their own collision layer 9 (excluded from `platform_floor_layers`/`platform_wall_layers`) on 2026-12-28; the "standing on a head launches you" bug was never reproduced, the change is kept anyway. **Phase 3 is done.**
4. **Combat** (D1, D2). **Thin version done 2026-12-28:** `Bow.fire(tf)` replaces `spawnBullets` (all arrow copies start from the shooter's transform), the host's arrow copy decides player hits (`World.arrow_hit`), scores are owned by the host (`World.scores`, pushed with `set_scores`, also to late joiners), suicides cost 1 point (`report_suicide`), a HUD scoreboard (top right), and the host's movement plausibility check with snap-back (`Movement.host_check`, `Player.snap_back`). Details in `docs/architecture.md`, "Networking model". Not done: checking the shooter's start transform, arrow speed as data, stable player identity for rejoins, scoreboard option (always visible or Tab).
5. **Scenes and UI** (D5). Menus out of the level. The pause menu works per window.
6. **Then features:** Disguise with real solid objects chosen from a list, more skills, and internet hosting (decided: Steam relay; a real AppID at release).

After each phase: two-instance test in the editor (host plus `127.0.0.1` join), plus a scripted headless check for the parts that can be measured (spawn positions, movement speed, hits).
