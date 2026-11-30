extends SceneTree
## Runs every test_*.gd in this folder:
##   godot --headless --path godot -s tests/run.gd
## A test is a function named test_* that ends with `return true`, so one that
## stops on an error counts as failed.


func _initialize() -> void:
	_run()


func _run() -> void:
	# Nodes added to the tree are only made ready once it is running.
	await process_frame
	var ran := 0
	var failed := 0
	for file in DirAccess.get_files_at("res://tests"):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			printerr("FAIL %s does not load" % file)
			failed += 1
			continue
		var suite: Object = script.new()
		suite.set("tree", self)
		for method in suite.get_method_list():
			var test: String = method.name
			if not test.begins_with("test_"):
				continue
			suite.failures.clear()
			var finished: Variant = await suite.call(test)
			ran += 1
			if finished != true:
				suite.failures.append("stopped before its end")
			if not suite.failures.is_empty():
				failed += 1
				printerr("FAIL %s %s" % [file, test])
				for failure in suite.failures:
					printerr("     " + failure)
	print("%d tests, %d failed" % [ran, failed])
	quit(1 if failed > 0 or ran == 0 else 0)
