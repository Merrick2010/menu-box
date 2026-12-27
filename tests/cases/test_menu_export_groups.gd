extends MenuTestCase


##
## Inspector 导出分组约定回归测试。
##
## 所有含导出属性的节点与资源脚本都必须为导出项提供英文 Title Case 分组。[br]
## 已有合理的分组保留，不要求固定组数，但新属性不能落在无分组的顶层。
##


## 递归收集 [param p_directory] 下全部 GDScript 文件。
func _collect_scripts(p_directory: String, p_result: Array[String]) -> void:
	var directory: DirAccess = DirAccess.open(p_directory)
	if directory == null:
		expect_true(false, "无法打开插件目录：%s" % p_directory)
		return
	for file_name: String in directory.get_files():
		if file_name.ends_with(".gd"):
			p_result.append(p_directory.path_join(file_name))
	for child_name: String in directory.get_directories():
		_collect_scripts(p_directory.path_join(child_name), p_result)


## 检查所有带导出项的节点与资源都落在英文 Title Case 的语义分组中。
func test_all_exported_properties_have_valid_semantic_groups() -> void:
	var scripts: Array[String] = []
	_collect_scripts("res://addons/menu_box", scripts)
	scripts.sort()
	var group_pattern: RegEx = RegEx.new()
	expect_eq(group_pattern.compile("^[A-Z][a-z]*(?: [A-Z][a-z]*)*$"), OK, "分组名规则可用")
	var classes_with_exports: int = 0
	var exported_count: int = 0
	var group_names: Dictionary[String, bool] = {}
	for path: String in scripts:
		var text: String = FileAccess.get_file_as_string(path)
		var current_group: String = ""
		var file_exports: int = 0
		for raw_line: String in text.split("\n"):
			var line: String = raw_line.strip_edges()
			if line.begins_with("@export_group("):
				current_group = line.get_slice("\"", 1)
				group_names[current_group] = true
				expect_not_null(
					group_pattern.search(current_group), "%s 的导出分组应使用英文 Title Case：%s" % [path, current_group],
				)
			elif line.begins_with("@export"):
				file_exports += 1
				exported_count += 1
				expect_false(current_group.is_empty(), "%s 的导出属性缺少分组：%s" % [path, line])
		if file_exports > 0:
			classes_with_exports += 1
	expect_eq(classes_with_exports, 23, "23 个含导出属性的节点与资源脚本全部受检")
	expect_true(exported_count > 150, "覆盖全部导出属性而不是仅抽查组名")
	expect_true(group_names.has("Focus Marker"), "焦点标记等外观分组保持可读")
	expect_true(group_names.has("Size Limits"), "尺寸限制使用职责明确的分组")
