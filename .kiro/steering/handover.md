---
inclusion: always
---

# Handover (read first in a new session)

Last updated 2026-12-16. Read also: `project-overview.md`, `architecture.md`, `file-index.md`, `upgrade-notes.md` (all auto-included) and `docs/refactor-plan.md`, `docs/architecture.md`, `docs/architecture-detail.svg`, `docs/skill-tree.svg`.

## How we work (owner's rules)
- **The owner writes the gameplay code to learn.** The agent proposes one small numbered step at a time: what to change, which file and lines, why, how to test. Then wait. No gameplay code/scene edits by the agent unless a specific change is requested.
- Exceptions granted: the agent may do cleanup/removals of unused files and may write debug/test helpers outside the shipped game (`dev/`).
- Style: concise, tabs, metric units, back claims with evidence, explain non-obvious steps. No unrequested extras.

## Where the project is
- Upgraded from Godot 4.1 to 4.7.2 (flatpak `org.godotengine.Godot`). Opens in the editor, hosting and joining on one machine works (join with `127.0.0.1`, the IP field starts empty).
- Fixed during upgrade (details in `upgrade-notes.md`): godot-jolt removed, ProtonScatter replaced, FBX importer switched to built-in ufbx, tree prop scene paths fixed, decoy collider disabled (player was flying at 33 m/s), `Akai` mesh `skeleton=".."` (T-pose), HTerrain and a few unused scenes deleted. Cyclops kept deliberately.
- Owner has pushed `.kiro/` once; later changes (docs/, dev/, deletions, newer steering) need pushing.

## Known open problems (priority order)
1. ~~One joined player cannot move~~ Closed 2026-12-16: owner concluded it was window keyboard focus between two instances on KDE/Wayland; movement works when testing again.
2. ~~Joining player spawns at (0,0,0)~~ Fixed 2026-12-16 by the owner: `Player._ready` (non-host authority) calls `request_spawn_point.rpc_id(1)`; the host answers via `set_spawn.rpc_id(asker, World.get_random_spawn_transform())`. Verified with two instances (joiner at SP_2). Leftover: the host also picks a spawn in `World.instance_player` (double pick, harmless); can go away with `spawn_function` later.
2b. **Startup time**: measured with `dev/time_startup.gd` and `dev/time_upnp.gd`. UPnP `discover(2000)` blocks 8.0 s here (router does not answer); HDRI sky costs 0 s (`World.tres` sky restored by hand after an accidental removal); scatter stage ~0.5 s. Step 1 done by the owner: UPnP node creation commented out in `NetworkManager._ready`, startup is now a few seconds. Step 2 (not done): UPnP only when hosting, in a thread, or drop it for a relay.
2c. **Steam test plan (owner decision)**: friends test via Steam Spacewar (AppID 480, `steam_appid.txt`), GodotSteam 4.20 (Godot 4.7 compatible) with `SteamMultiplayerPeer`. Steps: (1) init check in the Flatpak Godot environment (Steam client may be unreachable from the sandbox), (2) swap ENet for SteamMultiplayerPeer plus lobby/invite, (3) Windows export (Cyclops autoload issue) and test with one friend. Open doubts: conflicting sources on whether 480 supports lobby peers; peer ID 1 spoofing issue in older SteamMultiplayerPeer (check fixed version). Steam Direct fee only needed at release (recoupable at $1000 revenue). Not started.
3. Remote animations: only partly verified. Animation transitions "too snappy" (owner, later).
4. Duplicate signal connections in `Player.gd`, broken `NetworkManager.delete_player`, 100 Hz reliable RPC timer, hits/score computed on every peer, UPnP blocking startup. All in `docs/architecture.md` "Problems found".
5. Wrong node paths: `Player.gd` `$IK_Target_Slot` (should be `Head/IK_Target_Slot`), `Target.gd` `$"../../Head/Camera3D"`.
6. Editor warnings still open: old mesh surface format (save scenes once), duplicate `pine_tree.tscn` UID, 193 stale `Armature_001/Skeleton3D` animation tracks.

## Decisions taken (docs/refactor-plan.md)
D1 host referee + periodic movement plausibility check; D2 one `fire` RPC, cosmetic arrows local, host checks hits; D3 sync a compact gameplay state (maybe one integer bitmask), host can withhold hidden states; D4 child-node components `Movement`, `Bow`, `AnimationDriver`; D5 `Main.tscn` for menus, level in its own scene (more maps later); D6 removals: HTerrain, GFX_other, Draw_Strength stub done; Cyclops KEPT (not in release builds); stale `main_menu.tscn`/`play_menu.tscn` go with D5; `SignalRouter` slimmed during networking work; `*.tmp`/`*.blend1` later.

## Phases and the next step
1. Cleanup: done (except the later items above).
2. **Network core (next).** First step for the owner to do: fix the spawn position bug. Teach why: `World.instance_player` runs on the host only and sets `position` after `add_child`; the client's copy is created by `MultiplayerSpawner` with the scene's default transform, and the `MultiplayerSynchronizer` replicates `position` from the authority (the joining client), which starts at 0,0,0. Options: spawn data via `spawn_function`, or let the authority set its own position in `_ready` from a host-chosen spawn id. Then: disconnect/removal, UPnP only when hosting and off the main thread, remove `RPC_Timer`.
3. Player components + synced state (D3, D4). 4. Combat (D1, D2). 5. Scenes/UI (D5). 6. Features (Disguise as real solid object chosen randomly from a list, skills, internet hosting).
- Internet play: friends cannot use Tailscale, so plan UPnP/port-forward (UDP 12121) first, relay later if needed.

## Skills (facts, details in docs/skill-tree.svg)
26 skills (21 root + 5 children), 3 levels each, only Disguise coded. Blur and Uncanny Reflexes share text on purpose (separate rolls, stackable). No skill points or gold economy exists yet.

## Testing recipes
- Two instances in the editor: Debug > Customize Run Instances > enable multiple instances, 2. Host in one, in the other type `127.0.0.1` and Join. Esc releases the mouse in a window.
- Headless checks: `dev/*.gd` (see `file-index.md`). Import check: `flatpak run org.godotengine.Godot --headless --path . --import` and read errors.
- Screenshot/visual check from the agent shell works (display is available), SVG check via headless Firefox `--screenshot`.
- The agent shell has no `git`.
