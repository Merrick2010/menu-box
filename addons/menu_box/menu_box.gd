@tool
@icon("res://addons/menu_box/icons/menu_box.svg")
extends EditorPlugin


##
## MenuBox 的编辑器插件入口。
##
## 启用时向项目安装新建脚本模板。[br]
## 停用后保留已安装的模板。
##


## 插件内置的新建脚本模板源目录。
const TEMPLATE_SOURCE_ROOT: String = "res://addons/menu_box/templates"

## 使用方项目接收新建脚本模板的目录。
const TEMPLATE_DESTINATION_ROOT: String = "res://script_templates"

## 相对模板根目录的源文件路径，目录名须与继承的基类名一致。
const TEMPLATE_FILES: Array[String] = [
	"MenuEntryView/menu_entry_view.gd",
	"NavigationPolicy/navigation_policy.gd",
]


## 把指定源目录的缺失模板补到目标目录，已有文件一律跳过，不覆盖或删除。[br]
## [param p_source_root] 模板源根目录，默认 [constant TEMPLATE_SOURCE_ROOT]。[br]
## [param p_destination_root] 目标根目录，默认 [constant TEMPLATE_DESTINATION_ROOT]。[br]
## 全部模板已存在或复制成功时返回 [code]true[/code]。[br]
## 读取源文件、建目录或写入失败时
## 发出警告并返回 [code]false[/code]，已经完成的复制不会回滚。
static func install_script_templates(
	p_source_root: String = TEMPLATE_SOURCE_ROOT,
	p_destination_root: String = TEMPLATE_DESTINATION_ROOT,
) -> bool:
	var source_root: String = _globalize_path(p_source_root)
	var destination_root: String = _globalize_path(p_destination_root)
	var is_complete: bool = true
	for relative_path: String in TEMPLATE_FILES:
		var source_path: String = source_root.path_join(relative_path)
		var destination_path: String = destination_root.path_join(relative_path)
		if FileAccess.file_exists(destination_path):
			continue
		var source_file: FileAccess = FileAccess.open(source_path, FileAccess.READ)
		if source_file == null:
			push_warning("MenuBox 无法读取脚本模板：%s" % source_path)
			is_complete = false
			continue
		var contents: PackedByteArray = source_file.get_buffer(source_file.get_length())
		source_file.close()
		var directory_error: Error = DirAccess.make_dir_recursive_absolute(
			destination_path.get_base_dir()
		)
		if directory_error != OK:
			push_warning("MenuBox 无法创建模板目录：%s" % destination_path.get_base_dir())
			is_complete = false
			continue
		var destination_file: FileAccess = FileAccess.open(destination_path, FileAccess.WRITE)
		if destination_file == null:
			push_warning("MenuBox 无法写入脚本模板：%s" % destination_path)
			is_complete = false
			continue
		destination_file.store_buffer(contents)
		destination_file.close()
	return is_complete


## 把 Godot 虚拟路径转成文件系统路径，普通路径保持不变。
static func _globalize_path(p_path: String) -> String:
	if p_path.begins_with("res://") or p_path.begins_with("user://"):
		return ProjectSettings.globalize_path(p_path)
	return p_path


## 插件进入编辑器时调用。[br]
## 补装消费项目中缺失的模板。
func _enter_tree() -> void:
	install_script_templates()


## 插件离开编辑器时调用。[br]
## 不删除消费项目中已安装的模板。
func _exit_tree() -> void:
	pass


## 项目启用插件时调用。[br]
## 补装缺失的模板，不覆盖已有文件。
func _enable_plugin() -> void:
	install_script_templates()


## 项目停用插件时调用。[br]
## 保留模板，便于项目继续使用或自行修改。
func _disable_plugin() -> void:
	pass
