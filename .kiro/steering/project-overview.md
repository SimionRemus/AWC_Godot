---
inclusion: always
---

# AWC (Archery Wars Clone) - Project Overview

Multiplayer 3D archer-shooter prototype in Godot. Repo: github.com/SimionRemus/AWC_Godot (branch `main`). Owner: remus (Python-first, new to large Godot codebases: explain non-obvious steps).

## State (inspected 2026-12-14)
- Last saved with Godot **4.1** (`config/features=("4.1","Forward Plus")`). Target: **4.7**. Flatpak Godot on this machine is 4.7.2 (`flatpak run org.godotengine.Godot`). The project has NOT been opened or upgraded yet.
- `git` is not on PATH in the agent shell; history was not inspected. The tree is exactly the GitHub checkout.
- Prototype scale: ~1 level, 1 player scene, 1 weapon (bow), 1 skill (Disguise). About 25 small GDScript files, ~950 lines total in `Scripts/`.
- Main scene: `res://Scenes/World.tscn` (contains menus, environment, Stage_1 instance, spawn points).

## Layout
- `Scenes/` World, player, arrow, upnp, Stage_1, `UI/`, `Skills/`.
- `Scripts/` all project GDScript. `Autoloads/` = NetworkManager, Signal_Router.
- `Shaders/` GlobalScaleShader (world-space measurement grid), GridShader.
- `_Assets/` 383 MB: archer (Mixamo-rigged, `Archer_packed.glb`, `AnimationLibrary.res`), bow/arrow FBX, props (trees), textures, UI theme, HDRI sky (97 MB .exr).
- `addons/` (96 MB): ScreenSwitcher, cyclops_level_builder, godot-jolt, proton_scatter, zylann.hterrain.
- `TerrainData/` HTerrain data (appears unused by any scene, see upgrade-notes).
- `Stage_1.tres` (13 MB): ProtonScatter cache for Stage_1.
- `audio/` bow sfx, one skill sfx, one music track (filename says NOT COMMERCIAL USE).

## Autoloads
`NetworkManager`, `SignalRouter`, `CyclopsAutoload` (addon scene).

## Input map (project.godot)
Forward/Backward/Left/Right (WASD + arrows), Jump (Space), Sprint (Shift), Crouch (Ctrl), Dance (P), Die (L, debug), ToggleMouseCaptured (Esc), Aim (RMB), Shoot (LMB), Skills (Tab), Trigger_Skill_1..4 (1-4).

## User conventions (apply to all edits)
- Indent with **tabs**. Match existing GDScript style (untyped, `@onready` node lookups, snake/camel mix). Do not introduce new patterns without discussing.
- Targeted edits, not rewrites. No docs, no tests unless asked.
- Never hand-edit the huge `.tscn` files (`player.tscn` is 6.8 MB, `*/scenes/*.tscn` props up to 41 MB) with text tools beyond targeted `str_replace`; never read them whole. Use `grep -n '^\[node'` outlines.
- Godot CLI: `flatpak run org.godotengine.Godot --headless --path <project> ...`. Back up / branch before any import or upgrade, since opening the project rewrites resources.
