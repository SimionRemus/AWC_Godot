---
inclusion: always
---

# AWC (Archery Wars Clone) - Project Overview

Inspired by the Warcraft 3 custom map "Archery Wars" (top-down); this game takes the same ideas to first-person 3D. "AWC" is a working title and will change, so do not hardwire it: the Steam lobby tag uses `ProjectSettings.get_setting("application/config/name")`.

Multiplayer 3D archer-shooter prototype in Godot. Repo: github.com/SimionRemus/AWC_Godot (branch `main`). Owner: remus (Python-first, new to large Godot codebases: explain non-obvious steps).

## State (inspected 2026-12-14)
- Last saved with Godot **4.1** (`config/features=("4.1","Forward Plus")`). Upgraded to **4.7.2** (done). Godot on this machine: official native binary `~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64` (the Flatpak was removed 2026-12-16 because Steam networking crashes inside the Flatpak sandbox, see handover).
- `git` is not on PATH in the agent shell; history was not inspected. The tree is exactly the GitHub checkout.
- Prototype scale: ~1 level, 1 player scene, 1 weapon (bow), 1 skill (Disguise). About 25 small GDScript files, ~1000 lines total in `Scripts/`.
- Main scene: `res://Scenes/World.tscn` (contains menus, environment, Stage_1 instance, spawn points).

## Layout
- `Scenes/` World, player, arrow, Stage_1, `UI/`, `Skills/`.
- `Scripts/` all project GDScript. `Autoloads/` = NetworkManager, Signal_Router.
- `Shaders/` GlobalScaleShader (world-space measurement grid), GridShader.
- `_Assets/` 383 MB: archer (Mixamo-rigged, `Archer_packed.glb`, `AnimationLibrary.res`), bow/arrow FBX, props (trees), textures, UI theme, HDRI sky (97 MB .exr).
- `addons/`: godotsteam (Steam networking), ScreenSwitcher, cyclops_level_builder, proton_scatter (godot-jolt and zylann.hterrain were removed; `TerrainData/` deleted).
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
- Godot CLI: `~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path <project> ...` (native, no sandbox: `-s /tmp/x.gd` works without extra flags). Game logs: `~/.local/share/godot/app_userdata/AWC/logs/` (last 5 kept). Editor settings: `~/.config/godot/`. Back up / branch before any import or upgrade, since opening the project rewrites resources.

## Documentation
- `docs/` is the human-facing documentation (owner asked for it): `docs/architecture.md` (current state and problems), `docs/refactor-plan.md` (proposed decisions D1–D6 and phases), `docs/ideas.md` (undecided ideas for the owner to review: reticle options, draw strength). Keep them updated when architecture changes. Steering files stay agent-facing.
- Refactor decisions (details in `docs/refactor-plan.md`): D1 host referee + periodic movement plausibility check; D2 fire-RPC with local cosmetic arrows and host-side hit checks; D3 sync compact gameplay state (maybe a bitmask), host may withhold hidden states; D4 child-node components (Movement, Bow, AnimationDriver); D5 menus in Main.tscn, level in own scene (more maps later); D6 removals still being discussed item by item.
- **Exceptions the owner granted: the agent may do cleanup/removals of unused files on its own, and may write debug/test helper code that is not part of the shipped game (e.g. headless test scripts under /tmp or a clearly separated dev folder). Everything else follows the rule below.**
- **WORKING MODE (owner's explicit request): the owner makes the code changes themselves to learn. Do NOT edit gameplay code, scenes or scripts unless the owner asks for a specific change. Break work into small numbered steps: explain what and why, name the file and lines, wait for the owner to do it and report back. The agent may read code, run headless tests/screenshots, write docs and diagrams.**
- Diagrams live in `docs/` (`architecture-detail.svg`, `skill-tree.svg`). Skill tree facts: 26 skills (21 root + 5 children), 3 levels each, only Disguise has code, no skill points or gold economy exists in code.

## Design intent (from owner)
- **Disguise/Decoy**: when activated, the disguised player becomes a real, solid object in the world for everyone except the player using it. Final version picks randomly from a list of objects (currently a single oak tree scene, `Decoy` child of Player). Not being worked on yet. The decoy collider must not collide with its own player (currently disabled via collision layer/mask 0 on `Decoy/StaticBody3D`, see upgrade-notes); the real solid version needs a separate collider and replication design.
- Goal: playable multiplayer POC for friends over the internet (no Tailscale for friends), eventually a finished game. Upgrade to 4.7 first, then gameplay work.
