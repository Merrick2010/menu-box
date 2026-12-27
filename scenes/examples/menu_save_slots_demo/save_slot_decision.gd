extends Control


##
## 存档槽位的内层决策场景，三个槽位共用同一份 PackedScene 与同一份 MenuEmbeddedConfig。
##
## 本场景只描述“进入槽位之后”的界面与结果：继续冒险 / 返回槽位，以及由真实内层焦点驱动的状态文案。
## 何时激活、如何折叠、外层高亮如何分层、Esc 根页如何收起，全部由
## MenuEntryViewEmbedded 按配置（ON_CONFIRM + active_outer_style + inner_focus_style）驱动。
## 每次进入槽位都会重新实例化本场景，因此这里不缓存上一次的选择。
##


## 内层页 id，与场景中 SlotDecisionRoot.page_id 一致。
const PAGE_ID: StringName = &"slot_decision"

## “继续冒险”条目 id，同时作为它注册的页面动作标识。
const CONTINUE_ACTION: StringName = &"continue_adventure"

## “返回槽位”条目 id，同时作为它注册的页面动作标识。
const BACK_ACTION: StringName = &"back_to_slots"

## 内层选项的紧凑高度，让两项决策能并排放进展开后的槽位卡片。
const DECISION_VIEW_MIN_HEIGHT: float = 58.0


## 从外层槽位视图读到的标识，只用于返回载荷。
var _slot_id: String = ""

## 从外层槽位视图读到的显示名称，只用于内层文案。
var _slot_label: String = "当前槽位"

## 从外层槽位视图读到的 value_text 存档摘要。
var _slot_summary: String = ""


## 内层菜单控制器，负责决策页面的会话与动作。
@onready var _controller: MenuController = $InnerController

## 内层菜单展示器，为继续与返回两项创建真实条目视图。
@onready var _presenter: MenuPresenter = $InnerPresenter

## 决策状态说明，跟随内层当前焦点更新。
@onready var _status_label: Label = $Surface/Body/DecisionStatus


func _ready() -> void:
	_bind_outer_slot()
	if not _controller.is_setup():
		_controller.setup()
	_fit_decision_views()
	_controller.context.register_page_action(PAGE_ID, CONTINUE_ACTION, _on_continue_selected)
	_controller.context.register_page_action(PAGE_ID, BACK_ACTION, _on_back_selected)
	var session: MenuSession = _controller.stack.get_active_session()
	if session != null:
		session.focus_changed.connect(_on_inner_focus_changed)
		_refresh_status(session.state.focus_id)


## 外层条目名称与标识由槽位卡片的 label / value_text 提供，内层不重复配置槽位名。
func _bind_outer_slot() -> void:
	var node: Node = get_parent()
	while node != null:
		if node.has_method("get_entry_id") and node.has_method("get_label_text"):
			_slot_id = String(node.call("get_entry_id"))
			var label_text: String = str(node.call("get_label_text"))
			if not label_text.is_empty():
				_slot_label = label_text
			if node.has_method("get_value_text"):
				_slot_summary = str(node.call("get_value_text"))
			return
		node = node.get_parent()


## 供外层脚本或测试读取真实槽位标识。
func get_slot_id() -> String:
	return _slot_id


## 供外层脚本或测试读取外层绑定的槽位名称。
func get_slot_label() -> String:
	return _slot_label


## 默认条目视图最小宽度为 420，这里只收窄尺寸以适合并排的两项决策。
func _fit_decision_views() -> void:
	for entry_id: StringName in [CONTINUE_ACTION, BACK_ACTION]:
		var view: Control = _presenter.get_view(entry_id)
		if view != null:
			view.custom_minimum_size = Vector2(0.0, DECISION_VIEW_MIN_HEIGHT)


## “继续冒险”：弹出内层并带回 {continue = true, slot = 外层槽位 id}。
func _on_continue_selected(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.pop({"continue": true, "slot": _slot_id})


## “返回槽位”：以取消结果收起内层，带回 {continue = false, slot = 外层槽位 id}。
func _on_back_selected(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.cancel_requested({"continue": false, "slot": _slot_id})


## 内层焦点变化时按新的焦点条目刷新底部提示文案。
func _on_inner_focus_changed(_previous_id: StringName, p_current_id: StringName) -> void:
	_refresh_status(p_current_id)


## 状态文案只跟随真实内层焦点，不参与高亮：高亮由配置里的两个 StyleBox 决定。
func _refresh_status(p_focus_id: StringName) -> void:
	if _status_label == null:
		return
	match p_focus_id:
		CONTINUE_ACTION:
			_status_label.text = (
				"%s · 待决定：Enter 才会继续冒险；Esc 只收起内层，不会继续。"
				% _slot_label
			)
		BACK_ACTION:
			_status_label.text = (
				"%s · 待决定：「返回槽位」只退出内层，不会继续这段冒险。"
				% _slot_label
			)
		_:
			_status_label.text = "%s · 用 ← → 选择决策，Enter 确认，Esc 收起。" % _slot_label
