extends MenuShowcaseBase


##
## 导航与翻页策略演示。
##
## 同一组 12 个条目在八个标签下切换真实导航策略：按键独占分页、居中滚动、二维分页、[br]
## 二维滚动、线性、网格、实际布局与空间导航，右侧实时显示窗口、焦点与越界按键结果。[br]
## 界面、菜单条目、皮肤与策略预设全部在场景树中声明，脚本只绑定节点并驱动交互逻辑。[br]
##


## 本演示的页面标识。
const PAGE_ID: StringName = &"navigation_demo"

## 条目总数。
const ITEM_COUNT: int = 12

## 按键独占分页策略标识。
const MODE_PAGED: StringName = &"paged"

## 居中滚动策略标识。
const MODE_SCROLLING: StringName = &"scrolling"

## 线性导航策略标识。
const MODE_LINEAR: StringName = &"linear"

## 网格导航策略标识。
const MODE_GRID: StringName = &"grid"

## 实际布局导航策略标识。
const MODE_LAYOUT: StringName = &"layout"

## 空间导航策略标识。
const MODE_SPATIAL: StringName = &"spatial"

## 二维区块翻页模式标识。
const MODE_PAGED_GRID: StringName = &"paged_grid"

## 二维居中滚动模式标识。
const MODE_SCROLLING_GRID: StringName = &"scrolling_grid"

## 标签与数字键对应的策略顺序。
const MODE_ORDER: Array[StringName] = [
	MODE_PAGED,
	MODE_SCROLLING,
	MODE_PAGED_GRID,
	MODE_SCROLLING_GRID,
	MODE_LINEAR,
	MODE_GRID,
	MODE_LAYOUT,
	MODE_SPATIAL,
]


## 按键独占分页策略预设。
@export var paged_preset: MenuNavigationPreset = null

## 居中滚动策略预设。
@export var scrolling_preset: MenuNavigationPreset = null

## 随插件提供的两行三列分页预设，只读取，不修改共享资源。
@export var paged_grid_preset: MenuNavigationPreset = null

## 随插件提供的两行三列居中滚动预设，只读取，不修改共享资源。
@export var scrolling_grid_preset: MenuNavigationPreset = null

## 线性导航策略预设。
@export var linear_preset: MenuNavigationPreset = null

## 网格导航策略预设。
@export var grid_preset: MenuNavigationPreset = null

## 实际布局导航策略预设。
@export var layout_preset: MenuNavigationPreset = null

## 空间导航策略预设。
@export var spatial_preset: MenuNavigationPreset = null


## 当前活动会话。
var _session: MenuSession = null

## 当前策略标识。
var _mode: StringName = MODE_PAGED

## 八个标签按钮，键为策略标识。
var _tabs: Dictionary[StringName, Button] = {}

## 本次方向意图生成前的焦点标识，用于判断是否发生移动。
var _focus_before_intent: StringName = &""


## 菜单控制器。
@onready var _controller: MenuController = $MenuController

## 输入路由器。
@onready var _router: MenuInputRouter = $MenuInputRouter

## 菜单展示器。
@onready var _presenter: MenuPresenter = $MenuPresenter

## 容纳条目视图的网格容器，单列与三列之间切换。
@onready var _rows: GridContainer = %NavigationRowsHost

## 八个策略标签按钮的容器。
@onready var _tab_row: HBoxContainer = %PolicyTabs

## 当前策略名称标签。
@onready var _mode_title_label: Label = %ModeLabel

## 当前策略规则标签。
@onready var _rule_label: Label = %RuleLabel

## 窗口、页数或布局摘要标签。
@onready var _window_label: Label = %WindowLabel

## 当前焦点标签。
@onready var _focus_label: Label = %FocusLabel

## 最近一次方向键结果标签。
@onready var _result_label: Label = %ResultLabel


## 绑定场景树中的按钮、建立菜单会话并连接其信号。
func _ready() -> void:
	_bind_nodes()
	_controller.setup()
	_session = _controller.stack.get_active_session()
	_controller.stack.changed.connect(_on_stack_changed)
	_router.intent_generated.connect(_on_intent_generated)
	_router.intent_processed.connect(_on_intent_processed)
	_apply_mode(MODE_PAGED, false)


## 绑定场景中已声明的返回按钮与八个策略标签，并连接它们的按压信号。
func _bind_nodes() -> void:
	back_button = %BackToHubButton
	page_title_label = %PageTitle
	back_button.pressed.connect(_return_to_hub)
	for mode: StringName in MODE_ORDER:
		var tab: Button = _tab_row.get_node("PolicyTab_%s" % str(mode)) as Button
		tab.pressed.connect(_on_tab_pressed.bind(mode))
		_tabs[mode] = tab


## 返回指定下标的条目标识。
func _item_id(p_index: int) -> StringName:
	return StringName("item_%02d" % p_index)


## 返回策略的简短中文名称。
func _mode_title(p_mode: StringName) -> String:
	match p_mode:
		MODE_PAGED:
			return "按键独占分页 · PagedNavigationPolicy"
		MODE_SCROLLING:
			return "居中滚动 · ScrollingNavigationPolicy"
		MODE_PAGED_GRID:
			return "二维区块翻页 · 两行三列预设"
		MODE_SCROLLING_GRID:
			return "二维居中滚动 · 两行三列预设"
		MODE_LINEAR:
			return "线性导航 · LinearNavigationPolicy"
		MODE_GRID:
			return "网格导航 · GridNavigationPolicy"
		MODE_LAYOUT:
			return "实际布局导航 · LayoutNavigationPolicy"
		_:
			return "空间导航 · SpatialNavigationPolicy"


## 返回策略规则的中文说明。
func _mode_rule(p_mode: StringName) -> String:
	match p_mode:
		MODE_PAGED:
			return "每页 4 项，共 3 页。↑↓ 先在页内移动；页尾继续向下翻到下一页首项，页首继续向上翻到上一页末项。"
		MODE_SCROLLING:
			return "窗口固定 5 项并随焦点滚动；通常焦点在窗口第 3 位，靠近开头或结尾时窗口贴边，焦点不再居中。"
		MODE_PAGED_GRID:
			return "四列三行排布，每次显示两行三列的区块。越过右边界转到右侧区块，越过下边界转到下方区块，保持区块内相对位置；总区域外不转移。"
		MODE_SCROLLING_GRID:
			return "四列三行排布，摄像机每次显示两行三列。焦点越过左、上中位时窗口逐列、逐行跟随；靠近总区域边缘则贴边。"
		MODE_LINEAR:
			return "单列纵向、不回绕；这里只显示前 6 项，体验按索引顺序移动。"
		MODE_GRID:
			return "三列网格、行内回绕；按方向键在三列 × 四行的条目间移动。"
		MODE_LAYOUT:
			return "三列网格，读取展示器捕获的真实控件矩形；与网格相同外观，但依实际布局选候选。"
		_:
			return "按方向锥与横向惩罚在三列网格里选择候选；体验带角度偏好的最近邻居导航。"


## 使用场景中声明的预设创建指定策略的新实例。每次调用都返回一份独立策略，可反复切换。
func _make_policy(p_mode: StringName) -> NavigationPolicy:
	match p_mode:
		MODE_PAGED:
			return paged_preset.create_policy()
		MODE_SCROLLING:
			return scrolling_preset.create_policy()
		MODE_PAGED_GRID:
			return paged_grid_preset.create_policy()
		MODE_SCROLLING_GRID:
			return scrolling_grid_preset.create_policy()
		MODE_LINEAR:
			return linear_preset.create_policy()
		MODE_GRID:
			return grid_preset.create_policy()
		MODE_LAYOUT:
			return layout_preset.create_policy()
		_:
			return spatial_preset.create_policy()


## 标签点击或数字键切换策略：重置焦点、条目可见性与列数，再让展示器重新同步。
func _on_tab_pressed(p_mode: StringName) -> void:
	for mode: StringName in MODE_ORDER:
		var tab: Button = _tabs[mode] as Button
		tab.release_focus()
	_apply_mode(p_mode, true)


## 应用策略并刷新界面，[param p_reset_focus] 为 true 时把焦点放在第 1 项。
func _apply_mode(p_mode: StringName, p_reset_focus: bool) -> void:
	if _session == null or _presenter == null or _rows == null:
		return
	_mode = p_mode
	for mode: StringName in MODE_ORDER:
		set_tab_active(_tabs[mode], mode == p_mode)
	_session.policy = _make_policy(p_mode)
	var use_grid: bool = p_mode in [MODE_GRID, MODE_LAYOUT, MODE_SPATIAL]
	var use_four_columns: bool = p_mode in [MODE_PAGED_GRID, MODE_SCROLLING_GRID]
	_rows.columns = 4 if use_four_columns else (3 if use_grid else 1)
	var visible_limit: int = 6 if p_mode == MODE_LINEAR else ITEM_COUNT
	for index: int in range(ITEM_COUNT):
		_session.set_entry_visible(_item_id(index), index < visible_limit)
	if p_reset_focus:
		_session.set_focus(_item_id(0))
	_presenter.refresh()
	_mode_title_label.text = _mode_title(p_mode)
	_rule_label.text = _mode_rule(p_mode)
	_result_label.text = "已切换：%s · 焦点重置为选项 01" % _mode_title(p_mode).get_slice(" · ", 0)
	_update_status()


## 数字键 1–8 与八个标签一一对应，菜单导航键仍由路由器处理。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode < KEY_1 or key.keycode > KEY_8:
		return
	get_viewport().set_input_as_handled()
	_on_tab_pressed(MODE_ORDER[key.keycode - KEY_1])


## 栈通知变化时重新计算窗口与焦点摘要。
func _on_stack_changed() -> void:
	_update_status()


## 方向意图生成前记录焦点，供处理完成后判断越界是否保持原位。
func _on_intent_generated(p_intent: MenuIntent) -> void:
	if _session != null and _session.state != null and p_intent != null:
		_focus_before_intent = _session.state.focus_id


## 方向意图处理后显示移动到何处或哪个方向无候选，随后刷新窗口摘要。
func _on_intent_processed(
	p_intent: MenuIntent,
	_p_result: MenuResult,
	_p_session: MenuSession,
	_p_entry: MenuEntryState,
) -> void:
	if _session == null or _session.state == null or p_intent == null:
		return
	if p_intent.kind == MenuIntent.Kind.MOVE:
		var after_id: StringName = _session.state.focus_id
		if after_id == _focus_before_intent:
			_result_label.text = "按键结果：向%s无候选 · 焦点保持原位" % _direction_text(p_intent.direction)
		else:
			var moved: MenuEntryState = _session.get_entry(after_id)
			var moved_title: String = str(after_id)
			if moved != null:
				moved_title = str(moved.metadata.get(&"label", str(after_id)))
			_result_label.text = "按键结果：向%s移动到 %s" % [_direction_text(p_intent.direction), moved_title]
	_update_status()


## 把方向向量转成中文方位词。
func _direction_text(p_direction: Vector2i) -> String:
	if p_direction.y < 0:
		return "上"
	if p_direction.y > 0:
		return "下"
	if p_direction.x < 0:
		return "左"
	if p_direction.x > 0:
		return "右"
	return "原"


## 把条目下标范围压缩为“选项 01–04”这样的摘要。
func _ids_summary(p_ids: Array[StringName]) -> String:
	if p_ids.is_empty():
		return "无"
	var first: String = str(p_ids[0]).trim_prefix("item_")
	var last: String = str(p_ids[p_ids.size() - 1]).trim_prefix("item_")
	if p_ids.size() == 1:
		return "选项 %s" % first
	return "选项 %s–%s（%d 项）" % [first, last, p_ids.size()]


## 读取当前策略、窗口与焦点并刷新摘要标签。
func _update_status() -> void:
	if _session == null or _session.state == null or _window_label == null:
		return
	var state: MenuState = _session.state
	var policy: NavigationPolicy = _session.policy
	if policy is PagedNavigationPolicy:
		var paged: PagedNavigationPolicy = policy as PagedNavigationPolicy
		var page_index: int = paged.get_page_index(state)
		var page_count: int = paged.get_page_count(state)
		var ids: Array[StringName] = paged.get_presented_entry_ids(state)
		if paged.has_grid_viewport():
			var origin: Vector2i = paged.get_window_origin(state)
			_window_label.text = "第 %d / %d 块 · 原点 (%d, %d) · 当前显示 %d 项" % [
				page_index + 1, page_count, origin.x + 1, origin.y + 1, ids.size()
			]
		else:
			_window_label.text = "第 %d / %d 页 · 本页：%s" % [
				page_index + 1, page_count, _ids_summary(ids)
			]
		_window_label.add_theme_color_override("font_color", COLOR_WARN)
	elif policy is ScrollingNavigationPolicy:
		var scrolling: ScrollingNavigationPolicy = policy as ScrollingNavigationPolicy
		var window_ids: Array[StringName] = scrolling.get_presented_entry_ids(state)
		if scrolling.has_grid_viewport():
			var origin: Vector2i = scrolling.get_window_origin(state)
			_window_label.text = "摄像机原点 (%d, %d) · 显示 %d 项 · 靠近边缘时焦点解除固定" % [
				origin.x + 1, origin.y + 1, window_ids.size()
			]
			_window_label.add_theme_color_override("font_color", COLOR_WARN)
			_update_focus_status(state)
			return
		var start_index: int = scrolling.get_window_start(state)
		var slot: int = window_ids.find(state.focus_id) + 1
		_window_label.text = "窗口从第 %d 项开始，显示 %d 项 · 焦点位于窗口第 %d / %d 位" % [
			start_index + 1,
			window_ids.size(),
			slot,
			window_ids.size(),
		]
		_window_label.add_theme_color_override("font_color", COLOR_WARN)
	elif policy is LinearNavigationPolicy:
		_window_label.text = "单列 6 项 · 纵向不回绕"
		_window_label.add_theme_color_override("font_color", COLOR_WARN)
	else:
		_window_label.text = "三列 × 四行 · 12 项全部显示 · 行内左右回绕"
		_window_label.add_theme_color_override("font_color", COLOR_WARN)
	_update_focus_status(state)


## 将真实焦点条目的标签和展示值写入状态面板。[br]
## [param p_state] 是当前菜单状态，读取其焦点条目，不修改任何值或焦点。
func _update_focus_status(p_state: MenuState) -> void:
	var focus_id: StringName = p_state.focus_id
	if focus_id.is_empty():
		_focus_label.text = "焦点：无"
	else:
		var entry: MenuEntryState = p_state.get_focused_entry()
		if entry == null:
			_focus_label.text = "焦点：%s" % str(focus_id)
		else:
			_focus_label.text = "焦点：%s · %s" % [
				str(entry.metadata.get(&"label", str(focus_id))),
				str(entry.metadata.get(&"value_text", str(entry.value))),
			]
