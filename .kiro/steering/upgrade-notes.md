---
inclusion: always
---

# Revival and 4.1 -> 4.7 upgrade notes

Findings are from static inspection only (nothing has been run). Items marked "verify" need confirmation in the 4.7 editor or the official upgrade docs (docs.godotengine.org "Upgrading from Godot 4.x to 4.y").

## Recommended upgrade procedure
1. Create a git branch (e.g. `upgrade-4.7`) and a copy of the project outside the repo as a backup. Opening in 4.7 rewrites .tscn/.tres/uid files and builds a new `.godot/` cache.
2. Remove obsolete addon first (see below), then open with 4.7.2 and let it import (~400 MB assets, first import is slow).
3. Fix script/parse errors, then scene load errors, then run-time checks (host + join with two instances).
4. Step through minor versions only if 4.7 fails to load things (4.1 -> 4.7 skips 6 releases).

## Known/likely breakage
- **godot-jolt addon**: Jolt is built into Godot since 4.4. Delete `addons/godot-jolt/`, and the `extension_list.cfg` entry goes away on its own. Keep `3d/physics_engine="JoltPhysics3D"` (valid built-in). Jolt-built-in has behavior differences vs the addon (e.g. default body settings); retest the arrow RigidBody3D.
- **Third-party plugins are 4.1-era**: proton_scatter 4.0, zylann.hterrain 1.7.2, cyclops_level_builder 1.0.1, ScreenSwitcher 1.0. Check each for a current release compatible with 4.7. Stage_1 depends on proton_scatter scripts (`src/scatter.gd`, modifiers, shapes) and `Stage_1.tres` cache. If proton_scatter fails, the scatter cache or a rebuild is needed. Cyclops is an editor-only level builder with an autoload scene (`CyclopsAutoload`): consider removing the autoload from the shipped game if unused. HTerrain appears unused by any scene (TerrainData/ is orphaned): confirm, then drop the addon and data if so.
- **SkeletonIK3D** (`Aim_IK`): deprecated since 4.3 and replaced by `SkeletonModifier3D` based IK in newer versions. Still present, but driven differently (modifier runs inside skeleton update). Verify aim pose still works.
- **`Skeleton3D.clear_bones_global_pose_override()`** used in `Player.updateAim`: the global pose override API was removed/deprecated with the 4.3 SkeletonModifier3D refactor (verify). Likely needs deleting (modifier stop is enough).
- **Mixamo BoneMap / retargeting** (`_Assets/ArcherAssets/Mixamo BoneMap.tres`, `Archer_packed.glb` embedded skeleton in player.tscn): re-import may change bone naming or rest poses. Verify animations and `BoneAttachment3D` bone names (`mixamorig_*`, `Chest`).
- **Large embedded data in `player.tscn`** (6.8 MB, ~12k lines: skeleton + animation library inline). Opening/saving will be slow; consider later extracting.
- **Rendering**: Forward+, SDFGI toggle in options, volumetric fog + FogVolume, tonemap_mode 2 (Reinhard, enum values shifted over versions, verify). 4.4+ changed some defaults (glow, shadow filtering, tonemap, ACES/AgX behavior). Check visuals vs older look.
- **Multiplayer**: `ENetMultiplayerPeer`, `MultiplayerSpawner/Synchronizer` APIs are stable. `.tscn` replication config may need re-saving. See code issues below.
- **Input/UID/format**: `.tscn` loaded with uid="uid://..." and `load_steps`. 4.4+ switched to text-based UIDs stored as `.uid` files for scripts/shaders; they will be generated on open. Commit them. `.gitignore` already ignores `.godot/`.
- **Typed GDScript warnings** may appear (unused parameters, `@warning_ignore` usage is fine).
- `@export var playerScene: PackedScene` in PlayMenu.tscn instance (`Scenes/UI/play_menu.tscn`) references player.tscn: that standalone scene is not used by World (World embeds its own menu nodes). Candidate for deletion.

## Code issues found in current scripts (independent of upgrade)
- `Player.gd` Esc handler: connects `pause`/`unpause` to the SignalRouter on every toggle (duplicate connections; errors on 2nd press in Godot 4: "already connected").
- `Player.gd` `player_disguise_finished.connect(...)` on every aim start: same duplicate connect problem.
- `spawnBullets` (authority RPC) on remote peers calls `get_node("/root/World/"+name).shoot_arrow()`: node path assumes player is a direct child of World with that name. Duplicate arrow logic for authority/non-authority.
- Arrow hit logic runs on every peer (not server-authoritative): `is_dead`/`score` mutated locally, then relies on synchronizer. Cheating and desync risk. Arrow `arrow_speed` is hard-coded to 10 in `shoot_arrow`.
- 100 Hz RPC timer (`wait_time=0.01`) for aim and shoot state is wasteful. Reliable RPCs at that rate will saturate.
- `NetworkManager`: `exit_game`/`delete_player` target `get_node("player "+id)` (name mismatch with `str(id)`), `peer_disconnected.connect` is added inside `exit_game`. UPnP discovery blocks startup 2 s and `_exit_tree` can crash if `upnp` setup failed. External IP label is commented out.
- `PlayMenu.gd`: no validation of IP text ("to do: handle invalid IPs").
- `hotkey_rebind_item.gd`: only the first event of an action is shown/bound; `Shoot`/`Aim` are mouse buttons (`physical_keycode` on those would be wrong if listed).
- `base_skill_button.gd`: debug `print_debug` calls and Line2D drawing via global positions at `_ready`.
- Repository hygiene: stray `*.tmp` (Godot save leftovers, in Scenes/, _Assets/Props), `*.blend1` backups, 41 MB `autumn_tree.tscn`, 97 MB `Sky_HDRI.exr`, 34 MB menu JPG, raw 4K PNG textures duplicated per Mixamo animation (`*_Archer_Clothes_diffuse.png` repeated x4). `.gitignore` lacks `*.tmp`, `*.blend1`. No git-lfs attributes though `.git/config` has an `[lfs]` section. Music track is "NOT COMMERCIAL USE".

## Ideas for "bringing it to life" (not yet agreed, for discussion)
Server-authoritative hit detection and respawn, proper lobby/dedicated or relay hosting, arrow ballistics tuning (draw strength skill), more skills, HUD (health/score/scoreboard), second map, bots/test dummies. Pick scope with the owner first.
