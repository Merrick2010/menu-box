extends Control


##
## 存档槽位被选中后出现的确认场景，三个槽位共用同一份 PackedScene。
##
## 确认页只负责“确认进入 / 取消”：确认与取消分别以 [code]confirmed[/code] 布尔值交回载荷。
## 何时显示、父槽位高亮如何分层、Esc 如何收起，全部由外层的
## [MenuEntryViewEmbedded] 与 [MenuEmbeddedConfig] 驱动，本场景不管理外层焦点。
## 每次进入都重新实例化，因此这里不缓存上一次的选择。
##


## 确认页 id，与场景中 ConfirmPage.page_id 一致。
const PAGE_ID: StringName = &"slot_confirm"

## “确认进入”条目 id，同时作为它注册的页面动作标识。
const CONFIRM_ACTION: StringName = &"confirm_enter"

## “取消”条目 id，同时作为它注册的页面动作标识。
const CANCEL_ACTION: StringName = &"cancel_enter"

## 确认选项的紧凑高度，让两项能并排放进已经展开的槽位卡片。
const DECISION_VIEW_MIN_HEIGHT: float = 52.0


## 从外层槽位视图读到的标识，只用于返回载荷。
var _slot_id: String = ""

## 从外层槽位视图读到的显示名称，只用于确认页文案。
var _slot_label: String = "当前槽位"

## 从外层槽位视图读到的 value_text 存档摘要。
var _slot_summary: String = ""


## 确认页自己的菜单控制器，只管理两项确认选择。
@onready var _controller: MenuController = $InnerController

## 确认页自己的展示器，为两个选项创建真实的可聚焦视图。
@onready var _presenter: MenuPresenter = $InnerPresenter

## 确认页底部的状态说明，跟随内层真实焦点更新。
@onready var _status_label: Label = $Surface/Body/DecisionStatus


func _ready() -> void:
	_bind_outer_slot()
	if not _controller.is_setup():
		_controller.setup()
	_fit_decision_views()
	_controller.context.register_page_action(PAGE_ID, CONFIRM_ACTION, _on_confirm_selected)
	_controller.context.register_page_action(PAGE_ID, CANCEL_ACTION, _on_cancel_selected)
	var session: MenuSession = _controller.stack.get_active_session()
	if session != null:
		session.focus_changed.connect(_on_inner_focus_changed)
		_refresh_status(session.state.focus_id)


## 从父级受管视图读取当前槽位的 id、名称与存档摘要。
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


## 供外层脚本或测试读取正在确认的存档摘要。
func get_slot_summary() -> String:
	return _slot_summary


## 默认条目视图最小宽度为 420，这里显式收窄以适合并排的“确认进入 / 取消”。[br]
## 展示器会保留该外部覆盖，后续内层焦点切换重送样式与限制时不会还原宽度。
func _fit_decision_views() -> void:
	for entry_id: StringName in [CONFIRM_ACTION, CANCEL_ACTION]:
		var view: Control = _presenter.get_view(entry_id)
		if view != null:
			view.custom_minimum_size = Vector2(0.0, DECISION_VIEW_MIN_HEIGHT)


## 确认进入：交回带槽位标识的成功载荷，外层据此更新右侧结果。
func _on_confirm_selected(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.pop({"confirmed": true, "slot": _slot_id})


## 取消：交回未进入的载荷并收起确认区，外层仍停留在原槽位列表。
func _on_cancel_selected(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.cancel_requested({"confirmed": false, "slot": _slot_id})


## 内层焦点变化时刷新底部说明，让用户知道当前停在确认还是取消。
func _on_inner_focus_changed(_previous_id: StringName, p_current_id: StringName) -> void:
	_refresh_status(p_current_id)


## 状态文案只跟随内层真实焦点，不参与高亮。
func _refresh_status(p_focus_id: StringName) -> void:
	if _status_label == null:
		return
	match p_focus_id:
		CONFIRM_ACTION:
			_status_label.text = (
				"%s · 确认进入会进入此存档；取消或 Esc 会留在槽位列表。"
				% _slot_label
			)
		CANCEL_ACTION:
			_status_label.text = (
				"%s · 已指向取消：确认后不进入存档，仍留在槽位列表。"
				% _slot_label
			)
		_:
			_status_label.text = "%s · 用 ← → 选择，Enter 确认，Esc 收起。" % _slot_label
