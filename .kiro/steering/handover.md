---
inclusion: always
---

# Handover (read first in a new session)

Last updated 2026-12-16 (end of day). Read also: `project-overview.md`, `architecture.md`, `file-index.md`, `upgrade-notes.md` (all auto-included) and `docs/refactor-plan.md`, `docs/architecture.md`, `docs/architecture-detail.svg`, `docs/skill-tree.svg`.

## How we work (owner's rules)
- **The owner writes the gameplay code to learn.** The agent proposes one small numbered step at a time: what to change, which file and lines, why, how to test. Then wait. No gameplay code/scene edits by the agent unless a specific change is requested.
- Exceptions granted: the agent may do cleanup/removals of unused files and may write debug/test helpers outside the shipped game (`dev/`).
- Style: concise, tabs, metric units, back claims with evidence, explain non-obvious steps. No unrequested extras. Give exact code and exact editor clicks; long option comparisons lose the owner.

## Where the project is
- Godot 4.7.2, **official native binary** `~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64` (open with `--path ~/Documents/GameDev/AWC_Godot --editor`). The Flatpak was removed on 2026-12-16 (Steam crash, see below). Never open the project in two editors at once.
- Upgrade fixes (details in `upgrade-notes.md`): godot-jolt removed, ProtonScatter replaced, FBX importer ufbx, tree prop paths fixed, decoy collider disabled, `Akai` mesh `skeleton=".."`, HTerrain and unused scenes deleted. Cyclops kept deliberately.
- Local (ENet) host and join on one machine work; a blank IP joins `127.0.0.1`.
- Owner committed and pushed mid-session on 2026-12-16; everything after that (GodotSteam addon, NetworkManager Steam code, PlayMenu renames, World.tscn buttons, dev/ helpers, steering) still needs a commit.

## Done on 2026-12-16
- **Joiner spawn fix** (owner): `Player._ready` (non-host authority) calls `request_spawn_point.rpc_id(1)`; host answers `set_spawn.rpc_id(asker, World.get_random_spawn_transform())`; both RPCs `any_peer`. Verified (joiner at SP_2). Leftover: host also picks a spawn in `World.instance_player` (harmless double pick; goes away with `spawn_function`).
- **Window focus**: the "joined player can only turn" report was keyboard focus between two windows on KDE Wayland. Closed.
- **Startup time**: measured with `dev/time_startup.gd`/`dev/time_upnp.gd`. UPnP `discover(2000)` blocked 8.0 s (router does not answer); HDRI sky 0 s; scatter ~0.5 s. Owner commented out the UPnP node creation in `NetworkManager._ready`; startup is a few seconds now.
- **GodotSteam 4.24** GDExtension (has the peer-ID-claim fix) in `addons/godotsteam/`, trimmed to linux64+win64 (93 -> 18 MB, `godotsteam.gdextension` edited; re-trim after any AssetLib update). Editor plugin not enabled (not needed).
- **NetworkManager** (owner): `steamInitEx(480,false)` in `_ready` + `steam_ok`, `Steam.run_callbacks()` in `_process`. ENet path renamed `host_local`/`join_local`; PlayMenu handlers `_on_host_local_pressed`/`_on_join_local_pressed`; buttons `HostLocal_btn`/`JoinLocal_btn` ("Host Local Game"). `host_steam()` + `_on_lobby_created` (friends-only lobby, 8 slots, lobby data `game`, `SteamMultiplayerPeer.host_with_lobby`, then same as host_local). Button `HostLSteam_btn` (stray L, harmless) -> `_on_host_steam_pressed`. **Verified from the editor: F5 + Host Steam Game creates a lobby and spawns the host.**
- **Flatpak gotcha (verified)**: in a Flatpak sandbox, a Steam-using game whose PID is not ~2 (always true for editor F5 runs) is killed by steamclient after lobby/peer setup: `CCrossProcessPipe::BWrite ... Broken pipe`, `pipes.cpp (903) : Fatal assert; application exiting`, then Steam uploads a minidump. Proven: PID 2 works, PID 804 crashes, same code. Cause inferred: sandbox PID namespace. Code, `--wid` embedding, x11 driver and debugger ruled out. Exported builds run natively, so friends are unaffected. Steam's own Godot was rejected (newer than 4.7).

## Steam join code: written by the owner, compiles, Steam host still works (confirmed 2026-12-16). Real join untested (needs a friend or a second account). Owner paused here; resume at "Next steps" 2.
- **Step 4, Steam join** (given to the owner, verified against the installed API: `join_requested(lobby_id, steam_id)`, `lobby_joined(lobby, permissions, locked, response)`, `Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS`, `SteamMultiplayerPeer.connect_to_lobby`). In `_ready` (if `steam_ok`) connect both signals once. `_on_join_requested` -> `Steam.joinLobby`. `_on_lobby_joined`: return if `Steam.getLobbyOwner(id) == Steam.getSteamID()` (host also receives lobby_joined; do not use `multiplayer.is_server()`, the offline peer reports true), check response, check lobby data `game`, else `leaveLobby`; then `connect_to_lobby`, set `multiplayer.multiplayer_peer`, emit `disable_ui`.
- **Lobby tag not hardwired** (owner request): `var game_tag:String=ProjectSettings.get_setting("application/config/name")` in NetworkManager, used in both `setLobbyData` and the join check. "AWC" (Archery Wars Clone) is a working title. Renaming `config/name` also moves `user://` (`~/.local/share/godot/app_userdata/<name>/`) unless Use Custom User Dir is set. Later: add a `version` lobby key from `application/config/version` (currently empty) and reject mismatches.
- Host alone should still work and print no `Steam connect_to_lobby` line (owner check). A real join needs a friend or a second PC with another Steam account (one account cannot join itself).

## Next steps
1. ~~Confirm step 4 + `game_tag` compile and host still works.~~ Done.
2. Windows export (win64 GodotSteam untested; Cyclops autoload entry must be handled; `steam_appid.txt` not needed because `steamInitEx(480)` sets the app ID). Friends must start the game before accepting an invite; overlay/invite dialog untested (Steam friends list "Invite to game" is the fallback).
3. Test with one friend. Open doubt: sources disagree on whether AppID 480 supports Godot lobby peers.
4. Then back to network core: disconnect/removal (`delete_player` is broken), remove the 100 Hz `RPC_Timer`, UPnP code removal or host-only/threaded.

## Known open problems
1. Remote animations only partly verified; transitions "too snappy" (owner, later).
2. Duplicate signal connections in `Player.gd`, broken `NetworkManager.delete_player`, 100 Hz reliable RPC timer, hits/score computed on every peer. All in `docs/architecture.md` "Problems found".
3. Wrong node paths: `Player.gd` `$IK_Target_Slot` (should be `Head/IK_Target_Slot`), `Target.gd` `$"../../Head/Camera3D"`.
4. Editor warnings: old mesh surface format (save scenes once), duplicate `pine_tree.tscn` UID, `m_leaves.tres` invalid UID, 193 stale `Armature_001/Skeleton3D` animation tracks.
5. Owner comments out debug prints instead of deleting them; a comments pass is planned (`base_skill_button.gd` prints, `Player.gd:80` position print, spawn print).

## Decisions taken (docs/refactor-plan.md)
D1 host referee + periodic movement plausibility check; D2 one `fire` RPC, cosmetic arrows local, host checks hits; D3 sync a compact gameplay state (maybe one integer bitmask), host can withhold hidden states; D4 child-node components `Movement`, `Bow`, `AnimationDriver`; D5 `Main.tscn` for menus, level in its own scene (more maps later); D6 removals: HTerrain, GFX_other, Draw_Strength stub done; Cyclops KEPT (not in release builds); stale `main_menu.tscn`/`play_menu.tscn` go with D5; `SignalRouter` slimmed during networking work; `*.tmp`/`*.blend1` later.
- Networking transport (2026-12-16): Steam relay via GodotSteam `SteamMultiplayerPeer` for internet play (Spacewar 480 until a real AppID; Steam Direct fee only at release, recoupable at $1000 revenue). ENet "local" path kept for same-machine tests. UPnP/port-forward no longer the plan. Spawn/RPC/authority code stays transport-agnostic.

## Phases
1. Cleanup: done (except later items). 2. **Network core (in progress)**: spawn fix done, Steam host done, Steam join in progress, then disconnect/removal and `RPC_Timer`. 3. Player components + synced state (D3, D4). 4. Combat (D1, D2). 5. Scenes/UI (D5). 6. Features (Disguise as a real solid object chosen randomly from a list, skills).

## Skills (facts, details in docs/skill-tree.svg)
26 skills (21 root + 5 children), 3 levels each, only Disguise coded. Blur and Uncanny Reflexes share text on purpose (separate rolls, stackable). No skill points or gold economy exists yet.

## Testing recipes
- Two instances in the editor: Debug > Customize Run Instances > enable multiple instances, 2. Host Local in one, Join Local with a blank IP in the other. Click a window to give it keyboard focus. Esc releases the mouse.
- Steam host check without the editor: `<binary> --headless --path . -s res://dev/steam_host_check.gd -- button`.
- Headless checks: `dev/*.gd` (see `file-index.md`). Import check: `<binary> --headless --path . --import`. `<binary>` = `~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64`.
- Game logs: `~/.local/share/godot/app_userdata/AWC/logs/` (last 5 kept). Read the newest log before running any agent test when the owner reports a crash.
- Screenshot/visual check from the agent shell works (display available); SVG check via headless Firefox `--screenshot`.
- The agent shell has no `git` and its `ps` cannot see the owner's processes.
