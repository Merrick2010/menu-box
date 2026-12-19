@tool
@icon("res://addons/menu_box/icons/menu_scene_registration.svg")
class_name MenuSceneRegistration
extends Resource


##
## 场景式子菜单的登记信息。
##
## 把一个页面标识绑定到独立场景，并声明子菜单打开时父层如何暂停。[br]
## 可直接配置在 [MenuSceneHost] 的 [member MenuSceneHost.submenus] 中，
## 也可以在运行时交给宿主登记。
##


## 子菜单打开时父场景层的暂停方式。
enum ParentMode {
	FROZEN, ## 父层保持可见，但节点处理与输入完全停止。
	INPUT_ONLY, ## 父层保持可见并继续处理，只禁止输入。
}


## 通过菜单上下文打开子菜单时使用的页面标识。
@export var page_id: StringName = &""

## 子菜单的独立场景，根节点必须是 Control。
@export var scene: PackedScene = null

## 子菜单被打开时，下方父场景层的处理方式。
@export var parent_mode: ParentMode = ParentMode.FROZEN


## 创建一份运行时使用的子菜单登记信息。
static func create(
	p_page_id: StringName,
	p_scene: PackedScene,
	p_parent_mode: ParentMode = ParentMode.FROZEN,
) -> MenuSceneRegistration:
	var registration: MenuSceneRegistration = MenuSceneRegistration.new()
	registration.page_id = p_page_id
	registration.scene = p_scene
	registration.parent_mode = p_parent_mode
	return registration
