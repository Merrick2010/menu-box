extends SceneTree


##
## 菜单框架无头测试运行器。
##
## 使用以下命令运行：godot --headless --path . --script res://tests/run_tests.gd[br]
## 自动发现 tests/cases 目录下 test_ 开头的脚本及其 test_ 开头的方法。
##


## 测试用例所在目录。
const TEST_DIRECTORY: String = "res://tests/cases"


func _initialize() -> void:
	_run_after_tree_enters.call_deferred()


## 等待根窗口进入场景树后再运行，使真实场景的 _ready 与节点装配能够同步完成。
func _run_after_tree_enters() -> void:
	await process_frame
	var exit_code: int = await _run_all_tests()
	quit(exit_code)


## 发现并顺序运行全部测试，等待异步用例完成并返回进程退出码。
func _run_all_tests() -> int:
	var total_checks: int = 0
	var total_tests: int = 0
	var failure_count: int = 0
	var directory: DirAccess = DirAccess.open(TEST_DIRECTORY)
	if directory == null:
		printerr("无法打开测试目录：%s" % TEST_DIRECTORY)
		return 1
	var file_names: Array[String] = []
	for file_name: String in directory.get_files():
		if file_name.begins_with("test_") and file_name.ends_with(".gd"):
			file_names.append(file_name)
	file_names.sort()
	for file_name: String in file_names:
		var script: Script = load(TEST_DIRECTORY.path_join(file_name)) as Script
		if script == null:
			printerr("无法加载测试脚本：%s" % file_name)
			failure_count += 1
			continue
		var test_methods: Array[String] = _get_test_methods(script)
		if test_methods.is_empty():
			continue
		print("▶ %s" % file_name)
		for method_name: String in test_methods:
			var instance: Variant = script.new()
			if not (instance is MenuTestCase):
				printerr("脚本不是 MenuTestCase：%s" % file_name)
				failure_count += 1
				continue
			var test_case: MenuTestCase = instance as MenuTestCase
			await test_case.call(method_name)
			total_tests += 1
			total_checks += test_case.checks
			if test_case.failures.is_empty():
				print("  ✓ %s" % method_name)
			else:
				for failure: String in test_case.failures:
					printerr("  ✗ %s：%s" % [method_name, failure])
				failure_count += test_case.failures.size()
	print("测试完成：%d 个用例，%d 个断言，%d 个失败。" % [total_tests, total_checks, failure_count])
	if failure_count > 0:
		return 1
	return 0


## 返回脚本中按名称排序的测试方法。
func _get_test_methods(script: Script) -> Array[String]:
	var method_names: Array[String] = []
	for method: Dictionary[String, Variant] in script.get_script_method_list():
		var method_name: StringName = method["name"]
		if String(method_name).begins_with("test_"):
			method_names.append(String(method_name))
	method_names.sort()
	return method_names
