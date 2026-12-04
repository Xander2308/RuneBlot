extends SceneTree
## Headless runner: godot --headless --path . -s tests/run_tests.gd
## Optional filter: -- <substring of test file or method>

class ErrorCounter extends Logger:
	var count := 0
	var last := ""
	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		var msg := rationale if rationale != "" else code
		if msg.contains("Jolt Physics job system"):
			return  # engine-internal warning when many test worlds pile up; not our code
		count += 1
		last = msg

var _errors := ErrorCounter.new()

func _initialize() -> void:
	OS.add_logger(_errors)
	_run.call_deferred()

func _run() -> void:
	var filt := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filt = args[0]
	var dir := DirAccess.open("res://tests")
	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_base.gd":
			files.append(f)
	files.sort()
	var passed := 0
	var failed := 0
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			failed += 1
			print("FAIL ", f, " (script does not load – parse error?)")
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			if filt != "" and not Array(filt.split(",")).any(func(x): return f.contains(x) or name.contains(x)):
				continue
			var inst: TestBase = script.new()
			inst.tree = self
			var errs_before := _errors.count
			await inst.call(name)
			if _errors.count > errs_before:
				inst.failures.append("engine/script error during test: " + _errors.last)
			if inst.failures.is_empty():
				passed += 1
				print("PASS ", f, "::", name)
			else:
				failed += 1
				print("FAIL ", f, "::", name)
				for msg in inst.failures:
					print("    - ", msg)
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
