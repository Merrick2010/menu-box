@tool
@icon("res://addons/menu_box/icons/menu_box.svg")
extends EditorPlugin


##
## MenuBox 的编辑器插件入口。
##
## 菜单组件以脚本类或场景节点的形式使用，不依赖 autoload 或全局输入映射。[br]
## 启用插件即可让编辑器发现随插件提供的菜单类，停用插件不会删除项目中的菜单配置。
##


## 插件进入编辑器时保持无状态，菜单类由编辑器自动注册。
func _enter_tree() -> void:
	pass


## 插件离开编辑器时不保留任何全局资源。
func _exit_tree() -> void:
	pass


## 项目启用插件时保留现有菜单配置。
func _enable_plugin() -> void:
	pass


## 项目停用插件时保留现有菜单配置。
func _disable_plugin() -> void:
	pass
