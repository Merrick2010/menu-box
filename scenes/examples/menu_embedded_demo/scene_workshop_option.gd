extends Control


##
## 「画面工坊」：由 PackedScene 提供的独立内嵌子场景。
##
## 节点、页面、条目和展示器全部在本场景文件中声明。脚本只负责装配、
## 注册动作、维护草稿/已保存值，并把当前值写回菜单条目与状态说明。
##


## 可供轮换的光线方案。
const LIGHTING_OPTIONS: Array[String] = ["暖色", "冷色", "黑白"]

## 带回外层结果时标注的数据来源名称。
const SOURCE_NAME: String = "PackedScene 子场景 · 画面工坊"


## 上一次确认保存的光线方案。
var _saved: String = "暖色"

## 第二层中正在调整且尚未应用的草稿方案。
var _draft: String = "暖色"

## 是否正从第二层返回根层，用于恢复对应的状态说明。
var _returning_from_child: bool = false

## 本次进入后子页选择的最近结果，空值表示尚未选择。
var _last_child_outcome: StringName = &""


## 内嵌菜单控制器，负责装配本场景中静态声明的菜单。
@onready var _controller: MenuController = $MenuController

## 显示当前方案、草稿与确认结果的说明标签。
@onready var _status: Label = $Surface/Body/Status


func _ready() -> void:
	if not _controller.is_setup():
		_controller.setup()
	_bind_action(&"scene_root", &"scene_edit_light", _on_edit_light)
	_bind_action(&"scene_root", &"scene_return", _on_return_outer)
	_bind_action(&"scene_light_page", &"scene_lighting", _on_cycle_lighting)
	_bind_action(&"scene_light_page", &"scene_apply", _on_apply)
	_bind_action(&"scene_light_page", &"scene_discard", _on_discard)
	_controller.stack.active_session_changed.connect(_on_active_session_changed)
	_show_root_hint()


## 为指定页面的条目注册可调用动作，失败时报告错误。
func _bind_action(p_page: StringName, p_entry: StringName, p_handler: Callable) -> void:
	if not _controller.context.register_page_action(p_page, p_entry, p_handler):
		push_error("画面工坊：无法注册动作 %s / %s" % [p_page, p_entry])


## 在根层显示当前已保存方案与继续操作的提示。
func _show_root_hint() -> void:
	_status.text = "当前方案：%s。选择「调整画面光线」进入第二层；Esc 从根层退出内嵌。" % _saved


## 外层主菜单：把已保存值带入草稿，然后压入本场景自己的第二层菜单。
func _on_edit_light(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	_draft = _saved
	_returning_from_child = true
	_last_child_outcome = &""
	return MenuResult.push(&"scene_light_page")


## 第二层：切换草稿值，仅更新第二层菜单的显示，不写回已保存值。
func _on_cycle_lighting(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	var next_index: int = (LIGHTING_OPTIONS.find(_draft) + 1) % LIGHTING_OPTIONS.size()
	_draft = LIGHTING_OPTIONS[next_index]
	var session: MenuSession = _controller.stack.get_active_session()
	if session != null:
		session.set_entry_value(&"scene_lighting", _draft)
	_status.text = "草稿：%s（尚未应用）。继续切换，或选择「确认修改」；取消与 Esc 都会保留已保存方案。" % _draft
	return MenuResult.none()


## 第二层确认：保存草稿，弹出内层子页，返回数据最终由外层主菜单带回外层。
func _on_apply(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	_saved = _draft
	_last_child_outcome = &"confirmed"
	return MenuResult.pop({"confirmed": true, "lighting": _saved})


## 第二层取消：丢弃草稿，保留上次确认的已保存值。
func _on_discard(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	_draft = _saved
	_last_child_outcome = &"discarded"
	return MenuResult.pop({"confirmed": false, "lighting": _saved})


## 内层根正常返回：向外层条目交出当前已保存值。
func _on_return_outer(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	var payload: Dictionary[String, Variant] = {"source": SOURCE_NAME, "lighting": _saved}
	# 只有本次进入后确实做过「确认 / 取消」选择时才附带子页结果，供外层说明栏展示。
	if _last_child_outcome != &"":
		payload["confirmed"] = _last_child_outcome == &"confirmed"
	return MenuResult.pop(payload)


## 只更新本内嵌菜单的说明文字和条目值，不触碰外层菜单栈。
func _on_active_session_changed(_p_previous: MenuSession, p_current: MenuSession) -> void:
	if p_current == null or p_current.state == null:
		return
	if p_current.state.page_id == &"scene_light_page":
		# 每次压入子页都从光线选项开始；不要沿用上次退出前停在「取消修改」的焦点记忆。
		p_current.set_focus(&"scene_lighting")
		p_current.set_entry_value(&"scene_lighting", _draft)
		_status.text = "正在调整光线：当前草稿「%s」。确认才会保存；取消只丢弃这次草稿。" % _draft
		return
	if p_current.state.page_id == &"scene_root":
		p_current.set_entry_value(&"scene_edit_light", _saved)
		if _returning_from_child:
			_returning_from_child = false
			match _last_child_outcome:
				&"confirmed":
					_status.text = "已确认修改，当前方案：%s。可再次调整，或带回结果返回外层。" % _saved
				&"discarded":
					_status.text = "已取消修改，保留原方案：%s。可再次调整，或带回结果返回外层。" % _saved
				_:
					_draft = _saved
					_status.text = "已用 Esc 退出子页，未保存草稿；保留原方案：%s。" % _saved
