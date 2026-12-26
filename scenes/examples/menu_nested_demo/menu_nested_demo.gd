extends MenuShowcaseBase


##
## 多级嵌套与暂停策略演示。
##
## 外壳、标题、提示和嵌入实例全部在 [code]menu_nested_demo.tscn[/code] 中声明。
## 内嵌的是原样保留的菜单场景栈示例：本脚本只绑定节点、按宿主缩放，
## 以及在栈根取消（Esc）时返回总入口。
##


## 嵌入场景的设计分辨率（与项目窗口一致）。
const EMBEDDED_DESIGN_SIZE: Vector2 = Vector2(1152.0, 648.0)


## 防止根层取消连续触发多次场景切换。
var _leaving: bool = false


## 承载嵌入场景并按可用空间缩放的宿主。
@onready var _embedded_host: Control = $NestedMargin/NestedColumn/StackDemoHost

## 场景中静态实例化的完整场景栈示例。
@onready var _embedded: Control = $NestedMargin/NestedColumn/StackDemoHost/MenuSceneStackTest

## 嵌入场景里的输入路由器（场景内同一节点）。
@onready var _embedded_router: MenuInputRouter = (
	$NestedMargin/NestedColumn/StackDemoHost/MenuSceneStackTest/MenuInputRouter
)

## 嵌入场景里的菜单控制器（场景内同一节点）。
@onready var _embedded_controller: MenuController = (
	$NestedMargin/NestedColumn/StackDemoHost/MenuSceneStackTest/MenuController
)


func _ready() -> void:
	back_button = $NestedMargin/NestedColumn/NestedHeader/BackToHubButton
	page_title_label = $NestedMargin/NestedColumn/NestedHeader/TitleBox/PageTitle
	back_button.pressed.connect(_return_to_hub)
	# 工程现有 cancel 动作绑定的是 X / Shift；这里仅在本次嵌入中补上 Esc，
	# 让嵌入路由器先逐级取消，根层再由下方 intent 回调交回总入口。
	_embedded_router.cancel_key = KEY_ESCAPE
	_embedded_host.resized.connect(_layout_embedded)
	_embedded_router.intent_generated.connect(_on_embedded_intent)
	_layout_embedded.call_deferred()


## 按宿主当前尺寸等比缩放嵌入场景并居中摆放，宿主尚未布局时等待 resized。
func _layout_embedded() -> void:
	if _embedded_host == null or _embedded == null:
		return
	var available: Vector2 = _embedded_host.size
	if available.x < 2.0 or available.y < 2.0:
		return
	var factor: float = minf(
		available.x / EMBEDDED_DESIGN_SIZE.x,
		available.y / EMBEDDED_DESIGN_SIZE.y,
	)
	_embedded.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_embedded.size = EMBEDDED_DESIGN_SIZE
	_embedded.scale = Vector2(factor, factor)
	_embedded.position = (available - EMBEDDED_DESIGN_SIZE * factor) * 0.5


## 根层取消（Esc）时离开本演示，子层取消仍由嵌入栈逐级弹出。
func _on_embedded_intent(p_intent: MenuIntent) -> void:
	if p_intent == null or p_intent.kind != MenuIntent.Kind.CANCEL or _leaving:
		return
	if _embedded_controller == null or _embedded_controller.stack == null:
		return
	if _embedded_controller.stack.get_depth() <= 1:
		_leaving = true
		_return_to_hub.call_deferred()


## 离开本演示的 Esc 由嵌入路由器的取消意图衔接处理，基类不重复捕获。
func _is_escape_handled() -> bool:
	return false
