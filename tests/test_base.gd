class_name TestBase
extends RefCounted
## Base for headless tests. Methods starting with test_ are run by run_tests.gd.

var failures: Array[String] = []
var tree: SceneTree

func assert_true(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func assert_false(cond: bool, msg: String) -> void:
	assert_true(not cond, msg)

func assert_near(a: float, b: float, eps: float, msg: String) -> void:
	if absf(a - b) > eps:
		failures.append("%s (got %s, expected %s ± %s)" % [msg, a, b, eps])

func assert_eq(a: Variant, b: Variant, msg: String) -> void:
	assert_true(a == b, "%s (got %s, expected %s)" % [msg, str(a), str(b)])
