class_name Powers
extends RefCounted
## Effects of Odin's three powers. Base effect always; combo only adds bonus.

const NAMES := ["Thors Blitz", "Yggdrasils Wurzeln", "Walküren"]
const TARGET_PICK := 2.5  ## m around the click

static func cost(p: int) -> float:
	return [BattleTuning.cost_blitz, BattleTuning.cost_roots, BattleTuning.cost_valkyrie][p]

## Automatic target (decision A): returns a world point, or null when there is nothing to do.
static func auto_target(p: int, battle: Battle) -> Variant:
	match p:
		OdinMode.BLITZ:
			var bz := battle.berserker
			if bz and bz.alive and bz.windup_left >= 0.0:
				return bz.global_position
			# strongest enemy close to the troop (fallback: nearest to the troop)
			var troop := battle.living(CombatUnit.Team.TROOP)
			var best: CombatUnit = null
			var best_score := -INF
			for e in battle.living(CombatUnit.Team.ENEMY):
				var d := INF
				for t in troop:
					d = minf(d, e.pos2().distance_to(t.pos2()))
				var score := e.hp - d * 15.0
				if score > best_score:
					best_score = score
					best = e
			return best.global_position if best else null
		OdinMode.ROOTS:
			var enemies := battle.living(CombatUnit.Team.ENEMY)
			var best_p = null
			var best_n := 0
			for c in enemies:
				var n := 0
				var sum := Vector2.ZERO
				for e in enemies:
					if e.pos2().distance_to(c.pos2()) <= BattleTuning.roots_radius:
						n += 1
						sum += e.pos2()
				if n > best_n:
					best_n = n
					var m := sum / n
					best_p = Vector3(m.x, 0, m.y)
			return best_p
		OdinMode.VALKYRIE:
			var fallen: CombatUnit = null
			var wounded: CombatUnit = null
			var worst := 1.0
			for u in battle.all_units():
				if u.team != CombatUnit.Team.TROOP:
					continue
				if not u.alive:
					fallen = u
				elif u.hp / u.max_hp < worst:
					worst = u.hp / u.max_hp
					wounded = u
			var t := fallen if fallen else wounded
			return t.global_position if t else null
	return null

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
			var u := _valkyrie_target(point, battle, 0.6)  # the auto-picked figure itself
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
