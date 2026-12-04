class_name Powers
extends RefCounted
## Effects of Odin's three powers. Base effect always; combo only adds bonus.

const NAMES := ["Thors Blitz", "Yggdrasils Wurzeln", "Walküren"]
const TARGET_PICK := 2.5  ## m around the click

static func cost(p: int) -> float:
	return [BattleTuning.cost_blitz, BattleTuning.cost_roots, BattleTuning.cost_valkyrie][p]

## Is the clicked point a valid target right now?
static func valid_target(p: int, point: Vector3, battle: Battle) -> bool:
	match p:
		OdinMode.BLITZ:
			return battle.unit_near(point, CombatUnit.Team.ENEMY, TARGET_PICK) != null
		OdinMode.ROOTS:
			return absf(point.x) <= Battle.ARENA.x / 2.0 and absf(point.z) <= Battle.ARENA.y / 2.0
		OdinMode.VALKYRIE:
			return _valkyrie_target(point, battle, TARGET_PICK) != null
	return false

static func _valkyrie_target(point: Vector3, battle: Battle, max_dist: float) -> CombatUnit:
	var best: CombatUnit = null
	var best_d := max_dist
	var p := Vector2(point.x, point.z)
	for u in battle.all_units():
		if u.team != CombatUnit.Team.TROOP or (u.alive and u.hp >= u.max_hp):
			continue
		var d := u.pos2().distance_to(p)
		if d <= best_d:
			best_d = d
			best = u
	return best

## Apply at release time. The clicked point is re-resolved now (the target may have died meanwhile).
static func apply(p: int, point: Vector3, combo: Dictionary, battle: Battle) -> Vector3:
	var hit_at := point
	match p:
		OdinMode.BLITZ:
			var t := battle.unit_near(point, CombatUnit.Team.ENEMY, INF)
			if t == null:
				return hit_at
			hit_at = t.global_position
			var dmg := BattleTuning.blitz_damage + float(combo.bonus) * BattleTuning.blitz_bonus_mul
			var stun := BattleTuning.blitz_stun + float(combo.extra_seconds)
			t.take_damage(dmg, null)
			t.apply_stun(stun)
			if float(combo.range_mul) > 1.0:
				var second: CombatUnit = null
				var best := BattleTuning.blitz_chain_radius
				for e in battle.living(CombatUnit.Team.ENEMY):
					if e != t and e.pos2().distance_to(t.pos2()) <= best:
						best = e.pos2().distance_to(t.pos2())
						second = e
				if second:
					second.take_damage(dmg * 0.5, null)
					second.apply_stun(stun * 0.5)
		OdinMode.ROOTS:
			var r := BattleTuning.roots_radius * float(combo.range_mul)
			var sec := BattleTuning.roots_seconds + float(combo.extra_seconds) + float(combo.bonus) * BattleTuning.roots_sec_per_bonus
			for e in battle.living(CombatUnit.Team.ENEMY):
				if e.pos2().distance_to(Vector2(point.x, point.z)) <= r + e.radius:
					e.apply_root(sec)
		OdinMode.VALKYRIE:
			var u := _valkyrie_target(point, battle, TARGET_PICK)
			if u == null:
				u = _valkyrie_target(point, battle, INF)
			if u == null:
				return hit_at
			hit_at = u.global_position
			if u.alive:
				u.heal_full()
			else:
				u.revive()
			u.give_shield(float(combo.bonus) * BattleTuning.valkyrie_shield_per_bonus, 6.0)
	if combo.shield:
		for u in battle.living(CombatUnit.Team.TROOP):
			u.give_shield(BattleTuning.algiz_shield, BattleTuning.algiz_seconds)
	return hit_at
