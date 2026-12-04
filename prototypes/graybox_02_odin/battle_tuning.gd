class_name BattleTuning
extends RefCounted
## Every number of Graybox 2 in one place.

# Gunst / Odin
static var gunst_start := 50.0
static var gunst_per_kill := 10.0
static var gunst_per_hit := 3.0
static var gunst_drain := 5.0
static var cost_blitz := 30.0
static var cost_roots := 20.0
static var cost_valkyrie := 40.0
static var odin_world_speed := 0.02
static var read_show_time := 1.0  ## s (real) the combo stays visible before release

# Powers
static var blitz_damage := 45.0
static var blitz_bonus_mul := 4.0
static var blitz_stun := 2.0
static var blitz_chain_radius := 4.0
static var roots_radius := 3.0
static var roots_seconds := 3.0
static var roots_sec_per_bonus := 0.25
static var valkyrie_shield_per_bonus := 4.0
static var algiz_shield := 15.0
static var algiz_seconds := 3.0

static func min_cost() -> float:
	return minf(cost_roots, minf(cost_blitz, cost_valkyrie))
