@tool
@icon("res://addons/menu_box/icons/menu_scene_registration.svg")
class_name MenuSceneRegistration
extends Resource


##
## 场景式子菜单的登记资源。
##
## 声明页面标识、实例来源、父层暂停方式与显示方式，由 [MenuSceneHost] 管理实例。[br]
## [member scene]、[member instance]、[member factory] 三选一，分别表示打包场景、固定节点与工厂。
##


## 子菜单打开时父场景层的暂停方式。
## 实际策略取自当前最上方场景页的登记项，统一应用于全部更低的普通活动场景层和基础层。
enum ParentMode {
	FROZEN, ## 下层可见。基础层与活动场景根设为 PROCESS_MODE_DISABLED，子节点可覆盖。
	INPUT_ONLY, ## 下层可见。宿主仅显示铺满自身的鼠标拦截层，不冻结节点或接管其它输入。
}

## 子菜单层未获得焦点时的显示方式。
enum DisplayMode {
	POPUP, ## 仅在页面位于会话栈时显示。弹出后隐藏，按页面复用设置保留或释放实例。
	PERSISTENT, ## 始终显示。未获得焦点或离开会话栈时保留预览并冻结整层，直到注销或清理。
}


@export_group("Registration")
## 通过菜单上下文打开子菜单时使用的页面标识。
## 接入或运行时登记时要求非空且不与其他页面冲突，
## 并且必须等于首次实例化节点内唯一 [MenuPage] 的 [member MenuPage.page_id]。
@export var page_id: StringName = &""

## 子菜单的独立打包场景，根节点必须是 [Control]。
## 与 [member instance]、[member factory] 同时只使用一个来源，优先级为工厂、节点、场景。[br]
## 场景只在没有空闲层可复用时实例化，结构在打开时校验。
@export var scene: PackedScene = null

@export_group("Layering")
## 子菜单被打开时，下方父场景层的处理方式。
## 仅当本页会话是共享栈顶且由宿主承载时生效，并统一作用于基础层及所有更低的
## 普通活动场景层。常驻层未获焦点时始终冻结，不受本字段影响。
@export var parent_mode: ParentMode = ParentMode.FROZEN

## 页面不在会话栈时的显示方式。
## 离栈后隐藏。PERSISTENT 层在接入时即建立预览，离栈后保持可见、冻结且不接收输入。[br]
## 已登记后修改本字段会在下一次同步生效。常驻层始终保留实例与会话，不受页面复用设置影响。
@export var display_mode: DisplayMode = DisplayMode.POPUP


## 已实例化或预放在场景树中的固定节点，仅由 [method create_from_node] 写入。
## 宿主借用该节点而不释放，归还时恢复原父节点、顺序、可见性与处理模式。
var instance: Control = null

## 创建子菜单节点的工厂，仅由 [method create_from_factory] 写入。
## 每次调用须返回新的、未加入场景树的 [Control]，其所有权交给宿主。
var factory: Callable = Callable()


## 创建一份使用打包场景的登记信息。
## [param p_page_id] 是页面标识。[param p_scene] 是子菜单打包场景。
## [param p_parent_mode] 是子菜单获得焦点时下方菜单的暂停方式。
## [param p_display_mode] 是页面离栈时的显示方式。
## 返回新的登记资源，不检查空值或结构，也不自动交给宿主。
static func create(
	p_page_id: StringName,
	p_scene: PackedScene,
	p_parent_mode: ParentMode = ParentMode.FROZEN,
	p_display_mode: DisplayMode = DisplayMode.POPUP,
) -> MenuSceneRegistration:
	var registration: MenuSceneRegistration = MenuSceneRegistration.new()
	registration.page_id = p_page_id
	registration.scene = p_scene
	registration.parent_mode = p_parent_mode
	registration.display_mode = p_display_mode
	return registration


## 创建一份借用固定节点树的登记信息。
## [param p_page_id] 是页面标识。[param p_instance] 是已有或预放在宿主中的菜单根节点。
## [param p_parent_mode] 是下方菜单的暂停方式。[param p_display_mode] 是页面离栈时的显示方式。
## 返回新的登记资源，不检查节点结构或重复引用。
static func create_from_node(
	p_page_id: StringName,
	p_instance: Control,
	p_parent_mode: ParentMode = ParentMode.FROZEN,
	p_display_mode: DisplayMode = DisplayMode.POPUP,
) -> MenuSceneRegistration:
	var registration: MenuSceneRegistration = MenuSceneRegistration.new()
	registration.page_id = p_page_id
	registration.instance = p_instance
	registration.parent_mode = p_parent_mode
	registration.display_mode = p_display_mode
	return registration


## 创建一份由工厂产生节点的登记信息。
## [param p_page_id] 是页面标识。[param p_factory] 是无参工厂，每次成功调用返回新的 Control。
## [param p_parent_mode] 是下方菜单的暂停方式。[param p_display_mode] 是页面离栈时的显示方式。
## 返回新的登记资源，不验证工厂，也不立即调用它。
static func create_from_factory(
	p_page_id: StringName,
	p_factory: Callable,
	p_parent_mode: ParentMode = ParentMode.FROZEN,
	p_display_mode: DisplayMode = DisplayMode.POPUP,
) -> MenuSceneRegistration:
	var registration: MenuSceneRegistration = MenuSceneRegistration.new()
	registration.page_id = p_page_id
	registration.factory = p_factory
	registration.parent_mode = p_parent_mode
	registration.display_mode = p_display_mode
	return registration
