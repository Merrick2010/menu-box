extends MenuTestCase


##
## 菜单新建脚本模板的安装、保留与可解析性测试。
##


## 编辑器插件脚本，用于直接调用模板安装入口。
const PLUGIN_SCRIPT: GDScript = preload("res://addons/menu_box/menu_box.gd")

## 条目视图模板相对模板根目录的路径。
const ENTRY_VIEW_FILE: String = "MenuEntryView/menu_entry_view.gd"

## 导航策略模板相对模板根目录的路径。
const NAVIGATION_POLICY_FILE: String = "NavigationPolicy/navigation_policy.gd"

## 测试专用临时目录，位于项目外的用户数据目录。
const TEST_ROOT: String = "user://menu_box_script_template_tests"


## 返回模板源文件应读取的 res:// 路径。
func _get_source_path(p_relative_path: String) -> String:
	return String(PLUGIN_SCRIPT.TEMPLATE_SOURCE_ROOT).path_join(p_relative_path)


## 返回随项目提交、供本项目新建脚本对话框读取的模板路径。
func _get_project_template_path(p_relative_path: String) -> String:
	return String(PLUGIN_SCRIPT.TEMPLATE_DESTINATION_ROOT).path_join(p_relative_path)


## 递归删除测试专用的目录树。[br]
## 目录不存在时直接返回。
func _remove_tree(p_path: String) -> void:
	var directory: DirAccess = DirAccess.open(p_path)
	if directory == null:
		return
	directory.include_hidden = true
	directory.include_navigational = true
	directory.list_dir_begin()
	var entry_name: String = directory.get_next()
	while not entry_name.is_empty():
		if entry_name != "." and entry_name != "..":
			var entry_path: String = p_path.path_join(entry_name)
			if directory.current_is_dir():
				_remove_tree(entry_path)
			else:
				DirAccess.remove_absolute(entry_path)
		entry_name = directory.get_next()
	directory.list_dir_end()
	DirAccess.remove_absolute(p_path)


## 递归创建父目录并写入文本，成功返回 true。
func _write_text(p_path: String, p_text: String) -> bool:
	var parent: String = p_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent):
		var directory_error: Error = DirAccess.make_dir_recursive_absolute(parent)
		if directory_error != OK:
			return false
	var file: FileAccess = FileAccess.open(p_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(p_text)
	file.close()
	return true


## 读取文本文件，无法打开时返回空字符串。
func _read_text(p_path: String) -> String:
	var file: FileAccess = FileAccess.open(p_path, FileAccess.READ)
	if file == null:
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


## 模板源码随插件分发，本项目也保留安装副本，便于直接新建脚本。
func test_templates_ship_with_plugin_and_project() -> void:
	var files: Array[String] = [
		ENTRY_VIEW_FILE,
		NAVIGATION_POLICY_FILE,
	]
	expect_eq(PLUGIN_SCRIPT.TEMPLATE_FILES.size(), files.size(), "插件登记两份模板源文件")
	for relative_path: String in files:
		var source_path: String = _get_source_path(relative_path)
		var project_path: String = _get_project_template_path(relative_path)
		expect_true(FileAccess.file_exists(source_path), "插件包含模板源码：%s" % relative_path)
		expect_true(FileAccess.file_exists(project_path), "项目已安装模板：%s" % relative_path)
		expect_eq(
			_read_text(project_path),
			_read_text(source_path),
			"项目模板与插件源码一致：%s" % relative_path,
		)


## 空目录首次安装时创建两个基类的目录并逐字节复制模板。
func test_install_copies_both_templates_to_empty_destination() -> void:
	var destination_root: String = TEST_ROOT.path_join("fresh")
	_remove_tree(destination_root)
	var installed: bool = PLUGIN_SCRIPT.install_script_templates(
		PLUGIN_SCRIPT.TEMPLATE_SOURCE_ROOT,
		destination_root,
	)
	expect_true(installed, "空目标目录可以完整安装模板")
	for relative_path: String in PLUGIN_SCRIPT.TEMPLATE_FILES:
		var destination_path: String = destination_root.path_join(relative_path)
		expect_true(FileAccess.file_exists(destination_path), "安装后模板存在：%s" % relative_path)
		expect_eq(
			FileAccess.get_file_as_bytes(destination_path),
			FileAccess.get_file_as_bytes(_get_source_path(relative_path)),
			"安装后的模板内容与源码一致：%s" % relative_path,
		)
	_remove_tree(destination_root)


## 已有文件保持用户内容，只补缺少的模板，重复安装仍然不改动。
func test_install_keeps_existing_files_and_fills_only_missing() -> void:
	var destination_root: String = TEST_ROOT.path_join("preserve")
	_remove_tree(destination_root)
	var customized_path: String = destination_root.path_join(ENTRY_VIEW_FILE)
	var note_path: String = destination_root.path_join("MenuEntryView/notes.gd")
	var custom_text: String = "# 用户修改过的条目视图模板\n"
	var note_text: String = "# 与安装无关的项目脚本\n"
	expect_true(_write_text(customized_path, custom_text), "可以预置用户修改的模板")
	expect_true(_write_text(note_path, note_text), "可以预置模板目录中的其他文件")
	var first_result: bool = PLUGIN_SCRIPT.install_script_templates(
		PLUGIN_SCRIPT.TEMPLATE_SOURCE_ROOT,
		destination_root,
	)
	expect_true(first_result, "已有文件时仍补全缺少的模板")
	expect_eq(_read_text(customized_path), custom_text, "已有条目视图模板不被覆盖")
	expect_eq(_read_text(note_path), note_text, "已有其他文件不被改动")
	var policy_path: String = destination_root.path_join(NAVIGATION_POLICY_FILE)
	expect_eq(
		_read_text(policy_path),
		_read_text(_get_source_path(NAVIGATION_POLICY_FILE)),
		"缺少的导航策略模板被安装",
	)
	var second_result: bool = PLUGIN_SCRIPT.install_script_templates(
		PLUGIN_SCRIPT.TEMPLATE_SOURCE_ROOT,
		destination_root,
	)
	expect_true(second_result, "模板齐全时重复安装返回成功")
	expect_eq(_read_text(customized_path), custom_text, "重复安装仍不覆盖用户内容")
	expect_eq(_read_text(note_path), note_text, "重复安装不删除无关文件")
	_remove_tree(destination_root)


## 源模板缺失时返回失败并保留已复制的文件，不把不完整安装报成成功。
func test_install_reports_partial_failure_without_overwriting() -> void:
	var case_root: String = TEST_ROOT.path_join("partial")
	var source_root: String = case_root.path_join("source")
	var destination_root: String = case_root.path_join("destination")
	_remove_tree(case_root)
	var source_text: String = _read_text(_get_source_path(ENTRY_VIEW_FILE))
	expect_true(
		_write_text(source_root.path_join(ENTRY_VIEW_FILE), source_text),
		"可以构造只缺第二份模板的源目录",
	)
	var installed: bool = PLUGIN_SCRIPT.install_script_templates(source_root, destination_root)
	expect_false(installed, "任一模板无法读取时安装返回 false")
	expect_true(
		FileAccess.file_exists(destination_root.path_join(ENTRY_VIEW_FILE)),
		"失败前已经复制的模板保留",
	)
	expect_false(
		FileAccess.file_exists(destination_root.path_join(NAVIGATION_POLICY_FILE)),
		"缺失的源模板不会生成目标文件",
	)
	_remove_tree(case_root)


## 插件入口继承 EditorPlugin，并提供启用、停用和进出编辑器的生命周期回调。
func test_plugin_entry_exposes_editor_lifecycle_hooks() -> void:
	expect_eq(PLUGIN_SCRIPT.get_instance_base_type(), &"EditorPlugin", "入口继承编辑器插件基类")
	var methods: Array[Variant] = []
	methods.assign(PLUGIN_SCRIPT.get_script_method_list())
	var method_names: Array[StringName] = []
	for method_value: Variant in methods:
		var method: Dictionary[String, Variant] = {}
		method.assign(method_value as Dictionary)
		method_names.append(method["name"])
	for expected: StringName in [
		&"_enable_plugin",
		&"_disable_plugin",
		&"_enter_tree",
		&"_exit_tree",
		&"install_script_templates",
	]:
		expect_true(method_names.has(expected), "入口提供所需方法：%s" % expected)
	for relative_path: String in PLUGIN_SCRIPT.TEMPLATE_FILES:
		expect_true(
			FileAccess.file_exists(_get_project_template_path(relative_path)),
			"插件启用前项目已可使用模板：%s" % relative_path,
		)


## 条目视图模板以空覆写编译，保留元数据且不含难清理的示例类名。
func test_entry_view_template_is_empty_override_skeleton() -> void:
	var relative_path: String = ENTRY_VIEW_FILE
	var text: String = _read_text(_get_project_template_path(relative_path))
	expect_true(text.begins_with("# meta-name:"), "条目视图模板声明显示名称")
	expect_true(text.contains("# meta-description:"), "条目视图模板声明说明")
	expect_true(text.contains("@tool\nextends MenuEntryView\n"), "条目视图模板继承正确基类")
	expect_true(
		text.contains("func _render_entry_view(p_view_state: MenuEntryViewState) -> void:\n\tpass\n"),
		"条目视图模板提供空绘制覆写",
	)
	expect_false(text.contains("class_name "), "模板不保留需要替换的 class_name 占位符")
	var script: GDScript = load(_get_project_template_path(relative_path)) as GDScript
	expect_not_null(script, "条目视图模板可以解析")
	if script == null:
		return
	expect_true(script.is_tool(), "条目视图模板启用了编辑器预览")
	expect_true(script.can_instantiate(), "条目视图模板可以直接实例化")
	var instance: Variant = script.new()
	expect_true(instance is MenuEntryView, "条目视图模板实例可赋给 MenuEntryView")
	if instance is MenuEntryView:
		var view: MenuEntryView = instance as MenuEntryView
		view.apply_state(MenuEntryState.new(&"probe", &"button", null))
		expect_true(view.is_inside_tree() == false, "空示例可在节点树外安全调用")
		view.free()


## 导航策略模板可以直接编译，初始实现返回 null 表示暂无候选。
func test_navigation_policy_template_is_empty_override_skeleton() -> void:
	var relative_path: String = NAVIGATION_POLICY_FILE
	var text: String = _read_text(_get_project_template_path(relative_path))
	expect_true(text.begins_with("# meta-name:"), "导航策略模板声明显示名称")
	expect_true(text.contains("# meta-description:"), "导航策略模板声明说明")
	expect_true(text.contains("@tool\nextends NavigationPolicy\n"), "导航策略模板继承正确基类")
	expect_true(text.contains(") -> MenuEntryState:\n\treturn null\n"), "导航策略模板提供初始候选实现")
	expect_false(text.contains("class_name "), "导航策略模板不保留 class_name 占位符")
	var script: GDScript = load(_get_project_template_path(relative_path)) as GDScript
	expect_not_null(script, "导航策略模板可以解析")
	if script == null:
		return
	expect_true(script.is_tool(), "导航策略模板可在编辑器中加载")
	var instance: Variant = script.new()
	expect_true(instance is NavigationPolicy, "导航策略模板实例可赋给 NavigationPolicy")
	if instance is NavigationPolicy:
		var policy: NavigationPolicy = instance as NavigationPolicy
		var entry: MenuEntryState = MenuEntryState.new(&"probe", &"button", null)
		var state: MenuState = MenuState.new(&"template_probe", [entry])
		expect_null(policy.find_candidate(state, entry, Vector2i.RIGHT), "空策略不提供候选")
