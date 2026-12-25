extends MenuShowcaseBase


##
## 多级嵌套与暂停策略演示。
##
## 原样嵌入已有的 menu_scene_stack_test 场景：它自带 MenuSceneHost、共享 MenuStack、[br]
## 设置 / 档案 / 高级三个子场景与全部动作，本演示不改动其脚本，只提供统一标题外壳、[br]
## 缩放适配与“根层 Esc 返回总入口”的衔接。
##


## 被嵌入的现有场景栈示例路径。
const EMBEDDED_SCENE_PATH: String = (
	"res://scenes/examples/menu_scene_stack_test/"
	+ "menu_scene_stack_test.tscn"
)

## 嵌入场景的设计分辨率（与项目窗口一致）。
const EMBEDDED_DESIGN_SIZE: Vector2 = Vector2(1152.0, 648.0)


## 嵌入场景的实例，用于缩放适配与输入衔接。
var _embedded: Control = null

## 承载嵌入场景并按可用空间缩放的容器。
var _embedded_host: Control = null

## 防止根层取消连续触发多次场景切换。
var _leaving: bool = false

## 嵌入场景里的共享控制器（与场景内 MenuController 是同一节点）。
var _embedded_controller: MenuController = null

## 嵌入场景里的输入路由器（与场景内 MenuInputRouter 是同一节点）。
var _embedded_router: MenuInputRouter = null


## 以紧凑页眉包住完整嵌入示例，把主要面积留给真实的三层场景栈。
func _build_page() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "NestedMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var column: VBoxContainer = make_vbox(8)
	margin.add_child(column)
	var header: HBoxContainer = make_hbox(14)
	header.name = "NestedHeader"
	column.add_child(header)
	var title_box: VBoxContainer = make_vbox(0)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)
	title_box.add_child(make_label("05 / 06 · 多级嵌套与暂停策略 · NESTED LAYERS", 16, COLOR_MUTED))
	page_title_label = make_label("多级嵌套与暂停策略", 29, COLOR_ACCENT, true)
	page_title_label.name = "PageTitle"
	title_box.add_child(page_title_label)
	var hint: Label = make_label(
		"进入「设置」修改主音量或开关后确认返回；也可从「档案」→「高级选项」体验三层嵌套。"
		+ " 根层按 Esc 返回总入口；子层按 Esc 逐级返回。",
		15,
		COLOR_TEXT,
		true,
	)
	hint.name = "NestedOperationHint"
	title_box.add_child(hint)
	back_button = make_button("返回总入口  Esc", false)
	back_button.name = "BackToHubButton"
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(_return_to_hub)
	header.add_child(back_button)
	_embedded_host = Control.new()
	_embedded_host.name = "StackDemoHost"
	_embedded_host.clip_contents = true
	_embedded_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_embedded_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_embedded_host.custom_minimum_size = Vector2(0.0, 100.0)
	_embedded_host.resized.connect(_layout_embedded)
	column.add_child(_embedded_host)
	var legend: Label = make_label(
		"暂停与可见性：子页打开时默认 FROZEN，下层会话保留状态但不再处理输入；离栈的 POPUP 页面隐藏，"
		+ "空闲时可按页面规则复用（「再次打开设置」）。返回值：右栏「最近返回结果」显示确认或取消携带的完整数据。",
		15,
		COLOR_WARN,
		true,
	)
	legend.name = "NestedStrategyLegend"
	column.add_child(legend)
	_embedded = _instantiate_embedded()
	if _embedded == null:
		push_error("无法加载嵌套场景栈示例：%s" % EMBEDDED_SCENE_PATH)
		return
	_embedded.name = "MenuSceneStackTest"
	_embedded_host.add_child(_embedded)
	_embedded.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_embedded_router = _embedded.get_node_or_null("MenuInputRouter") as MenuInputRouter
	_embedded_controller = _embedded.get_node_or_null("MenuController") as MenuController
	if _embedded_router != null:
		_embedded_router.intent_generated.connect(_on_embedded_intent)
	_layout_embedded.call_deferred()


## 加载被嵌入的示例场景并返回其实例，失败时为 null。
func _instantiate_embedded() -> Control:
	var packed: PackedScene = load(EMBEDDED_SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var instance: Node = packed.instantiate()
	if instance is Control:
		return instance as Control
	if instance != null:
		instance.free()
	return null


## 按宿主当前尺寸等比缩放嵌入场景，居中摆放，宿主尚未布局时延后或等待 resized。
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


## 根层取消（Esc）时离开本演示，子层取消仍由嵌入示例自己的栈逐级弹出。[br]
## 取消动作与 Esc 的绑定由嵌入示例的 MenuInputRouter 完成，因此只看意图，不抢原生按键。
func _on_embedded_intent(p_intent: MenuIntent) -> void:
	if p_intent == null or p_intent.kind != MenuIntent.Kind.CANCEL or _leaving:
		return
	if _embedded_controller == null or _embedded_controller.stack == null:
		return
	if _embedded_controller.stack.get_depth() <= 1:
		_leaving = true
		_return_to_hub.call_deferred()


## 离开本演示的 Esc 由上面的取消意图衔接处理，基类不再重复捕获。
func _is_escape_handled() -> bool:
	return false
