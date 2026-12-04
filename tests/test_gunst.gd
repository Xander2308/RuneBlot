extends TestBase

func _g(v: float) -> Gunst:
	var g := Gunst.new()
	g.value = v
	return g

func test_add_clamps() -> void:
	var g := _g(50)
	g.add(200)
	assert_near(g.value, 100, 0.001, "clamped to 100")
	g.add(-500)
	assert_near(g.value, 0, 0.001, "clamped to 0")

func test_can_enter() -> void:
	assert_true(not _g(19).can_enter(20), "19 < 20")
	assert_true(_g(20).can_enter(20), "20 >= 20")

func test_reserve_and_drain() -> void:
	var g := _g(50)
	assert_true(g.reserve(30), "reserve ok")
	assert_near(g.reserved, 30, 0.001, "reserved 30")
	assert_true(g.drain(15), "drain ok")
	assert_near(g.value, 35, 0.001, "value 35")
	assert_near(g.free_part(), 5, 0.001, "free 5")
	assert_true(not g.drain(10), "free part ran out")
	assert_near(g.value, 30, 0.001, "reserved part intact")

func test_unreserve() -> void:
	var g := _g(50)
	g.reserve(30)
	g.unreserve()
	assert_near(g.reserved, 0, 0.001, "nothing reserved")
	assert_near(g.value, 50, 0.001, "value unchanged")

func test_spend_reserved() -> void:
	var g := _g(50)
	g.reserve(30)
	g.spend_reserved()
	assert_near(g.value, 20, 0.001, "value 20")
	assert_near(g.reserved, 0, 0.001, "reserved 0")

func test_reserve_too_expensive() -> void:
	var g := _g(25)
	assert_true(not g.reserve(30), "cannot reserve 30")
	assert_near(g.reserved, 0, 0.001, "reserved 0")
