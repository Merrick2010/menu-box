extends MenuShowcaseBase


##
## 存档槽位示例：初始已展开三个槽位的存档信息，选中槽位后再显示确认与取消。
## 外层三个槽位与内层确认界面全部是 .tscn 里的静态节点，本脚本只负责绑定和文案更新：[br]
## - 待机时三张卡片都显示标题与存档摘要，方向键或鼠标悬停只移动外层高亮。
## - 按 Enter、小键盘 Enter 或左键点击当前槽位，才在该卡片摘要下方出现“确认进入 / 取消”。
## - 三个槽位共用 save_slot_embedded.tres，确认区展开时父槽位弱高亮、内层焦点强高亮、其余不遮暗。
## - 确认后右侧记录“已进入”的槽位及摘要，取消或 Esc 只收起确认区并停留在原槽位列表。
## 本示例只演示菜单选择结果，不读写真实存档文件，也不切换到其他游戏场景。
##


## 外层页 id，与场景中 SlotsPage.page_id 一致。
const SLOT_PAGE_ID: StringName = &"save_slots"

## 外层槽位 id，顺序与焦点移动顺序一致。
const SLOT_IDS: Array[StringName] = [&"slot_1", &"slot_2", &"slot_3"]

## 结果面板使用的槽位名称，必须与三个 MenuEntry 的 label 一致。
const SLOT_NAMES: Array[String] = [
	"槽位 01 · 星港旅人",
	"槽位 02 · 潮汐灯塔",
	"槽位 03 · 未启程的旅人",
]

## 结果面板显示的存档摘要，必须与三个 MenuEntry 的 value_text 一致。
const SLOT_SUMMARIES: Array[String] = [
	"第 14 章 · 星港码头 · 游玩 12 小时 40 分",
	"第 06 章 · 灯塔顶层 · 游玩 05 小时 12 分",
	"空存档 · 从序章开始新的冒险",
]

## 尚未产生任何确认结果时的引导标题。
const INITIAL_HEADLINE: String = "请选择存档槽位"

## 待选择的普通状态标题颜色。
const RESULT_PENDING_COLOR: Color = Color(0.909804, 0.933333, 0.984314, 1.0)

## 确认进入存档后的结果标题颜色。
const RESULT_ENTERED_COLOR: Color = Color(0.368627, 0.917647, 0.831373, 1.0)

## 取消、按 Esc 收起确认区或收到未识别结果时的提示颜色。
const RESULT_CANCELLED_COLOR: Color = Color(0.984314, 0.74902, 0.141176, 1.0)


## 外层菜单路由器，统一管理鼠标许可与键盘意图。
@onready var _router: MenuInputRouter = $OuterRouter

## 外层菜单控制器，装配三个静态槽位。
@onready var _controller: MenuController = $OuterController

## 展示器为三个槽位创建并回收受管卡片视图。
@onready var _presenter: MenuPresenter = $OuterPresenter

## 右侧状态标题，显示请选择、等待确认、已进入或已取消。
@onready var _result_headline: Label = (
	$PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/ResultHeadline
)

## 右侧状态明细，显示槽位摘要与操作说明。
@onready var _result_detail: Label = (
	$PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/ResultDetail
)

## 右侧焦点说明，区分待机浏览与等待确认。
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
	_show_initial_guidance()
	_refresh_focus_status()


## 确认区展开时把 Esc 留给内层路由，收起后由 MenuShowcaseBase 返回总入口。
func _is_escape_handled() -> bool:
	for slot_id: StringName in SLOT_IDS:
		var view: MenuEntryViewEmbedded = _presenter.get_view(slot_id) as MenuEntryViewEmbedded
		if view != null and view.is_embedded_active():
			return false
	return true


## 外层焦点变化后同步右侧的当前槽位说明，不改变任何菜单状态。
func _on_outer_focus_changed(_previous_id: StringName, _current_id: StringName) -> void:
	_refresh_focus_status()
	if _result_headline != null and _result_headline.text == INITIAL_HEADLINE:
		_show_initial_guidance()


## 外层意图处理结束后刷新状态。若某个槽位刚展开确认区，则把结果面板切到等待选择。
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
			_show_confirmation_pending_result(slot_id)
			return


## 把当前外层槽位与是否正在确认写回右侧状态条。
func _refresh_focus_status() -> void:
	var session: MenuSession = _controller.stack.get_active_session()
	if session == null or session.state == null or _focus_status == null:
		return
	var focus_id: StringName = session.state.focus_id
	var view: MenuEntryViewEmbedded = _presenter.get_view(focus_id) as MenuEntryViewEmbedded
	var active: bool = view != null and view.is_embedded_active()
	var phase: String = (
		"确认中 · 外层槽位已锁定" if active else "已展开 · Enter 或左键选择当前槽位"
	)
	_focus_status.text = "外层焦点：%s · %s" % [_slot_name(focus_id), phase]


## 确认区已经展开但尚未选择时，在右侧说明当前槽位与两个可用选项。
func _show_confirmation_pending_result(p_slot_id: StringName) -> void:
	_set_result(
		"等待确认 · 尚未进入存档", RESULT_PENDING_COLOR,
		(
			"已选择 %s，右侧确认区出现「确认进入 / 取消」。\n"
			+ "按 ← / → 在两项之间移动，Enter 或左键确认当前项；Esc 等同取消。\n"
			+ "确认之前不会进入任何存档；确认或取消只会收起确认区，不改外层焦点。"
		) % _slot_name(p_slot_id),
	)


## 接收内层交回的真实结果：确认成功、取消或 Esc 取消，分别在右侧显示明确状态。
func _on_embedded_returned(
	p_entry_id: StringName, p_return_value: Variant, p_cancelled: bool,
) -> void:
	if not (p_return_value is Dictionary):
		if p_cancelled:
			_show_esc_cancelled_result(p_entry_id)
			return
		_set_result(
			"收到未识别的确认结果", RESULT_CANCELLED_COLOR,
			"来自 %s 的返回值既不是确认载荷，也没有取消标记：%s" % [
				_slot_name(p_entry_id), str(p_return_value),
			],
		)
		return
	var payload: Dictionary[String, Variant] = {}
	payload.assign(p_return_value as Dictionary)
	var returned_slot: StringName = StringName(str(payload.get("slot", p_entry_id)))
	var confirmed: bool = bool(payload.get("confirmed", false))
	if confirmed:
		_show_entered_result(returned_slot)
	else:
		_show_explicit_cancel_result(returned_slot)


## 确认成功：右侧记录已进入的槽位与摘要，不切换真实游戏场景。
func _show_entered_result(p_slot_id: StringName) -> void:
	_set_result(
		"已进入存档 · %s" % _slot_name(p_slot_id), RESULT_ENTERED_COLOR,
		(
			"已确认进入 %s（slot = %s）。\n"
			+ "存档摘要：%s。\n"
			+ "确认载荷：{ \"confirmed\": true, \"slot\": \"%s\" }。\n"
			+ "确认区已收起，外层焦点仍在原槽位；本示例只演示选择结果，不读写真实存档或切换游戏场景。"
		) % [_slot_name(p_slot_id), str(p_slot_id), _slot_summary(p_slot_id), str(p_slot_id)],
	)


## 点击“取消”：没有进入存档，收起确认区并留在原槽位列表。
func _show_explicit_cancel_result(p_slot_id: StringName) -> void:
	_set_result(
		"已取消 · 留在槽位列表", RESULT_CANCELLED_COLOR,
		(
			"已取消进入 %s（slot = %s），没有进入任何存档。\n"
			+ "取消载荷：{ \"confirmed\": false, \"slot\": \"%s\" }。\n"
			+ "取消只收起确认区；外层焦点仍在原槽位，↑ / ↓ 可继续浏览三个槽位。"
		) % [_slot_name(p_slot_id), str(p_slot_id), str(p_slot_id)],
	)


## 确认区根页按 Esc：与取消一样不进入存档，但载荷为空并由 cancelled 标记说明。
func _show_esc_cancelled_result(p_slot_id: StringName) -> void:
	_set_result(
		"已取消 · 留在槽位列表", RESULT_CANCELLED_COLOR,
		(
			"已按 Esc 关闭 %s 的确认区，没有进入存档。\n"
			+ "内层返回 value = null、cancelled = true；Esc 取消不携带确认载荷。\n"
			+ "外层焦点仍在原槽位，↑ / ↓ 可继续浏览三个槽位；待机时再按 Esc 才返回总入口。"
		) % _slot_name(p_slot_id),
	)


## 初始状态：强调三个存档槽位已经展开，当前只是浏览，还没有出现确认选项。
func _show_initial_guidance() -> void:
	_set_result(
		INITIAL_HEADLINE, RESULT_PENDING_COLOR,
		(
			"三个存档槽位已直接展开标题、章节与游玩时间，当前焦点在 %s。\n"
			+ "↑ / ↓ 或鼠标悬停只移动焦点和高亮，不会改变存档。\n"
			+ "按 Enter（含小键盘 Enter）或左键点击当前槽位后，才会出现「确认进入 / 取消」。"
		) % _slot_name(_current_outer_focus()),
	)


## 统一写入状态标题、标题颜色与明细，供初始状态和各类返回结果共用。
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


## 把槽位条目 id 映射为其静态展开摘要，未知 id 返回空字符串。
func _slot_summary(p_slot_id: StringName) -> String:
	var index: int = SLOT_IDS.find(p_slot_id)
	if index < 0:
		return ""
	return SLOT_SUMMARIES[index]
