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
- (FIXED 2026-12-21, connected once in `_ready`) `Player.gd` Esc handler: connects `pause`/`unpause` to the SignalRouter on every toggle (duplicate connections; errors on 2nd press in Godot 4: "already connected").
- (FIXED 2026-12-21) `Player.gd` `player_disguise_finished.connect(...)` on every aim start: same duplicate connect problem.
- (FIXED 2026-12-17: `spawnBullets()` now just calls `shoot_arrow()`; arrow hit logic still runs on every peer) `spawnBullets` (authority RPC) on remote peers called `get_node("/root/World/"+name).shoot_arrow()`: node path assumes player is a direct child of World with that name. Duplicate arrow logic for authority/non-authority.
- Arrow hit logic runs on every peer (not server-authoritative): `is_dead`/`score` mutated locally, then relies on synchronizer. Cheating and desync risk. Arrow `arrow_speed` is hard-coded to 10 in `shoot_arrow`.
- (FIXED 2026-12-17, event-driven RPCs, timer removed) 100 Hz RPC timer (`wait_time=0.01`) for aim and shoot state is wasteful. Reliable RPCs at that rate will saturate.
- (FIXED 2026-12-16, replaced by `remove_player`) `NetworkManager`: `exit_game`/`delete_player` target `get_node("player "+id)` (name mismatch with `str(id)`), `peer_disconnected.connect` is added inside `exit_game`. UPnP discovery blocks startup 2 s and `_exit_tree` can crash if `upnp` setup failed. External IP label is commented out.
- `PlayMenu.gd`: no validation of IP text ("to do: handle invalid IPs").
- `hotkey_rebind_item.gd`: only the first event of an action is shown/bound; `Shoot`/`Aim` are mouse buttons (`physical_keycode` on those would be wrong if listed).
- `base_skill_button.gd`: debug `print_debug` calls and Line2D drawing via global positions at `_ready`.
- Repository hygiene: stray `*.tmp` (Godot save leftovers, in Scenes/, _Assets/Props), `*.blend1` backups, 41 MB `autumn_tree.tscn`, 97 MB `Sky_HDRI.exr`, 34 MB menu JPG, raw 4K PNG textures duplicated per Mixamo animation (`*_Archer_Clothes_diffuse.png` repeated x4). `.gitignore` lacks `*.tmp`, `*.blend1`. No git-lfs attributes though `.git/config` has an `[lfs]` section. Music track is "NOT COMMERCIAL USE".

## Ideas for "bringing it to life" (not yet agreed, for discussion)
Server-authoritative hit detection and respawn, proper lobby/dedicated or relay hosting, arrow ballistics tuning (draw strength skill), more skills, HUD (health/score/scoreboard), second map, bots/test dummies. Pick scope with the owner first.

## Upgrade progress log (2026-12-14, headless 4.7.2, no editor session yet)
Done:
- Deleted `addons/godot-jolt/` (built-in Jolt used; no gdextension errors).
- Replaced `addons/proton_scatter` with upstream main (4.2.0). Old 4.0 failed to parse on 4.7 (missing `Util.string_to_curve`, `compute_relax.glsl` import). Stage_1 still needs the addon's `demos/assets/*.tscn` (rock, grass, bush, pine), so do not strip `demos/`.
- All `*.fbx.import`: `fbx/importer=1` (FBX2glTF external tool, not installed, error 127) changed to `0` (built-in ufbx). Re-imported cleanly. Imports lost their old UIDs, so some scenes fall back to text paths with a warning until re-saved in the editor.
- ufbx drops the old `RootNode` wrapper: fixed parent paths in `_Assets/Props/scenes/{oak_1,oak_2,oak_3,maple_autumn_1,maple_autumn_2}.tscn` (`RootNode/X` -> `X`, `RootNode` -> `.`).
- `project.godot`: added `[filesystem] import/blender/enabled=false` (a missing Blender made headless import abort before importing textures/audio; `.blend` files are not used by any scene), `config/features` set to `4.7`.
- Verified headless: project imports with no errors, main scene loads, a scripted host spawns player `1` at a spawn point and `shoot_arrow()` creates an arrow. SkeletonIK3D `start()/stop()` and `clear_bones_global_pose_override()` ran without error (deprecated but still present).

Remaining warnings/errors seen (not yet fixed, believed pre-existing):
- (FIXED 2026-12-17) `Player.gd:38` `$IK_Target_Slot` not found (node is under `Head/`), `Target.gd` `$"../../Head/Camera3D"` wrong path (now `$Head/IK_Target_Slot` and `$"../../Camera3D"`).
- 386 "couldn't resolve track" warnings: 193 animation tracks in player.tscn point to `Armature_001/Skeleton3D:mixamorig_*` (stale, other tracks use `%GeneralSkeleton`). Likely harmless leftovers; check visually.
- "old surface format" warnings: meshes in arrow/player/tree scenes upgrade at every load until re-saved in the editor.
- `UPNP.gd` `_exit_tree` errors when no UPnP gateway exists (as predicted).
- `base_skill_button.gd` debug prints; UID duplicate warning for `pine_tree.tscn` (FIXED 2026-12-16: the `_Assets/Textures` copy was deleted).
- 311 `.uid` files were generated: commit them.
- Not tested: real window rendering/visual look, two-instance networking, animation/IK visuals, UI interaction, export.
- HTerrain: removed (see Cleanup log below).

## Editor first-open log (user opened project in 4.7.2 editor; deferred, user said "leave for now")
- **zylann.hterrain 1.7.2 does not compile on 4.7**: "Not all code paths return a value" in `hterrain.gd:383,430`, `tools/util/interval_slider.gd:41,51`, `hterrain_detail_layer.gd:253,260`, `hterrain_texture_set.gd:90,97`; cascades to `terrain_painter.gd`, `brush_editor.gd`, `detail_editor.gd`, `texture_set_editor.gd` ("Failed to compile depended scripts"). Plugin is still enabled in `[editor_plugins]`. HTerrain is unused by any scene, so the planned fix is removing the addon, `TerrainData/` and its plugin entry (needs owner's go-ahead), not patching it.
- Old-surface-format warnings (arrow.tscn, player.tscn, oak_1/oak_3, maple_autumn_1/2): fixed by saving those scenes once in the editor.
- `graph_offset property is deprecated` (a VisualShader resource, harmless).
- "Add Autoload" line in output (editor message, probably from the Cyclops plugin autoload).
- UID duplicate: `addons/proton_scatter/demos/assets/pine_tree.tscn` vs `_Assets/Textures/pine_tree.tscn` (the latter is a copy; Stage_1 uses the addon one).
- `addons/proton_scatter/demos/assets/materials/m_leaves.tres:4` has an invalid texture UID, falls back to text path `textures/t_leaves_1.png` (harmless, resolves on re-save).

## Fixed: player ran extremely fast / drifted on host
- Cause: the hidden `Decoy` (oak_1.tscn instance, child of the Player) contains an active `StaticBody3D` with a concave collider on layer 1. It moved with the player and collided with the player's own CharacterBody3D, so depenetration pushed the player at ~33 m/s even with no input. It only started after the FBX node-path fix (`RootNode` removal) made that body load again.
- Fix: in `Scenes/player.tscn`, override `Decoy/StaticBody3D` with `collision_layer=0`, `collision_mask=0`. Verified headless: idle velocity 0, Forward gives 5 m/s.
- Side effect to remember: the decoy is not solid to other players or arrows. If the Disguise skill should be hit-testable, add a dedicated hitbox instead of a StaticBody child.

## Fixed: archers T-posing, bow floating
- Cause: `Archer_packed/Armature/GeneralSkeleton/Akai` (MeshInstance3D) loaded with an empty `skeleton` path in 4.7 (the 4.1 scene omitted the line because `..` was the default). Bones animated (bow `BoneAttachment3D` followed them) but the skinned mesh stayed in bind pose.
- Fix: added `skeleton = NodePath("..")` to the Akai node in `Scenes/player.tscn`. Verified with a windowed render: idle pose, bow in hand.
- Lesson: other scenes with skinned meshes that relied on the old default may need the same explicit path. Only `Akai` uses a `Skin` in this project.
- Handy: windowed screenshot test = Godot script with `-s` that hosts, adds a Camera3D in front of `World/1`, and saves `root.get_texture().get_image()`; now `dev/screenshot_player.gd` with the native binary (Flatpak removed 2026-12-16) (display is available from the agent shell).

## Cleanup log (owner approved agent-run cleanup)
- Removed `addons/zylann.hterrain/` and `TerrainData/` (unused, did not compile on 4.7; editor had already dropped it from `[editor_plugins]`).
- Removed `Scenes/Skills/Draw_Strength.tscn` (empty stub; design text lives in the skill tooltips) and the unreferenced `Scenes/UI/GFX_other.tscn` + `Scripts/UI/GFX_other.gd`. Kept `Scenes/Skills/BaseSkill.tscn` (Disguise instances it).
- Verified: headless import has no errors (after a second import pass cleared stale HTerrain loader/saver registrations), main scene loads, host spawns, an arrow flies, hits `Ground`, freezes and reparents.
- Left on purpose: `*.tmp`/`*.blend1` files (owner: later), Cyclops addon and autoload (decision pending), stale `Scenes/UI/main_menu.tscn`/`play_menu.tscn` (delete when `Main.tscn` replaces the menus), `SignalRouter` (will be slimmed during the networking refactor).
- Design note from owner: skills "Uncanny Reflexes" and "Blur" intentionally share the same text. Each chance is rolled separately and both can be active.
