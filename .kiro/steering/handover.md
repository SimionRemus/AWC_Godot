---
inclusion: always
---

# Handover (read first in a new session)

Last updated 2026-12-16 (night). Read also: `project-overview.md`, `architecture.md`, `file-index.md`, `upgrade-notes.md` (all auto-included) and `docs/refactor-plan.md`, `docs/architecture.md`, `docs/architecture-detail.svg`, `docs/skill-tree.svg`.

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
- **Startup time**: measured with `dev/time_startup.gd` (`dev/time_upnp.gd` since deleted). UPnP `discover(2000)` blocked 8.0 s (router does not answer); HDRI sky 0 s; scatter ~0.5 s. Owner commented out the UPnP node creation in `NetworkManager._ready`; startup is a few seconds now.
- **GodotSteam 4.24** GDExtension (has the peer-ID-claim fix) in `addons/godotsteam/`, trimmed to linux64+win64 (93 -> 18 MB, `godotsteam.gdextension` edited; re-trim after any AssetLib update). Editor plugin not enabled (not needed).
- **NetworkManager** (owner): `steamInitEx(480,false)` in `_ready` + `steam_ok`, `Steam.run_callbacks()` in `_process`. ENet path renamed `host_local`/`join_local`; PlayMenu handlers `_on_host_local_pressed`/`_on_join_local_pressed`; buttons `HostLocal_btn`/`JoinLocal_btn` ("Host Local Game"). `host_steam()` + `_on_lobby_created` (friends-only lobby, 8 slots, lobby data `game`, `SteamMultiplayerPeer.host_with_lobby`, then same as host_local). Button `HostLSteam_btn` (stray L, harmless) -> `_on_host_steam_pressed`. **Verified from the editor: F5 + Host Steam Game creates a lobby and spawns the host.**
- **Flatpak gotcha (verified)**: in a Flatpak sandbox, a Steam-using game whose PID is not ~2 (always true for editor F5 runs) is killed by steamclient after lobby/peer setup: `CCrossProcessPipe::BWrite ... Broken pipe`, `pipes.cpp (903) : Fatal assert; application exiting`, then Steam uploads a minidump. Proven: PID 2 works, PID 804 crashes, same code. Cause inferred: sandbox PID namespace. Code, `--wid` embedding, x11 driver and debugger ruled out. Exported builds run natively, so friends are unaffected. Steam's own Godot was rejected (newer than 4.7).

## Steam join code: written by the owner, compiles, Steam host still works (confirmed 2026-12-16). Real join: reported working by the owner on 2026-12-16 (night), see "Next steps" 3. Verified: while hosting from the editor, the Steam friends list "Invite to Game" works (Steam showed "You invited <friend> to play Spacewar"). How friends join today: accept a Steam invite or friends list "Join Game", with the game already running (both fire `join_requested`). No in-game invite button (`activateGameOverlayInviteDialog`), lobby browser (friends-only lobbies are not listed in searches) or join-by-lobby-ID field yet; join-by-ID is the planned fallback if invites misbehave on 480. Owner paused here; resume at "Next steps" 2.
- **Step 4, Steam join** (given to the owner, verified against the installed API: `join_requested(lobby_id, steam_id)`, `lobby_joined(lobby, permissions, locked, response)`, `Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS`, `SteamMultiplayerPeer.connect_to_lobby`). In `_ready` (if `steam_ok`) connect both signals once. `_on_join_requested` -> `Steam.joinLobby`. `_on_lobby_joined`: return if `Steam.getLobbyOwner(id) == Steam.getSteamID()` (host also receives lobby_joined; do not use `multiplayer.is_server()`, the offline peer reports true), check response, check lobby data `game`, else `leaveLobby`; then `connect_to_lobby`, set `multiplayer.multiplayer_peer`, emit `disable_ui`.
- **Lobby tag not hardwired** (owner request): `var game_tag:String=ProjectSettings.get_setting("application/config/name")` in NetworkManager, used in both `setLobbyData` and the join check. "AWC" (Archery Wars Clone) is a working title. Renaming `config/name` also moves `user://` (`~/.local/share/godot/app_userdata/<name>/`) unless Use Custom User Dir is set. Later: add a `version` lobby key from `application/config/version` (currently empty) and reject mismatches.
- Host alone should still work and print no `Steam connect_to_lobby` line (owner check). A real join needs a friend or a second PC with another Steam account (one account cannot join itself).

## Next steps
1. ~~Confirm step 4 + `game_tag` compile and host still works.~~ Done.
2. ~~Windows export.~~ Exported (see "Export status"). ~~Waiting on a Windows test~~ (done as client, see item 3) (wife's PC, or a friend via the Mega link): Steam init, host, lobby, invite/join, `AWC.console.exe` output. Friends must start the game before accepting an invite.
3. ~~Test the Steam join.~~ **Owner reports (2026-12-16, night): Steam host and join work.** **Test setup: host on Linux (native build), client on Windows (the exported Windows build).** They saw each other, moved and jumped, and killed each other with arrows. Owner: "buggy, wonky, but worked". So the Windows export runs, GodotSteam win64 works, and Steam relay lobbies work cross-platform on AppID 480. Specific bugs were not recorded; ask the owner for them next session (likely candidates: the known problems list, 100 Hz RPC_Timer, hits computed on every peer). This also settles the AppID 480 doubt for lobby peers, at least for this test. The Windows build test is therefore also done (client side); host-on-Windows is untested. Original note: Test the Steam join with one friend (needs the Windows zip `~/Documents/GameDev/AWC_Windows.zip` uploaded to Mega by the owner; unlisted link, music is non-commercial so do not post it publicly). Open doubt: sources disagree on whether AppID 480 supports Godot lobby peers.
4. Network core, remaining (owner chose none for now, pick next session): (a) joiner side when the host quits: `multiplayer.server_disconnected` -> back to menu, release mouse, remove leftover players; (b) remove the 100 Hz `RPC_Timer` (reliable aim/shoot RPCs); (c) ~~UPnP removal~~ done. Proposed order: a, then b.
5. Small leftovers: save arrow/player/oak_1/oak_3/maple_autumn_1/2 scenes once in the editor (old surface format warnings); respawn after death does not use `get_free_spawn_transform` yet; `Player.gd` wrong node paths (`$IK_Target_Slot`, `Target.gd` Camera3D path); duplicate signal connects in `Player.gd`; commit the uncommitted work (World.gd, Player.gd, NetworkManager.gd, player.tscn, m_leaves.tres, pine_tree.tscn deletion, steering).

## Known open problems
1. Remote animations only partly verified; transitions "too snappy" (owner, later).
2. Duplicate signal connections in `Player.gd`, 100 Hz reliable RPC timer, hits/score computed on every peer. All in `docs/architecture.md` "Problems found".
3. Wrong node paths: `Player.gd` `$IK_Target_Slot` (should be `Head/IK_Target_Slot`), `Target.gd` `$"../../Head/Camera3D"`.
4. Editor warnings: old mesh surface format (save scenes once). Fixed 2026-12-16: duplicate `pine_tree.tscn` UID, `m_leaves.tres` UID, 193 stale animation tracks.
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

## Export status (2026-12-16, late)
- Export templates 4.7.2.stable installed (`~/.local/share/godot/export_templates/4.7.2.stable/`). Presets (Windows + Linux, debug, PCK not embedded, exclude `dev/*, docs/*`) created by the owner; builds in `~/Documents/GameDev/AWC_Builds` (Windows: AWC.exe, AWC.console.exe, AWC.pck, GodotSteam debug DLL, steam_api64.dll) and `~/Documents/GameDev/AWC_Builds_Linux` (`./AWC.x86_64`).
- Linux build runs natively: Steam init status 0, Steam lobby host works (`host_with_lobby: 0`). Windows build exported but **untested** (owner will test on the wife's PC later; run `AWC.console.exe` and send the console output).
- Known export noise, left as is on purpose (owner decision): `CyclopsAutoload` fails to parse in builds (`cyclops_level_builder.gd` extends `EditorPlugin`, not available in export templates). Harmless. Fix later: remove the autoload and exclude `addons/cyclops_level_builder/*` for builds (per-feature autoload override unverified).
- "Missing icon sizes" warning on Windows export: cosmetic (`.ico` lacks sizes; embedding needs rcedit/Wine).
- Start menu entry for the editor: `~/.local/share/applications/godot-4.7.2.desktop`.

## Warning cleanup (2026-12-16, agent, owner approved)
- Removed the 193 stale `Armature_001/Skeleton3D:mixamorig_*` tracks from the 22 inline animations in `Scenes/player.tscn` (script `/tmp/strip_tracks.py`, backup `/tmp/player.tscn.bak`, tracks renumbered). Headless smoke test passes, "couldn't resolve track" warnings: 0. Verify animations visually in a two-instance run.
- Deleted `_Assets/Textures/pine_tree.tscn` (identical unreferenced copy, duplicate UID). Fixed the stale texture UID in `addons/proton_scatter/demos/assets/materials/m_leaves.tres`.
- Still open: "old surface format" warnings (arrow, player, oak_1/3, maple 1/2) need one save of each scene in the editor.

## Session of 2026-12-16 (evening), owner changes verified by the owner in a two-instance run
- **Disconnect cleanup** (owner): `NetworkManager.remove_player(id)` frees `/root/World/<id>` (`get_node_or_null`), connected to `multiplayer.peer_disconnected` in both `host_local()` and `_on_lobby_created()`. `exit_game`/`delete_player`/`_delete_player` removed. The `MultiplayerSpawner` removes the node on clients when the host frees it. Owner said it went fine.
- **Free spawn point** (owner): `World.get_free_spawn_transform()` skips spawn points with a `Players`-group node within 2 m, falls back to any point if all are taken. Used by `World.instance_player` and by `Player.request_spawn_point` (the old `get_random_spawn_transform` is commented out). Reason: two players spawning on the same point stood inside each other and both got stuck. Owner wants players to stay solid to each other (hide each other, B option rejected). Caveats: the joiner's host-side node counts as occupying its own first point (harmless); simultaneous joins could still collide; fewer than players+1 spawn points forces sharing, so add `SP_*` nodes as needed.
- **Stage switch** (owner): `@export var use_full_stage:bool` on `World.gd`. `_ready` frees `$Stage` (3 CSG debug boxes) if true, else `$Stage2` (Stage_1.tscn with trees/rocks). Toggle in the Inspector on the World root; `Stage2` has `visible=false` in the scene, set it true when using the full stage. All peers must use the same value. Reason: hiding a node does not reliably disable its colliders; freeing it does.
- **Warning cleanup** (agent): see "Warning cleanup" section above.
- **Builds**: `AWC_Windows.zip` (195 MB) and `AWC_Linux.zip` (189 MB) in `~/Documents/GameDev/`. Owner keeps the Linux one for himself. Decision: ship Windows first if on Steam later (needs outside testers), Linux can follow as its own depot (Proton is the fallback for Linux users).
- **Editor shortcut**: `~/.local/share/applications/godot-4.7.2.desktop` (project manager launcher).
- **Incident**: the owner's editor froze after the agent rewrote `player.tscn` and ran `--import` while the editor was open. Cause unconfirmed. **Rule: never edit scene files or run `--import` from the agent shell while the owner's editor may be open; ask first.** Headless smoke runs that only read the project are fine.
- Agent shell note: headless runs that init Steam print `CCrossProcessPipe::BWrite ... Broken pipe` and upload a minidump after finishing; the test result lines before it are valid.
- **UPnP removed** (agent, owner approved, 2026-12-16): deleted `Scripts/UPNP.gd`(+`.uid`), `Scenes/upnp.tscn`, `dev/time_upnp.gd`(+`.uid`), and the `noupnp` option in `dev/time_startup.gd`. `NetworkManager.gd` had already dropped all UPnP code (owner). Docs and steering updated. Nothing in the game referenced these files (grep over Scripts, Scenes, project.godot).
- Smoke test note: `dev/smoke_host_shoot.gd` was written against the full stage (arrows hit `Ground`, result `["Ground","Ground"]`). With `use_full_stage=false` (debug boxes) and the random free spawn point, the arrow list varies per run (`[]` or `["1","1"]`), no script errors. Not a UPnP regression (run after the deletion shows no parse errors); the test's expectation is stale. Not investigated further. For a meaningful arrow test set `use_full_stage=true` and `Stage2.visible=true` first.
