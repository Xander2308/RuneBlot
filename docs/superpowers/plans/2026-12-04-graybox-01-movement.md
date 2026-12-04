# Graybox 1 – Bewegung: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A throwaway Godot graybox where the player steers a leader with WASD and an 8-figure troop follows in one of three switchable modes (fixed formation, elastic net, swarm), with live tuning sliders, deployed to GitHub Pages.

**Architecture:** Everything lives in `prototypes/graybox_01_movement/`, built in code (no hand-made scenes beyond one root `.tscn`). Pure steering math sits in a static `FollowModes` script so it can be unit-tested headless; `Troop` owns members and applies the active mode each physics tick; members are kinematic `CharacterBody3D`s using `move_and_slide`. All tuning values live in one `Tuning` script.

**Tech Stack:** Godot 4.7.2, GDScript, Jolt Physics (already set), Compatibility renderer on web. Existing CI `.github/workflows/deploy-web.yml` builds Web + Windows on push to `main`.

**Spec:** `design/game-brief.md`, section „Graybox 1 – Bewegung“.

## Global Constraints

- Godot 4.7.2, GDScript only, no addons/plugins.
- Graybox look only: capsules and boxes, class shown by colour/shape only. No models from `assets/`.
- Troop = 8 figures: leader + shield ×2, warrior ×2, archer ×2, mage ×1. Leader clearly marked (taller + ring on ground).
- Controls: WASD = leader, mouse wheel = zoom, keys 1/2/3 = mode (1 Feste Formation, 2 Elastisches Netz, 3 Schwarm), F = cycle formation shape (Keil/Linie/Kreis, mode 1 only), Tab = tuning panel on/off.
- Not in: enemies, combat, Odin, graphics, sound, menus.
- Terrain flat, invisible edge walls, bridge with rails; nobody can fall off.
- No real pathfinding: local steering + `move_and_slide` only. Formations compress at choke points and fan out after.
- Camera angled top-down, smooth follow of the leader.
- All tuning values in one file (`tuning.gd`).
- On-screen HUD text in German.
- Must run in the browser (web export, Compatibility renderer) and as Windows build.

## Review Focus

1. **Choke point / bridge:** members must not get permanently stuck behind a wall or rail corner; expected: they squeeze through and rejoin. → sim test in Task 4.
2. **Mode switch while moving:** no teleport, no velocity spike; members glide to their new behaviour. → test in Task 4.
3. **Leader turns 180° or stops abruptly:** no figure shoots through the leader or jitters in place; idle gather settles. → test in Task 4.
4. **Sliders at extremes (0 or max):** no NaN, no explosion, figures stay inside the map. → test in Task 3 (math clamps) and Task 5 (panel ranges).
5. **Keyboard focus:** after dragging a slider, WASD and 1/2/3 must still drive the game, not the slider. → Task 5 (all controls `focus_mode = FOCUS_NONE`) with a check step.

---

## File Structure

```
prototypes/graybox_01_movement/
  graybox.tscn        root Node3D with graybox.gd (main scene)
  graybox.gd          wires level, troop, camera, HUD, input actions
  tuning.gd           class_name Tuning – all tuning values (static vars) + ranges
  level.gd            class_name GrayboxLevel – builds floor, walls, test zones
  follow_modes.gd     class_name FollowModes – pure static steering math (XZ plane, Vector2)
  member.gd           class_name TroopMember – CharacterBody3D, class traits, visuals
  leader.gd           class_name TroopLeader – extends TroopMember, WASD accel/decel
  troop.gd            class_name Troop – spawns members, active mode, applies FollowModes
  camera_rig.gd       class_name CameraRig – smooth follow + zoom
  tuning_panel.gd     class_name TuningPanel – sliders bound to Tuning, HUD text
tests/
  run_tests.gd        headless runner (extends SceneTree), runs test_*.gd, exit code 1 on fail
  test_follow_modes.gd
  test_sim.gd         physics simulation of scripted leader paths
tools/
  shot_graybox.sh     renders screenshots of each mode via lavapipe (dev only)
```

Also modified: `project.godot` (main scene + input actions), `.gitignore` (stop ignoring `.claude/agents/`), `README.md` (current state).

---

### Task 1: Toolchain + test runner + project wiring

**Files:**
- Create: `tests/run_tests.gd`, `prototypes/graybox_01_movement/graybox.tscn`, `prototypes/graybox_01_movement/graybox.gd` (empty root for now), `prototypes/graybox_01_movement/tuning.gd`
- Modify: `project.godot`, `.gitignore`
- Add: `.claude/agents/*.md` (from `/home/claude/runeblot-studio/agents/`), `design/game-brief.md` (from `/home/claude/runeblot-studio/design/`), `design/templates/*` (from `/home/claude/runeblot-studio/templates/`)

**Interfaces:**
- Produces: `godot --headless --path . -s tests/run_tests.gd` runs every `tests/test_*.gd`; each test file `extends RefCounted`, every method starting with `test_` is called; helper `assert_true(cond: bool, msg: String)`, `assert_near(a: float, b: float, eps: float, msg: String)` provided by the runner via a base script `tests/test_base.gd` (`class_name TestBase extends RefCounted`).
- Produces: `Tuning` static vars (initial values below), and `Tuning.RANGES: Dictionary` mapping var name → `[min, max]`.

`Tuning` initial values (all `static var`):
```
leader_max_speed = 6.0     leader_accel = 30.0       leader_decel = 40.0
member_speed_factor = 1.25 spacing = 1.4             formation_turn_smooth = 6.0
net_stiffness = 8.0        net_neighbors = 3         net_anchor = 2.5     net_damping = 4.0
swarm_cohesion = 1.0       swarm_separation = 2.5    swarm_alignment = 0.8 swarm_seek = 2.0
separation_radius = 0.9    obstacle_feeler = 1.6     obstacle_push = 6.0
idle_delay = 0.8           idle_gather = 0.85
cam_height = 18.0          cam_pitch_deg = 55.0      cam_follow = 5.0   zoom_min = 10.0  zoom_max = 35.0
```

- [ ] **Step 1:** Download Godot 4.7.2 linux headless to `~/godot/` (same URL scheme as the CI file). Verify: `~/godot/Godot_v4.7.2-stable_linux.x86_64 --version` prints `4.7.2.stable`.
- [ ] **Step 2:** Write `tests/test_base.gd`, `tests/run_tests.gd` and a dummy `tests/test_smoke.gd` with one passing and (temporarily) one failing test. Run the runner; expected: exit code 1, failing test named. Remove the failing test; expected: exit code 0.
- [ ] **Step 3:** Create `tuning.gd`, empty `graybox.gd`/`graybox.tscn`; set `run/main_scene="res://prototypes/graybox_01_movement/graybox.tscn"`; add input actions `move_up/down/left/right` (W/S/A/D + arrows), `mode_1/2/3`, `cycle_shape` (F), `toggle_panel` (Tab). `.gitignore`: replace `.claude/` with `.claude/settings.local.json`. Copy agents, brief, templates.
- [ ] **Step 4:** Verify: `godot --headless --path . --import` then `godot --headless --path . --quit-after 60` exits without script errors.
- [ ] **Step 5:** Commit `chore: graybox 1 scaffold, test runner, studio agents, game brief`.

### Task 2: Level

**Files:** Create `level.gd`; Modify `graybox.gd`; Test `tests/test_sim.gd` (first test only)

**Interfaces:**
- Produces: `GrayboxLevel extends Node3D`; `build() -> void`; `const SIZE := Vector2(60, 40)`; `const SPAWN := Vector3(-24, 0, 0)`; `func zone_points() -> Dictionary` with keys `"open", "trees", "pass", "bridge", "curve"` → `Vector3` waypoint centres (used by sim tests).
- Layout (left → right): spawn on open field; tree cluster (12 box trees, 1×3×1, ~2–4 m apart); choke pass between two rock blocks, gap 2.5 m; river strip (floor gap, visual only, blocked by walls) crossed by a bridge 3 m wide, 10 m long with 0.6 m rails; a 90° curve corridor 4 m wide made of walls. Edge walls invisible (StaticBody3D, no mesh). Floor light grey, obstacles mid grey, bridge brown-grey.

- [ ] **Step 1:** Failing test `test_level_builds`: instantiate `GrayboxLevel`, call `build()`, assert child count > 20, `zone_points()` has all 5 keys, and a downward raycast at each zone point hits floor (y≈0).
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(graybox): test level with zones`.

### Task 3: FollowModes math

**Files:** Create `follow_modes.gd`; Test `tests/test_follow_modes.gd`

**Interfaces (all `static`, XZ plane as `Vector2`):**
- `formation_offsets(shape: int, count: int, spacing: float) -> Array[Vector2]` — local offsets behind the leader (leader faces −Y in local space, so "behind" = +Y). `enum Shape { WEDGE, LINE, CIRCLE }`. Slot order: front slots first, so callers can sort members shield → warrior → mage → archer.
- `to_world(offset: Vector2, leader_pos: Vector2, heading: float) -> Vector2`
- `arrive(pos: Vector2, vel: Vector2, target: Vector2, max_speed: float) -> Vector2` — desired velocity, slows inside 2 m.
- `spring(a: Vector2, b: Vector2, rest: float, k: float) -> Vector2` — force on `a`.
- `net_velocity(i: int, positions: Array[Vector2], velocities: Array[Vector2], anchor: Vector2, neighbors: Array[int], t: Dictionary) -> Vector2` — sum of springs to neighbours (rest = `spacing`) + spring to anchor (k = `net_anchor`, rest 0) − `net_damping`·vel, integrated as velocity change; `t` is a snapshot of Tuning values.
- `nearest(i: int, positions: Array[Vector2], k: int) -> Array[int]`
- `swarm_velocity(i: int, positions, velocities, seek_target: Vector2, t: Dictionary) -> Vector2` — boids: cohesion, separation (within `separation_radius`·2), alignment, seek.
- `separation(i: int, positions: Array[Vector2], radius: float) -> Vector2`
- `clamp_vec(v: Vector2, max_len: float) -> Vector2` — also returns `Vector2.ZERO` for NaN/inf input.

- [ ] **Step 1: Failing tests:**
  - `test_wedge_offsets`: `formation_offsets(WEDGE, 7, 1.4)` → 7 offsets, all `y > 0`, no two closer than 1.0.
  - `test_line_width`: LINE, 7, 1.4 → `max x − min x` ≈ `6 * 1.4` (eps 0.01).
  - `test_circle_radius`: CIRCLE, 7, 1.4 → all offsets equidistant from their centroid (eps 0.01).
  - `test_to_world_rotation`: offset (0,1), heading PI/2 → rotated 90°, length preserved.
  - `test_spring_rest_zero`: points 1.4 apart, rest 1.4 → force length < 1e-4.
  - `test_spring_stretched_pulls`: 3.0 apart, rest 1.4 → force points from a toward b.
  - `test_spring_compressed_pushes`: 0.5 apart, rest 1.4 → force points away from b.
  - `test_separation_pushes_apart`: two points 0.3 apart → separation of point 0 points away from point 1.
  - `test_nearest_k`: 5 points on a line, `nearest(0, pts, 2)` = indices of the two closest.
  - `test_extreme_values_no_nan`: `net_velocity` and `swarm_velocity` with every Tuning value at its range min and at its range max, and with all positions identical → result finite, length ≤ `leader_max_speed * member_speed_factor`.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(graybox): follow mode steering math`.

### Task 4: Members, leader, troop + simulation tests

**Files:** Create `member.gd`, `leader.gd`, `troop.gd`; Modify `graybox.gd`; Test `tests/test_sim.gd`

**Interfaces:**
- `TroopMember extends CharacterBody3D`: `enum Role { LEADER, SHIELD, WARRIOR, ARCHER, MAGE }`; `var role: Role`; `var speed_mul: float` (shield 0.95, warrior 1.0, archer 1.05, mage 0.9, each × random 0.95–1.05, seeded); `func steer(desired: Vector2, delta: float) -> void` (accelerates toward desired velocity, then `move_and_slide`, faces movement direction smoothly); obstacle feelers: 3 rays (forward, ±35°) length `obstacle_feeler`, push sideways by `obstacle_push`. Visual: capsule (r 0.35, h 1.4) coloured by role (shield blue, warrior red, archer green, mage violet), small front nose box to show facing. Leader: gold, h 1.7, ground ring.
- `TroopLeader extends TroopMember`: reads input actions, accel/decel from Tuning; `func set_script_input(dir: Vector2) -> void` overrides input for tests.
- `Troop extends Node3D`: `enum Mode { FORMATION, NET, SWARM }`; `func spawn(at: Vector3, seed: int) -> void`; `var mode: Mode` (setter: no state reset, members keep velocity); `var shape: FollowModes.Shape`; `func cycle_shape() -> void`; `func members() -> Array[TroopMember]` (followers only); `var leader: TroopLeader`. Each `_physics_process`: smooth leader heading (`formation_turn_smooth`), build positions/velocities arrays, compute desired velocity per follower by mode (FORMATION = arrive at slot; NET = net_velocity with anchor = slot; SWARM = swarm_velocity with seek target 2·spacing behind leader), add separation, clamp, `steer()`. Idle: leader speed < 0.2 for `idle_delay` → slot offsets × `idle_gather`, members turn to face outward from troop centre.
- Slot assignment: shields front, then warriors, mage, archers back.

- [ ] **Step 1: Failing sim tests** (each builds level + troop headless, seed 1, steps physics at 120 Hz):
  - `test_path_all_modes`: for each mode, leader scripted through waypoints open → trees → pass → bridge → curve (direct steering toward next waypoint, switch at < 1.5 m), max 40 s. Assert: leader reaches curve; at the end every follower within 10 m of leader; no follower's position unchanged for > 3 s while leader moves (stuck detector); all inside `SIZE` bounds.
  - `test_mode_switch_no_spike`: move right for 3 s in FORMATION, switch to NET, then SWARM; assert no follower speed ever exceeds `leader_max_speed * member_speed_factor + 0.01` and no single-tick position jump > 0.5 m.
  - `test_reverse_and_stop`: run right 3 s, reverse left 2 s, release 3 s; assert no follower's distance to leader ever < 0.4 m, and after 3 s idle every follower speed < 0.3.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS; if the stuck detector fires at pass/bridge, tune feeler/push defaults in `tuning.gd` (not the test thresholds).
- [ ] **Step 5:** Commit `feat(graybox): troop with formation, elastic net and swarm modes`.

### Task 5: Camera, HUD, tuning panel

**Files:** Create `camera_rig.gd`, `tuning_panel.gd`; Modify `graybox.gd`; Create `tools/shot_graybox.sh`

**Interfaces:**
- `CameraRig extends Node3D`: `var target: Node3D`; follows with `cam_follow` lerp at `cam_pitch_deg`, distance from zoom (wheel, clamped `zoom_min..zoom_max`, start 22).
- `TuningPanel extends CanvasLayer`: one `HSlider` + label per entry in `Tuning.RANGES`, writes the static var live; button „Werte kopieren“ copies `name = value` lines to the clipboard (so Alex can send pinned values); toggled by Tab, starts hidden. Every Control `focus_mode = FOCUS_NONE`. HUD (always visible, top-left, German): current mode name, shape (mode 1), key help `WASD bewegen · 1/2/3 Modus · F Form · Tab Regler · Mausrad Zoom`.

RANGES (min, max): leader_max_speed 2–12, leader_accel 5–80, leader_decel 5–80, member_speed_factor 1.0–2.0, spacing 0.8–3.0, formation_turn_smooth 1–20, net_stiffness 0–30, net_neighbors 1–6 (int), net_anchor 0–10, net_damping 0–12, swarm_cohesion 0–5, swarm_separation 0–8, swarm_alignment 0–5, swarm_seek 0–8, separation_radius 0.4–2.0, obstacle_feeler 0.5–4.0, obstacle_push 0–20, idle_gather 0.5–1.2, cam_follow 1–15.

- [ ] **Step 1:** Failing test `test_ranges_cover_tuning` (in `test_follow_modes.gd`): every key in `Tuning.RANGES` is an existing static var and its default lies inside its range.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement camera, panel, HUD. **Step 4:** Run → PASS.
- [ ] **Step 5: Visual check:** `tools/shot_graybox.sh` runs the game with lavapipe (`/opt/lavapipe/use-lavapipe.sh`), scripted leader for 4 s per mode, saves `build/shots/mode_{1,2,3}.png` plus one with the panel open. Look at each: troop visible, leader distinct, HUD readable, panel not covering the troop. Focus check: in the scripted run, simulate a slider drag then `move_right` input and assert the leader moved.
- [ ] **Step 6:** Commit `feat(graybox): camera, HUD and live tuning panel`.

### Task 6: Ship

**Files:** Modify `README.md`

- [ ] **Step 1:** README „Aktueller Stand: Graybox 1 – Bewegung“: what it is, controls, the three test questions from the brief; note that the previous Würfel-Labor remains in `scripts/`/`scenes/` but is no longer the start scene.
- [ ] **Step 2:** Local export check: `godot --headless --export-release "Web" build/web/index.html` succeeds and `build/web/index.wasm` exists (needs web templates, same download as CI).
- [ ] **Step 3:** Full test run → exit 0.
- [ ] **Step 4:** Commit `docs: graybox 1 readme`; push to `main` with `git -c push.negotiate=true push origin main`; watch the Actions run until the Pages deploy is green; open `https://xander2308.github.io/RuneBlot/` once to confirm it loads.
