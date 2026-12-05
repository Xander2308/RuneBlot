class_name BattleTuning
extends RefCounted
## Every number of Graybox 2 in one place.

# Gunst / Odin
static var gunst_start := 50.0
static var gunst_per_kill := 10.0
static var gunst_per_hit := 0.25  ## brief said 3 – that filled the bar in seconds (≈7 hits/s)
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

# Unit mechanics, package A (only where Battle.mechanics is on: the island)
static var gunst_dedicated := 5.0   ## extra Gunst when the enemy the Jarl dedicated to Odin falls
static var shield_wall_dist := 2.6  ## m: two shields this close lock into a Skjaldborg
static var wall_ranged_cut := 0.6   ## share of ranged damage a shield wall turns aside
static var shield_front_cut := 0.2  ## share of any frontal damage a shield turns aside
static var taunt_radius := 3.0      ## melee enemies this close to a shield wall attack it first
static var fire_interval := 8.0     ## s between fire-arrow volleys (while enemy archers live)
static var fire_warn := 1.2         ## s the red circle shows before the arrows land
static var fire_burn := 3.0         ## s the ground burns
static var fire_radius := 2.5
static var fire_dps := 12.0
static var rage_time := 6.0         ## s of berserksgangr below half health
static var rage_speed := 1.4
static var exhaust_time := 4.0      ## s of exhaustion after the rage: slow, double damage taken

# Package B
static var galdr_interval := 10.0   ## s between the völva's rune circles
static var galdr_radius := 4.0
static var galdr_time := 4.0        ## s enemies in the circle stay weakened
static var galdr_cut := 0.35        ## share of their damage the galdr takes away
static var pack_bonus := 0.25       ## raiders: extra damage when three of them press one target
static var pack_radius := 2.5
static var opening_volley := 3.0
static var charge_push := 1.2       ## m the warriors' opening blow throws an enemy back (Eberrüssel)
static var charge_stun := 0.5    ## s at the start our archers shoot twice as fast

static func min_cost() -> float:
	return minf(cost_roots, minf(cost_blitz, cost_valkyrie))

# Units: [hp, damage, cooldown s, range m, speed m/s]
static var stats := {
	"leader": [198.0, 14.9, 1.0, 1.2, 3.2],
	"shield": [216.0, 10.3, 1.1, 1.2, 3.0],
	"warrior": [162.0, 16.1, 1.0, 1.2, 3.2],
	"archer": [108.0, 11.5, 1.3, 7.0, 3.0],
	"mage": [99.0, 18.4, 1.8, 6.5, 2.8],
	"grunt": [153.0, 12.0, 1.1, 1.2, 3.0],
	"enemy_archer": [99.0, 9.0, 1.3, 7.0, 2.9],
	"berserker": [380.0, 22.0, 1.4, 1.6, 2.6],
}
static var berserker_interval := 10.0
static var berserker_windup := 2.5
static var berserker_radius := 3.0
static var dodge_window := 0.9   ## s before the berserker's chop lands: fighters (not shields) leap back
static var berserker_aoe := 165.0
static var start_delay := 2.0
