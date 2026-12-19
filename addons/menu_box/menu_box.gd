@tool
@icon("res://addons/menu_box/icons/menu_box.svg")
extends EditorPlugin


##
## MenuBox 的编辑器插件入口，仅提供启用与停用的空生命周期回调。
##


## 插件进入编辑器时调用。当前不创建节点、连接信号或全局状态。
func _enter_tree() -> void:
	pass


## 插件离开编辑器时调用。当前不释放资源或清理项目设置。
func _exit_tree() -> void:
	pass


## 项目启用插件时调用。当前不改写场景或项目中的菜单配置。
func _enable_plugin() -> void:
	pass


## 项目停用插件时调用。当前保留场景与项目中的菜单配置。
func _disable_plugin() -> void:
	pass
