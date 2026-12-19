@tool
@icon("res://addons/menu_box/icons/menu_box.svg")
extends EditorPlugin


##
## MenuBox 的编辑器插件入口脚本。
##
## 该脚本只提供 [EditorPlugin] 的生命周期回调，让项目在编辑器中启用或停用插件。[br]
## 菜单组件以脚本类或场景节点使用，不依赖 autoload 或全局输入映射。[br]
## 本入口不创建全局单例、不注册输入映射，也不保存菜单配置。[br]
## 各回调当前均为空实现，启用或停用插件不会删除场景和项目中的菜单设置。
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
