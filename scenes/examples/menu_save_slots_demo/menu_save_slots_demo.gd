extends MenuShowcaseBase


##
## 存档槽位示例：先选外层槽位，确认后才进入内层决策。
##
## 外层三个槽位卡片与内层决策界面全部是 .tscn 里的静态节点，本脚本只做绑定、文案更新与信号连接：
## - 外层三个条目共用 save_slot_embedded.tres（MenuEmbeddedConfig，默认 ON_CONFIRM）。
##   focus_style 是待机外层焦点，active_outer_style 是内层活动时的父槽位弱高亮，
##   inner_focus_style 是内层当前焦点的独立强高亮，dim_outer = 0 表示不遮暗任何外层卡片。
## - 内层 save_slot_decision.tscn 由 MenuEntryViewEmbedded 在确认时实例化、取消或 Esc 时自动折叠，
##   三个槽位共用同一个 PackedScene，槽位名称来自外层 MenuEntry 的 label / value_text。
## - 内层返回的载荷更新右侧结果面板。Esc 在内层根页只收起内层，外层待机时再按 Esc 才返回总入口。
##


## 外层页 id（与场景中 SlotsPage.page_id 一致）。
const SLOT_PAGE_ID: StringName = &"save_slots"

## 外层槽位 id，顺序与焦点移动顺序一致。
const SLOT_IDS: Array[StringName] = [&"slot_1", &"slot_2", &"slot_3"]

## 结果面板使用的槽位名称，必须与三个 MenuEntry 的 label 一致。
const SLOT_NAMES: Array[String] = [
	"槽位 01 · 星港旅人",
	"槽位 02 · 潮汐灯塔",
	"槽位 03 · 未启程的旅人",
]

## 尚未进入内层时（待决定）的结果标题颜色。
const RESULT_PENDING_COLOR: Color = Color(0.909804, 0.933333, 0.984314, 1)

## 内层确认「继续冒险」后的结果标题颜色。
const RESULT_CONFIRMED_COLOR: Color = Color(0.368627, 0.917647, 0.831373, 1)

## 返回槽位或按 Esc 未继续时的结果标题颜色。
const RESULT_NOT_CONTINUED_COLOR: Color = Color(0.984314, 0.74902, 0.141176, 1)


## 外层菜单路由器，统一管理鼠标许可与键盘意图。
@onready var _router: MenuInputRouter = $OuterRouter

## 外层菜单控制器，装配静态槽位页面。
@onready var _controller: MenuController = $OuterController

## 展示器为三个槽位创建并回收内嵌卡片视图。
@onready var _presenter: MenuPresenter = $OuterPresenter

## 右侧结果标题，显示待决定、确认或取消状态。
@onready var _result_headline: Label = (
	$PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/ResultHeadline
)

## 右侧结果明细，显示返回载荷、槽位及来源说明。
@onready var _result_detail: Label = (
	$PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/ResultDetail
)

## 右侧焦点说明，区分外层待机与已锁定的内层状态。
@onready var _focus_status: Label = (
	$PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/FocusStatusLabel
)


func _ready() -> void:
	page_title_label = $PageMargin/PageColumn/Header/Titles/PageTitle as Label
	back_button = $PageMargin/PageColumn/Header/BackToHubButton as Button
	_router.mouse_input_enabled = true
	_controller.setup()
	for slot_id: StringName in SLOT_IDS:
		var view: MenuEntryViewEmbedded = _presenter.get_view(slot_id) as MenuEntryViewEmbedded
		if view != null:
			view.embedded_returned.connect(_on_embedded_returned)
	_controller.stack.focus_changed.connect(_on_outer_focus_changed)
	_router.intent_processed.connect(_on_outer_intent_processed)
	_show_pending_result()
	_refresh_focus_status()


## 内层正在接管输入时把 Esc 留给路由器和内层栈，内层收起后由 MenuShowcaseBase 返回总入口。
func _is_escape_handled() -> bool:
	for slot_id: StringName in SLOT_IDS:
		var view: MenuEntryViewEmbedded = _presenter.get_view(slot_id) as MenuEntryViewEmbedded
		if view != null and view.is_embedded_active():
			return false
	return true


## 真实焦点变化后同步右侧“外层焦点”状态。
func _on_outer_focus_changed(_previous_id: StringName, _current_id: StringName) -> void:
	_refresh_focus_status()


## 任意外层意图（Enter、方向键、鼠标点击、Esc）处理完后同步状态。
## 激活与折叠不会改变外层焦点，所以这里读取内层是否正在活动：
## 内层活动时把结果面板切到“等待决定”，并说明结果会在确认或收起后写回。
func _on_outer_intent_processed(
	_intent: MenuIntent,
	_result: MenuResult,
	_previous_session: MenuSession,
	_previous_entry: MenuEntryState,
) -> void:
	_refresh_focus_status()
	for slot_id: StringName in SLOT_IDS:
		var view: MenuEntryViewEmbedded = _presenter.get_view(slot_id) as MenuEntryViewEmbedded
		if view != null and view.is_embedded_active():
			_show_inner_pending_result()
			return


## 把外层当前槽位与内层是否活动写回右侧“外层焦点”状态条。
func _refresh_focus_status() -> void:
	var session: MenuSession = _controller.stack.get_active_session()
	if session == null or session.state == null or _focus_status == null:
		return
	var focus_id: StringName = session.state.focus_id
	var view: MenuEntryViewEmbedded = _presenter.get_view(focus_id) as MenuEntryViewEmbedded
	var active: bool = view != null and view.is_embedded_active()
	var phase: String = (
		"内层决策中，外层已锁定" if active else "待机 · Enter 或左键点击进入内层"
	)
	_focus_status.text = "外层焦点：%s · %s" % [_slot_name(focus_id), phase]


## 内层已展开但尚无返回结果时，把右侧结果面板切到中性的等待决定说明。
func _show_inner_pending_result() -> void:
	_set_result(
		"内层决策中 · 等待决定", RESULT_PENDING_COLOR,
		(
			"已在 %s 展开「继续冒险 / 返回槽位」。\n"
			+ "按 ← / → 移动内层焦点，Enter 确认，Esc 只收起内层。\n"
			+ "确认或返回后，真实载荷才会写回这里。"
		) % _slot_name(_current_outer_focus()),
	)


## 内层通过 embedded_returned 交回真实结果：Esc（无载荷）、返回槽位（continue=false）或继续冒险（continue=true）。
func _on_embedded_returned(
	p_entry_id: StringName, p_return_value: Variant, p_cancelled: bool,
) -> void:
	var outer_slot: String = String(p_entry_id)
	var outer_slot_name: String = _slot_name(p_entry_id)
	var focus_id: StringName = _current_outer_focus()
	if not (p_return_value is Dictionary):
		if not p_cancelled:
			_set_result(
				"收到未识别的内层结果", RESULT_NOT_CONTINUED_COLOR,
				"来自 %s 的返回值既不是决策载荷，也没有取消标记：%s" % [outer_slot_name, str(p_return_value)],
			)
			return
		_set_result(
			"已按 Esc 收起 · 未继续", RESULT_NOT_CONTINUED_COLOR,
			(
				"保留槽位：%s（%s），没有读取任何进度。\n"
				+ "内层返回：value = null，cancelled = true（Esc 不携带选择载荷）。\n"
				+ "Esc 只折叠内层、不跳转总入口；外层焦点仍在 %s。"
			) % [outer_slot_name, outer_slot, _slot_name(focus_id)],
		)
		return
	# 决策项（继续 / 返回槽位）都会带字典载荷交回，cancelled 只说明是否走了取消类 MenuResult；
	# 因此先按载荷里的 continue 分支，只有 value 为 null 的取消才是 Esc。
	var payload: Dictionary = p_return_value
	var continued: bool = bool(payload.get("continue", false))
	var returned_slot: String = str(payload.get("slot", ""))
	var returned_name: String = _slot_name(StringName(returned_slot))
	var focus_name: String = _slot_name(focus_id)
	if continued:
		_set_result(
			"已选择继续冒险", RESULT_CONFIRMED_COLOR,
			(
				"已选择槽位：%s（slot = %s）\n"
				+ "内层「继续冒险」→ MenuResult.pop：{ \"continue\": true, \"slot\": \"%s\" }\n"
				+ "右侧结果按返回载荷展示；外层焦点仍在 %s，内层已收起。"
			) % [returned_name, returned_slot, returned_slot, focus_name],
		)
		return
	_set_result(
		"已返回槽位 · 未继续", RESULT_NOT_CONTINUED_COLOR,
		(
			"已选择槽位：%s（slot = %s），未继续冒险。\n"
			+ "内层「返回槽位」→ MenuResult.cancel_requested："
			+ "{ \"continue\": false, \"slot\": \"%s\" }，cancelled = %s。\n"
			+ "没有读取任何进度；外层焦点仍在 %s，内层已收起。"
		) % [returned_name, returned_slot, returned_slot, str(p_cancelled).to_lower(), focus_name],
	)


## 初始结果：尚未进入内层，只说明当前待机槽位与外层操作提示。
func _show_pending_result() -> void:
	_set_result(
		"尚未进入内层", RESULT_PENDING_COLOR,
		(
			"当前外层焦点在 %s。待机只高亮外层槽位，三个槽位都还没有创建内层内容。\n"
			+ "按 Enter 或左键点击当前槽位后，才会在这个槽位里展开「继续冒险 / 返回槽位」。"
		) % _slot_name(_current_outer_focus()),
	)


## 统一写入结果标题、标题颜色与结果详情，供初始状态与各类真实返回共用。
func _set_result(p_headline: String, p_color: Color, p_detail: String) -> void:
	if _result_headline != null:
		_result_headline.text = p_headline
		_result_headline.add_theme_color_override("font_color", p_color)
	if _result_detail != null:
		_result_detail.text = p_detail


## 读取外层当前活动会话的焦点条目 id，没有会话时返回空标识。
func _current_outer_focus() -> StringName:
	var session: MenuSession = _controller.stack.get_active_session()
	if session == null or session.state == null:
		return &""
	return session.state.focus_id


## 把槽位条目 id 映射为展示名称，未知 id 原样返回。
func _slot_name(p_slot_id: StringName) -> String:
	var index: int = SLOT_IDS.find(p_slot_id)
	if index < 0:
		return String(p_slot_id)
	return SLOT_NAMES[index]
