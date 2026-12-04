extends TestBase

func _r(die: int, bones: int, heads: bool, rune: int) -> Dictionary:
	return {"die": die, "bones": bones, "coin": heads, "rune": rune}

func test_plain() -> void:
	var c := BagRules.combo(_r(4, 0, false, BagRules.ISA))
	assert_near(c.bonus, 4, 0.001, "bonus = pips")
	assert_true(c.multiplier == 1, "x1 apart")
	assert_near(c.range_mul, 1.0, 0.001, "no range on tails")

func test_touching_bones() -> void:
	assert_near(BagRules.combo(_r(5, 1, false, BagRules.ISA)).bonus, 10, 0.001, "touching x2")

func test_stacked_bones() -> void:
	assert_near(BagRules.combo(_r(5, 2, false, BagRules.ISA)).bonus, 15, 0.001, "stacked x3")

func test_sowilo() -> void:
	assert_near(BagRules.combo(_r(4, 2, false, BagRules.SOWILO)).bonus, 18, 0.001, "4*3*1.5")

func test_coin_heads() -> void:
	assert_near(BagRules.combo(_r(1, 0, true, BagRules.ISA)).range_mul, 1.5, 0.001, "heads = range +50%")

func test_thurisaz_algiz() -> void:
	assert_near(BagRules.combo(_r(1, 0, false, BagRules.THURISAZ)).extra_seconds, 1.0, 0.001, "Thurisaz +1 s")
	assert_true(BagRules.combo(_r(1, 0, false, BagRules.ALGIZ)).shield, "Algiz shield")
	assert_true(not BagRules.combo(_r(1, 0, false, BagRules.ISA)).shield, "Isa no shield")

func test_labels_present() -> void:
	var c := BagRules.combo(_r(6, 2, true, BagRules.THURISAZ))
	var joined := " ".join(c.labels)
	for part in ["6", "×3", "Reichweite", "Thurisaz"]:
		assert_true(joined.contains(part), "label contains %s (%s)" % [part, joined])
