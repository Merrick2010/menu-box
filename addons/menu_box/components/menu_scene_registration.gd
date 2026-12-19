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
## [br][br]
## 本资源只保存声明，不会自行实例化场景、创建会话或向上下文登记页面。
## 这些工作由 [MenuSceneHost] 在成功接入时统一完成。
## 宿主接入时只检查页面标识与场景引用，场景结构要到首次打开时才校验：
## 根节点必须是 [Control]，场景内必须有且仅有一个标识匹配的 [MenuPage]。
## 返回后是否保留实例，由首次创建层时从该 [MenuPage] 取得的 [member MenuPage.reuse_session] 决定，
## 而不是由本资源决定。
##


## 子菜单打开时父场景层的暂停方式。
## 实际策略取自当前最上方场景页的登记项，统一应用于全部更低的活动场景层和基础层。
enum ParentMode {
	FROZEN, ## 下层可见。基础层与活动场景根设为 PROCESS_MODE_DISABLED，子节点可覆盖。
	INPUT_ONLY, ## 下层可见。宿主仅显示铺满自身的鼠标拦截层，不冻结节点或接管其它输入。
}


## 通过菜单上下文打开子菜单时使用的页面标识。
## 默认空标识。接入或运行时登记时要求非空且不与其他页面冲突，
## 并且必须等于首次实例化场景内唯一 [MenuPage] 的 [member MenuPage.page_id]。
## 已接入后直接修改本字段不会更新宿主已注册的工厂或映射。
@export var page_id: StringName = &""

## 子菜单的独立场景，根节点必须是 [Control]。
## 默认 null。加载时要求根为 [Control]，场景内（含根自身与全部后代）恰有一个
## [MenuPage]，且其 [member MenuPage.page_id] 与本登记的 [member page_id] 一致。[br]
## 场景只在没有空闲层可复用时实例化。上述结构在打开时校验，登记或接入时不会预先检查。
## 已接入后修改本字段不会替换已创建的实例。之后需要新建时会读取宿主所持登记对象的当前引用。
@export var scene: PackedScene = null

## 子菜单被打开时，下方父场景层的处理方式。
## 默认 FROZEN。仅当本页会话是共享栈顶且由宿主承载时生效，并统一作用于基础层及所有更低的
## 活动场景层，而不是只作用于直接父层。下层自身的登记不参与这一刻的策略选择。[br]
## 它不改变本页自身，也不接管不在基础层和宿主场景层内的节点。栈顶为普通页面或空栈时所有场景层
## 隐藏停用，本字段不参与。已登记后修改本字段不会立即重建层，但之后的同步会读取新值。
@export var parent_mode: ParentMode = ParentMode.FROZEN


## 创建一份运行时使用的子菜单登记信息。
## 只新建资源并写入给定字段，不检查空值、重复或场景结构，也不会自动交给宿主或上下文。
## [param p_page_id] 页面标识，原样写入。实际登记时要求非空且不与已有页面冲突。
## [param p_scene] 子菜单的打包场景，原样写入。实际登记要求非 null，结构在首次打开时校验。
## [param p_parent_mode] 本页成为最上方场景层时下方菜单的暂停策略，默认 FROZEN。
## 返回新的 [MenuSceneRegistration]。即使传入空标识或 null 场景也会保留，须由调用方或宿主拒绝。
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
