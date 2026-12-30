extends Control


##
## 「发布工坊」：作为现有节点树提供的可交互内嵌菜单。
##
## 它的完整界面、页面、条目和控制器静态写在总演示场景的 EmbeddedSourceLibrary 下。
## 原始模板留在原处且保持 inert，进入外层选项时，内嵌视图复制整棵节点树，
## 副本的根节点在这里完成装配。脚本只做绑定、注册动作、值更新与状态提示。
##


## 可供轮换的可见范围选项。
const AUDIENCE_OPTIONS: Array[String] = ["仅好友", "同好圈", "所有人"]

## 带回外层结果时标注的数据来源名称。
const SOURCE_NAME: String = "现有节点树 · 发布工坊"

## 场景中隐藏模板库的节点名，用于识别不应装配的原始模板。
const TEMPLATE_LIBRARY_NAME: StringName = &"EmbeddedSourceLibrary"


## 上一次确认保存的可见范围。
var _saved: String = "仅好友"

## 第二层中正在调整且尚未应用的草稿范围。
var _draft: String = "仅好友"

## 是否正从第二层返回根层，用于恢复对应的状态说明。
var _returning_from_child: bool = false

## 本次进入后子页选择的最近结果，空值表示尚未选择。
var _last_child_outcome: StringName = &""


## 内嵌菜单控制器，负责装配副本中静态声明的菜单。
@onready var _controller: MenuController = $MenuController

## 显示当前范围、草稿与确认结果的说明标签。
@onready var _status: Label = $Surface/Body/Status


func _ready() -> void:
	# 原作者节点树位于隐藏的模板库中：不装配、不注册动作、不生成视图。
	# duplicate() 只复制模板自身，不含隐藏的父容器，所以副本的父节点是内嵌视图的宿主。
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.name == TEMPLATE_LIBRARY_NAME:
		return
	if not _controller.is_setup():
		_controller.setup()
	_bind_action(&"publish_root", &"publish_edit_audience", _on_edit_audience)
	_bind_action(&"publish_root", &"publish_return", _on_return_outer)
	_bind_action(&"publish_audience_page", &"publish_audience", _on_cycle_audience)
	_bind_action(&"publish_audience_page", &"publish_apply", _on_apply)
	_bind_action(&"publish_audience_page", &"publish_discard", _on_discard)
	_controller.stack.active_session_changed.connect(_on_active_session_changed)
	_show_root_hint()


## 为指定页面的条目注册可调用动作，失败时报告错误。
func _bind_action(p_page: StringName, p_entry: StringName, p_handler: Callable) -> void:
	if not _controller.context.register_page_action(p_page, p_entry, p_handler):
		push_error("发布工坊：无法注册动作 %s / %s" % [p_page, p_entry])


## 在根层显示当前已保存范围与继续操作的提示。
func _show_root_hint() -> void:
	_status.text = "当前范围：%s。选择「调整可见范围」进入第二层；Esc 从根层退出内嵌。" % _saved


## 外层主菜单：把已保存范围带入草稿，压入本副本自己的第二层。
func _on_edit_audience(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	_draft = _saved
	_returning_from_child = true
	_last_child_outcome = &""
	return MenuResult.push(&"publish_audience_page")


## 第二层：轮换草稿范围并刷新第二层条目显示，不写回已保存范围。
func _on_cycle_audience(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	var next_index: int = (AUDIENCE_OPTIONS.find(_draft) + 1) % AUDIENCE_OPTIONS.size()
	_draft = AUDIENCE_OPTIONS[next_index]
	var session: MenuSession = _controller.stack.get_active_session()
	if session != null:
		session.set_entry_value(&"publish_audience", _draft)
	_status.text = "草稿范围：%s（尚未应用）。继续切换，或选择「确认范围」；取消与 Esc 都会保留已保存范围。" % _draft
	return MenuResult.none()


## 第二层确认：保存草稿并弹出内层子页。
func _on_apply(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	_saved = _draft
	_last_child_outcome = &"confirmed"
	return MenuResult.pop({"confirmed": true, "audience": _saved})


## 第二层取消：丢弃草稿，保留上一次确认的范围。
func _on_discard(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	_draft = _saved
	_last_child_outcome = &"discarded"
	return MenuResult.pop({"confirmed": false, "audience": _saved})


## 内层根正常返回：向外层交出当前已保存范围。
func _on_return_outer(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	var payload: Dictionary[String, Variant] = {"source": SOURCE_NAME, "audience": _saved}
	# 只有本次进入后确实做过「确认 / 取消」选择时才附带子页结果，供外层说明栏展示。
	if _last_child_outcome != &"":
		payload["confirmed"] = _last_child_outcome == &"confirmed"
	return MenuResult.pop(payload)


## 只维护本副本的条目值与状态文字，不操作外层菜单。
func _on_active_session_changed(_p_previous: MenuSession, p_current: MenuSession) -> void:
	if p_current == null or p_current.state == null:
		return
	if p_current.state.page_id == &"publish_audience_page":
		# 每次压入子页都从可见范围选项开始；不要沿用上次退出前停在确认/取消的焦点记忆。
		p_current.set_focus(&"publish_audience")
		p_current.set_entry_value(&"publish_audience", _draft)
		_status.text = "正在调整可见范围：当前草稿「%s」。确认才会保存；取消只丢弃这次草稿。" % _draft
		return
	if p_current.state.page_id == &"publish_root":
		p_current.set_entry_value(&"publish_edit_audience", _saved)
		if _returning_from_child:
			_returning_from_child = false
			match _last_child_outcome:
				&"confirmed":
					_status.text = "已确认修改，当前范围：%s。可再次调整，或带回结果返回外层。" % _saved
				&"discarded":
					_status.text = "已取消修改，保留原范围：%s。可再次调整，或带回结果返回外层。" % _saved
				_:
					_draft = _saved
					_status.text = "已用 Esc 退出子页，未保存草稿；保留原范围：%s。" % _saved
