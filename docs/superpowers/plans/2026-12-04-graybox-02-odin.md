# Graybox 2 – Odin-Moment: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A fixed graybox battle where the troop auto-fights 7 enemies + a telegraphing berserker, and the player can enter Odin mode (world at ~2 %, Gunst hourglass), pick one of 3 powers, pick a target, throw a 5-piece bag into a physics bowl, read the combo and release the power.

**Architecture:** New folder `prototypes/graybox_02_odin/`. Pure rule logic (Gunst, bag combo, power effects) lives in small `RefCounted` scripts that are unit-tested headless. Battle time is a script-level `world_speed` multiplier applied by every combat unit (NOT `Engine.time_scale`), so the bowl — a `SubViewport` with its own `World3D` and real Jolt physics — keeps running at normal speed. A tiny launcher scene becomes the main scene and opens Graybox 1 or 2.

**Tech Stack:** Godot 4.7.2, GDScript, Jolt, Compatibility renderer on web (60 Hz physics on web as in Graybox 1).

**Spec:** `design/game-brief.md`, section „Graybox 2 – Odin-Moment“.

## Global Constraints

- Godot 4.7.2, GDScript only, no addons. Graybox look: capsules/boxes/cylinders only.
- Player troop: same 8 roles and colours as Graybox 1 (`TroopMember.ROLE_COLORS`). Enemies: grey capsules with red ground ring; berserker clearly larger, dark red.
- Battle starts automatically after 2 s. **N** restarts the scene (R stays reserved for regroup). End banner „Sieg“ / „Niederlage“ + „N – nochmal“.
- Tuned so the troop **narrowly loses without Odin**.
- Berserker: windup every ~8 s, 2.5 s windup with growing red ground circle; hit kills 2–3 troop figures; stun or root interrupts the windup.
- Gunst: 0–100, start 50, +10 per enemy killed, +3 per own hit. Enter Odin mode (Space) only if Gunst ≥ cheapest power (20).
- Odin mode: world speed ~2 %, desaturation + chromatic aberration at screen edges. Hourglass drains 5/s (real time) **only while choosing** (power + target). Choosing a power **reserves** its cost (shown on the bar). If the unreserved rest runs out before the throw → mode ends without effect, reservation returns. While the bag rolls the hourglass stands still. On release the reserved cost is deducted. Space while choosing = cancel; Space during throw step = throw.
- Powers: Blitz 30 (damage + 2 s stun, one enemy), Wurzeln 20 (root all enemies in 3 m circle for 3 s), Walküren 40 (fully heal a wounded or revive a fallen own figure). Base effect always; bag only adds bonus.
- Bag: W6 (pips = base bonus); 2 bones (×1 apart, ×2 touching, ×3 stacked); coin (heads = range/radius +50 %, Blitz chains to a 2nd enemy; tails = nothing); rune stick with 4 faces: Thurisaz +1 s stun/root, Sowilo +50 % bonus, Algiz troop briefly shielded, Isa nothing.
- Select power with 1/2/3 or click on a card; target by click in the battlefield; throw by click/Space; combo shown on the pieces and as a sum; bag settles within ~2 s (force-read after 2.5 s).
- Only the hourglass limit model. Not in: troop steering, loot, bag building, skill tree, cave, graphics, sound.
- HUD text German. Must run in browser and as Windows build.

## Review Focus

1. **Bag never settles / piece lands cocked or flies out of the bowl:** expected: forced read after 2.5 s, cocked piece reads its most-up face, pieces outside the bowl are put back and count as their current face. → test in Task 3.
2. **Target dies or is already dead when the power releases** (world still moves at 2 %): expected: Blitz/Wurzeln retarget to nearest valid enemy to the clicked point; Walküren to the clicked figure if still valid, else nearest wounded/fallen; never a crash. → test in Task 5.
3. **Battle ends while in Odin mode:** expected: mode closes cleanly, reservation returned, end banner shown. → test in Task 5.
4. **Restart (N) during Odin mode or mid-throw:** expected: full clean restart, world speed back to 1, effect overlay off. → test in Task 6.
5. **Spamming Space / clicking during read/release phases:** expected: input ignored outside the step it belongs to; no double cast, no negative Gunst. → test in Task 5.

---

## File Structure

```
prototypes/launcher/launcher.tscn, launcher.gd   main scene: two buttons „Graybox 1 – Bewegung“, „Graybox 2 – Odin“
prototypes/graybox_02_odin/
  battle.tscn, battle.gd        root: arena, spawning, camera, wires everything, R restart, end banner
  battle_tuning.gd              class_name BattleTuning – every number (HP, dmg, ranges, costs, drain…)
  gunst.gd                      class_name Gunst – pure: value, reserve, drain, deduct, can_enter
  bag_rules.gd                  class_name BagRules – pure: readings → combo dict
  powers.gd                     class_name Powers – pure-ish: apply(power, target, combo, battle)
  combat_unit.gd                class_name CombatUnit – CharacterBody3D: team, role, hp, AI, world_speed-aware
  berserker.gd                  class_name Berserker extends CombatUnit – windup telegraph, AoE, interrupt
  odin_mode.gd                  class_name OdinMode – state machine IDLE/CHOOSE_POWER/CHOOSE_TARGET/THROW/READ/RELEASE
  bowl.gd                       class_name Bowl – SubViewport + own World3D, pieces, throw(), signal settled(readings)
  odin_fx.gd                    class_name OdinFx – CanvasLayer screen shader (desaturate + chromatic aberration), fade
  hud.gd                        class_name BattleHud – Gunst bar (+reserved part), 3 power cards, combo text, banner
tests/test_gunst.gd, test_bag_rules.gd, test_battle.gd, test_odin_mode.gd, test_bowl.gd
```

---

### Task 1: Launcher + Gunst

**Files:** Create `prototypes/launcher/*`, `prototypes/graybox_02_odin/gunst.gd`, `battle_tuning.gd`, empty `battle.tscn/battle.gd`; Modify `project.godot` (main scene → launcher; input action `odin` = Space, `restart` = N; reuse `mode_1..3` for power keys); Test `tests/test_gunst.gd`

**Interfaces:**
- `Gunst`: `var value: float`, `var reserved: float`; `func add(amount: float)` (clamped 0..100); `func can_enter(min_cost: float) -> bool`; `func reserve(cost: float) -> bool` (false if value < cost); `func unreserve()`; `func drain(amount: float) -> bool` (drains only the unreserved part, returns false when the unreserved part hit 0); `func spend_reserved()`; `func free_part() -> float`.
- `BattleTuning` static vars incl. `gunst_start = 50, gunst_per_kill = 10, gunst_per_hit = 3, gunst_drain = 5, cost_blitz = 30, cost_roots = 20, cost_valkyrie = 40, odin_world_speed = 0.02`.
- Launcher: `Button` „Graybox 1 – Bewegung“ → `graybox.tscn`, „Graybox 2 – Odin“ → `battle.tscn`; Esc in either graybox returns to launcher.

- [ ] Tests: `test_add_clamps` (add 200 → 100, add −500 → 0) · `test_can_enter` (value 19 → false for 20, 20 → true) · `test_reserve_and_drain` (value 50, reserve 30 → reserved 30; drain 15 → value 35, free 5; drain 10 → returns false, value 30 (reserved intact)) · `test_unreserve` · `test_spend_reserved` (value 50, reserve 30, spend → value 20, reserved 0) · `test_reserve_too_expensive` (value 25, reserve 30 → false, reserved 0).
- [ ] RED → implement → GREEN. Launcher smoke: headless `--quit-after 60` on launcher scene, no errors.
- [ ] Commit `feat(graybox2): launcher and Gunst rules`.

### Task 2: BagRules

**Files:** Create `bag_rules.gd`; Test `tests/test_bag_rules.gd`

**Interfaces:**
- `BagRules.combo(readings: Dictionary) -> Dictionary`; readings: `{die: int 1..6, bones: int (0 apart, 1 touching, 2 stacked), coin: bool heads, rune: int (0 Thurisaz, 1 Sowilo, 2 Algiz, 3 Isa)}`; result: `{bonus: float, multiplier: int, range_mul: float, extra_seconds: float, shield: bool, labels: Array[String]}` where `bonus = die * multiplier * (1.5 if Sowilo)`, `multiplier` = 1/2/3, `range_mul` = 1.5 on heads else 1.0, `extra_seconds` = 1.0 on Thurisaz, `shield` on Algiz; `labels` German short texts for the bowl (e.g. „5“, „×3“, „Reichweite +“, „Thurisaz: +1 s“).
- [ ] Tests: `test_plain` (die 4, apart, tails, Isa → bonus 4, mult 1, range 1.0) · `test_touching_bones` (die 5 touching → 10) · `test_stacked_bones` (die 5 stacked → 15) · `test_sowilo` (die 4 stacked Sowilo → 18) · `test_coin_heads` (range_mul 1.5) · `test_thurisaz_algiz` · `test_labels_present` (every non-neutral effect has a label).
- [ ] RED → GREEN → commit `feat(graybox2): bag combo rules`.

### Task 3: Bowl (physics + reading)

**Files:** Create `bowl.gd`; Test `tests/test_bowl.gd`

**Interfaces:**
- `Bowl extends SubViewportContainer`; inside a `SubViewport` with `own_world_3d = true`, size 420×420, its own camera looking into a wooden bowl (StaticBody: floor disc + 16 wall segments, radius 1.2, wall height 0.5) and 5 `RigidBody3D` pieces: die (cube 0.22), 2 bones (capsule r 0.06 h 0.4), coin (cylinder r 0.12 h 0.03), rune stick (box 0.4×0.08×0.08, faces ±Y/±Z = 4 runes).
- `func throw(seed: int) -> void` — drops the pieces from above with seeded random spin/impulse; `signal settled(readings: Dictionary)` (format of Task 2); settle = all pieces linear < 0.05 and angular < 0.1 for 0.3 s, or forced after 2.5 s; a piece outside the bowl radius is moved back to the centre before reading.
- `static func read_die(basis: Basis) -> int`, `static func read_coin(basis: Basis) -> bool`, `static func read_rune(basis: Basis) -> int` — face whose local axis points most up (cocked → most-up face); `static func read_bones(a: Transform3D, b: Transform3D) -> int` — stacked if |Δy| > 0.07 and horizontal distance < 0.25, touching if distance between the two capsule segments < 0.16, else apart.
- `func show_labels(labels: Array[String])` — Label3D over the pieces + sum text under the bowl.
- [ ] Tests: `test_read_die_faces` (6 known bases → 1..6) · `test_read_die_cocked` (45° tilt → the more-up face) · `test_read_coin` · `test_read_rune` · `test_read_bones_cases` (apart / touching / stacked transforms) · `test_throw_settles` (add bowl to tree, throw seeds 1..10, each emits `settled` within 3.0 s with valid readings, no piece outside radius).
- [ ] RED → GREEN → commit `feat(graybox2): physics bowl with readable pieces`.

### Task 4: Combat units, berserker, battle

**Files:** Create `combat_unit.gd`, `berserker.gd`, `battle.gd/.tscn`; Test `tests/test_battle.gd`

**Interfaces:**
- `CombatUnit extends CharacterBody3D`: `enum Team { TROOP, ENEMY }`; `var team`, `var role: TroopMember.Role` (enemies use WARRIOR/ARCHER), `var hp`, `var max_hp`, `var alive := true`, `var stunned_until := 0.0`, `var rooted_until := 0.0`, `var shield := 0.0`; `func setup(team, role, battle)`; `func take_damage(amount: float, from: CombatUnit)`; `func heal_full()`; `func revive()`; `func apply_stun(sec)`, `apply_root(sec)`; AI in `_physics_process`: uses `battle.world_speed` and `battle.clock` (battle time, scaled) for everything; nearest living enemy as target; melee range 1.2, ranged 7 (archer/mage keep distance ≥ 5); attack cooldown per role; hp bar (Sprite3D/billboard quad); death: tips over (rotate 90°), collision off. Signals `died(unit)`, `hit_landed(attacker)`.
- `Berserker extends CombatUnit`: `var windup_left := -1.0`; every `berserker_interval` (8 s battle time) starts windup 2.5 s; red ground disc grows to `berserker_radius` (3 m); at 0 deals `berserker_damage` to troop units in radius (tuned so 2–3 die); `func interrupt()` cancels windup (called by stun/root). Scale 1.6, dark red.
- `Battle` (battle.gd): `var world_speed := 1.0`, `var clock := 0.0` (advances by delta*world_speed), `var gunst: Gunst`, `func units(team) -> Array[CombatUnit]`, `func living(team)`, `func enemy_at(point: Vector3, radius) -> CombatUnit`, `func restart()`, `signal ended(victory: bool)`; spawns troop left (x −8), enemies right (x +8), berserker in enemy middle; starts combat after 2 s; kill/hit hooks add Gunst.
- Tuning (initial, `BattleTuning`): troop hp shield 120, warrior 90, archer 60, mage 55, leader 110; dmg warrior 14/1.0 s, shield 9/1.1 s, archer 10/1.3 s, mage 16/1.8 s; enemy grunt hp 85 dmg 12/1.1 s, enemy archer hp 55 dmg 9/1.3 s; berserker hp 320, melee 22/1.4 s, AoE 70.
- [ ] Tests: `test_without_odin_troop_narrowly_loses` (seeds 1..5, headless at 120 Hz, until ended or 120 s battle time: enemy wins every seed, and in ≥ 3 seeds the enemy has ≤ 3 survivors) — tune `BattleTuning` values (not the test) until green · `test_berserker_hits_and_kills` (windup completes → 2–3 troop casualties in radius when packed) · `test_interrupt_cancels_windup` (apply_stun mid-windup → no damage, windup_left < 0) · `test_world_speed_slows_everything` (world_speed 0.02 for 2 s real → units move < 0.5 m, no attacks land) · `test_gunst_from_kills_and_hits`.
- [ ] RED → GREEN → commit `feat(graybox2): auto-battle with telegraphing berserker`.

### Task 5: Odin mode + powers

**Files:** Create `odin_mode.gd`, `powers.gd`; Modify `battle.gd`; Test `tests/test_odin_mode.gd`

**Interfaces:**
- `OdinMode extends Node`: `enum State { IDLE, CHOOSE_POWER, CHOOSE_TARGET, THROW, READ, RELEASE }`; `var state`; `func try_enter() -> bool`; `func choose_power(p: int) -> bool` (reserves cost; false if unaffordable); `func choose_target(point: Vector3) -> bool`; `func throw_bag()`; `func cancel()`; internally: world_speed = `odin_world_speed` in all states ≠ IDLE; drain `gunst_drain * real_delta` only in CHOOSE_*; drain returns false → cancel (unreserve); bowl `settled` → READ (labels shown 1.0 s real) → RELEASE (spend reserved, `Powers.apply`, world_speed back to 1, state IDLE). Input mapping in battle: Space = enter / cancel (CHOOSE_*) / throw (THROW); 1/2/3 = power; left click = target / throw; anything else ignored per state.
- `Powers.apply(power: int, target_point: Vector3, target: CombatUnit, combo: Dictionary, battle) -> void`: Blitz → `blitz_damage + combo.bonus * blitz_bonus_mul` to target + stun `2 + extra_seconds`; on `range_mul > 1` also hits nearest second enemy within 4 m · Wurzeln → root all enemies within `3 * range_mul` m for `3 + extra_seconds + combo.bonus * roots_sec_per_bonus` · Walküren → revive or full heal target, plus shield `combo.bonus * valkyrie_shield_per_bonus`; Algiz → all troop shield 15 for 3 s. Visible effect: a short vertical light pillar / ring at the target (graybox).
- Retarget rule (Review Focus 2): if the chosen target is invalid at release → nearest valid unit of the right team to the clicked point; none → effect fizzles, cost still spent.
- [ ] Tests: `test_enter_needs_gunst` · `test_world_speed_in_and_out` · `test_drain_only_while_choosing` (2 s in CHOOSE_TARGET → −10; 2 s in THROW/READ → unchanged) · `test_timeout_ends_without_effect` (gunst 22, choose roots, wait → mode ends, value restored to remaining incl. reservation, enemy not rooted) · `test_blitz_full_flow` (enter, 1, target berserker, throw, wait for release → berserker damaged + stunned, windup interrupted, gunst −30 −drain) · `test_target_died_retargets` · `test_battle_end_during_mode` · `test_space_spam_no_double_cast` · `test_valkyrie_revives`.
- [ ] RED → GREEN → commit `feat(graybox2): Odin mode, hourglass and three powers`.

### Task 6: FX, HUD, restart, ship

**Files:** Create `odin_fx.gd`, `hud.gd`; Modify `battle.gd`, `README.md`; Test add to `tests/test_odin_mode.gd`; extend `tools/shot_graybox.gd` (or new `tools/shot_graybox2.gd`)

**Interfaces:**
- `OdinFx extends CanvasLayer`: fullscreen `ColorRect` with a `canvas_item` shader reading `hint_screen_texture`: desaturate by `amount`, RGB split growing toward the edges, slight vignette; `func set_active(on: bool)` tweens `amount` 0↔1 over 0.25 s real time.
- `BattleHud extends CanvasLayer`: Gunst bar top-centre (filled part + reserved part in gold + number); 3 power cards bottom (name, cost, key; greyed when unaffordable; highlighted when chosen); step hint text („Kraft wählen“, „Ziel wählen“, „Werfen – Leertaste/Klick“); combo sum text; end banner; key help line. All controls `FOCUS_NONE`, sliders none.
- Restart: N → `battle.restart()` resets world_speed 1, FX off, OdinMode IDLE, bowl hidden, re-spawn.
- [ ] Tests: `test_restart_during_mode_is_clean` (enter mode, choose power, N → world_speed 1, state IDLE, gunst back to start, unit count fresh) · `test_hud_no_focus`.
- [ ] Visual check: screenshot script: battle running, Odin mode with bowl after a throw (labels visible), end banner. Look at each.
- [ ] README: Graybox 2 section (controls, test questions). Full suite green (also at 60 Hz for battle tests). Commit, merge to `main`, push, watch Pages deploy.
