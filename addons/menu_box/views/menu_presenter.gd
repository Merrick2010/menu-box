@tool
@icon("res://addons/menu_box/icons/menu_presenter.svg")
class_name MenuPresenter
extends Node


##
## 菜单展示器，把 [MenuStack] 的活动会话状态同步到一组条目视图。
##
## 展示器按条目 id 和 kind 保留并排序视图，通过 apply_state 与 set_focused 驱动视图。[br]
## 鼠标悬停和左键点击在路由器允许时交给它处理。[br]
## 被拒绝的操作通过 feedback_requested 交给所有者表现。[br]
## 展示器不改变菜单业务状态，也不负责面板标题、音频或过场动画。
##


## 菜单操作被会话或栈拒绝时发出，供所有者播放音效、抖动或其他反馈。
signal feedback_requested(entry_id: StringName, reason: MenuResult.RejectionReason)


## 承载条目视图的容器。[br]
## 为 null 时展示器只保留空视图集合。
@export var view_container: Control = null

## 可选的条目视图场景。[br]
## 工厂无效时用 instanced 结果代替默认 MenuEntryView。
@export var entry_view_scene: PackedScene = null


## 要绑定并展示的菜单栈。
var stack: MenuStack = null

## 可选的输入路由器，用于把鼠标悬停和左键点击转成菜单意图。
var router: MenuInputRouter = null

## 是否把展示器固定到一个指定会话，而不是跟随栈顶会话。
var _is_pinned: bool = false

## 固定展示的会话，仅在 [member _is_pinned] 为 true 时有效。
var _pinned_session: MenuSession = null

## 可选的条目视图工厂，接收 MenuEntryState 并返回新的 Control。[br]
## 无效时使用默认视图。
var entry_view_factory: Callable = Callable()

## 当前条目 id 到视图实例的映射。
var _views: Dictionary[StringName, Control] = {}

## 当前条目 id 到创建视图时条目 kind 的映射。
var _view_kinds: Dictionary[StringName, StringName] = {}

## 场景预先放在容器中、按 entry id 声明的视图。[br]
## 展示器只采用，不持有其生命周期。
var _scene_views: Dictionary[StringName, Control] = {}

## 场景预放视图声明的可选视图 kind。[br]
## 空 StringName 表示通配。
var _scene_view_kinds: Dictionary[StringName, StringName] = {}

## 当前视图映射中由场景拥有、解除时只能隐藏的条目 id。
var _adopted_ids: Dictionary[StringName, bool] = {}

## 编辑器预览使用的独立会话。[br]
## 为 null 表示当前没有预览。
var _preview_session: MenuSession = null

## 编辑器预览的条目 id 到视图实例映射。
var _preview_views: Dictionary[StringName, Control] = {}

## 编辑器预览映射中创建视图时对应的条目 kind。
var _preview_kinds: Dictionary[StringName, StringName] = {}

## 编辑器预览中来自场景预放、清理时只恢复的条目 id。
var _preview_adopted_ids: Dictionary[StringName, bool] = {}

## 预放视图在进入编辑器预览前的可见性，清理时用于恢复场景。
var _preview_original_visibility: Dictionary[StringName, bool] = {}

## 当前是否正在编辑器预览通道中。
var _is_editor_preview_active: bool = false

## 编辑器预览扫描和挂载视图时使用的容器。
var _preview_container: Control = null


## 绑定菜单栈、可选路由器和容器，并立即为当前活动会话建立视图。[br]
## 重复调用会先断开旧栈并清理旧视图。
func bind(
	p_stack: MenuStack,
	p_router: MenuInputRouter = null,
	p_container: Control = null,
) -> void:
	_is_pinned = false
	_pinned_session = null
	_bind_stack(p_stack, p_router, p_container)


## 绑定菜单栈并把展示器固定在指定会话，其他会话切换时保留当前视图。[br]
## 固定会话为 null 时保持空视图，直到宿主重新绑定。[br]
## 子菜单场景使用本方法让每层展示器只观察自己的会话。
func bind_session(
	p_stack: MenuStack,
	p_session: MenuSession,
	p_router: MenuInputRouter = null,
	p_container: Control = null,
) -> void:
	_is_pinned = true
	_pinned_session = p_session
	_bind_stack(p_stack, p_router, p_container)


## 返回固定展示的会话，未固定时返回 null。
func get_pinned_session() -> MenuSession:
	if not _is_pinned:
		return null
	return _pinned_session


## 判断展示器当前是否固定在指定会话。[br]
## 未固定的展示器始终返回 false。
func is_pinned_to(p_session: MenuSession) -> bool:
	return _is_pinned and _pinned_session == p_session


## 返回展示器实际呈现的会话，固定时忽略栈顶，否则返回栈顶会话。
func get_presented_session() -> MenuSession:
	if _is_pinned:
		return _pinned_session
	if stack == null:
		return null
	return stack.get_active_session()


## 完成旧绑定清理、信号连接与首次视图同步。
func _bind_stack(
	p_stack: MenuStack,
	p_router: MenuInputRouter,
	p_container: Control,
) -> void:
	clear_editor_preview()
	_disconnect_stack()
	_clear_views()
	stack = p_stack
	router = p_router
	view_container = p_container
	_scan_scene_views()
	if stack == null:
		return
	stack.active_session_changed.connect(_on_active_session_changed)
	stack.changed.connect(_on_stack_changed)
	stack.focus_changed.connect(_on_stack_focus_changed)
	stack.action_rejected.connect(_on_stack_action_rejected)
	if get_presented_session() != null:
		_sync_views()


## 断开菜单栈、清理并释放全部视图，同时清除路由器引用。[br]
## 容器引用保留，方便之后重新绑定。
func unbind() -> void:
	clear_editor_preview()
	_disconnect_stack()
	_clear_views()
	stack = null
	router = null
	_is_pinned = false
	_pinned_session = null
	_scene_views.clear()
	_scene_view_kinds.clear()


## 按当前活动会话与容器设置立即重建全部视图。[br]
## 可用于运行时更换了 view_container 或 entry_view_factory 之后。
func refresh() -> void:
	if _is_editor_preview_active:
		var preview_session: MenuSession = _preview_session
		clear_editor_preview()
		preview_session(preview_session)
		return
	_clear_views()
	_scan_scene_views()
	_sync_views()


## 用会话状态驱动编辑器预览，不连接菜单栈，也不绑定鼠标输入。[br]
## 场景预放的视图优先。[br]
## 缺少视图时按工厂、视图场景、默认视图依次创建，新视图不设 owner。[br]
## 重复调用时按条目 id 与 kind 复用预览视图。[br]
## 传 null 等价于 [method clear_editor_preview]。
func preview_session(p_session: MenuSession) -> void:
	if p_session == null:
		clear_editor_preview()
		return
	if (
		_is_editor_preview_active
		and _preview_container == view_container
		and is_instance_valid(_preview_container)
	):
		_preview_session = p_session
		_sync_preview_views()
		return
	clear_editor_preview()
	if view_container == null:
		return
	_is_editor_preview_active = true
	_preview_container = view_container
	_preview_session = p_session
	_scan_scene_views(false)
	for scene_entry_id: StringName in _scene_views.keys():
		var authored: Control = _scene_views.get(scene_entry_id) as Control
		if authored != null:
			_preview_original_visibility[scene_entry_id] = authored.visible
	_sync_preview_views()


## 结束编辑器预览，释放临时视图并恢复预放视图的可见性与独立预览外观。
func clear_editor_preview() -> void:
	if not _is_editor_preview_active:
		_preview_session = null
		return
	for scene_entry_id: StringName in _preview_original_visibility.keys():
		var source_view: Control = _scene_views.get(scene_entry_id) as Control
		if source_view != null and is_instance_valid(source_view):
			source_view.visible = bool(_preview_original_visibility.get(scene_entry_id, true))
	_clear_preview_views()
	_is_editor_preview_active = false
	_preview_session = null
	_preview_container = null
	_scene_views.clear()
	_scene_view_kinds.clear()
	_preview_original_visibility.clear()


## 返回指定条目 id 当前对应的视图。[br]
## 没有时返回 null。
func get_view(p_entry_id: StringName) -> Control:
	if not _views.has(p_entry_id):
		return _preview_views.get(p_entry_id) as Control
	return _views.get(p_entry_id) as Control


## 从当前菜单栈断开本展示器曾连接的全部信号。
func _disconnect_stack() -> void:
	if stack == null:
		return
	if stack.active_session_changed.is_connected(_on_active_session_changed):
		stack.active_session_changed.disconnect(_on_active_session_changed)
	if stack.changed.is_connected(_on_stack_changed):
		stack.changed.disconnect(_on_stack_changed)
	if stack.focus_changed.is_connected(_on_stack_focus_changed):
		stack.focus_changed.disconnect(_on_stack_focus_changed)
	if stack.action_rejected.is_connected(_on_stack_action_rejected):
		stack.action_rejected.disconnect(_on_stack_action_rejected)


## 从条目状态、容器和工厂设置同步全部视图及它们的顺序。
func _sync_views() -> void:
	if stack == null or view_container == null:
		_clear_views()
		return
	var session: MenuSession = get_presented_session()
	if session == null or session.state == null:
		_clear_views()
		return
	var state: MenuState = session.state
	var valid_ids: Dictionary[StringName, bool] = {}
	var display_index: int = 0
	for entry: MenuEntryState in state.entries:
		if valid_ids.has(entry.id):
			continue
		valid_ids[entry.id] = true
		var view: Control = _views.get(entry.id) as Control
		var stored_kind: StringName = _view_kinds.get(entry.id, &"")
		if view != null and stored_kind != entry.kind:
			_remove_view(entry.id)
			view = null
		if view == null:
			view = _create_view(entry, _adopted_ids)
			if view == null:
				continue
			_views[entry.id] = view
			_view_kinds[entry.id] = entry.kind
			view.mouse_entered.connect(_on_view_mouse_entered.bind(entry.id))
			view.gui_input.connect(_on_view_gui_input.bind(entry.id))
			_attach_view(view)
		elif view.get_parent() != view_container:
			_attach_view(view)
		_apply_view_state(view, entry)
		view.visible = entry.is_visible
		_apply_view_focus(view, entry.id == state.focus_id)
		view_container.move_child(view, display_index)
		display_index += 1
	var existing_ids: Array[StringName] = []
	for entry_id: StringName in _views.keys():
		existing_ids.append(entry_id)
	for entry_id: StringName in existing_ids:
		if not valid_ids.has(entry_id):
			_remove_view(entry_id)


## 保证视图挂在展示器当前容器下，必要时先从其他父节点摘除。
func _attach_view(p_view: Control) -> void:
	if view_container == null:
		return
	var parent: Node = p_view.get_parent()
	if parent == view_container:
		return
	if parent != null:
		parent.remove_child(p_view)
	view_container.add_child(p_view)


## 优先采用场景预放视图，其次工厂、视图场景，最后回退为默认 MenuEntryView。
func _create_view(
	p_entry: MenuEntryState,
	p_adopted_ids: Dictionary[StringName, bool],
) -> Control:
	if _scene_views.has(p_entry.id):
		var authored: Control = _scene_views.get(p_entry.id) as Control
		var authored_kind: StringName = _scene_view_kinds.get(p_entry.id, &"")
		if (
			authored != null
			and is_instance_valid(authored)
			and authored.get_parent() == view_container
			and (authored_kind.is_empty() or authored_kind == p_entry.kind)
		):
			p_adopted_ids[p_entry.id] = true
			return authored
	if entry_view_factory.is_valid():
		var created: Variant = entry_view_factory.call(p_entry)
		if created is Control:
			return created as Control
	if entry_view_scene != null:
		var instance: Node = entry_view_scene.instantiate()
		if instance is Control:
			return instance as Control
		if instance != null:
			instance.free()
		push_warning("MenuPresenter.entry_view_scene 的根节点不是 Control，已回退默认视图。")
	return MenuEntryView.new()


## 若视图实现了 apply_state，就把最新条目状态交给它刷新显示内容。
func _apply_view_state(p_view: Control, p_entry: MenuEntryState) -> void:
	if p_view.has_method("apply_state"):
		p_view.call("apply_state", p_entry)


## 若视图实现了 set_focused，就更新其焦点外观。
func _apply_view_focus(p_view: Control, p_focused: bool) -> void:
	if p_view.has_method("set_focused"):
		p_view.call("set_focused", p_focused)


## 从容器和映射移除一个视图。[br]
## 场景预放视图只隐藏，自有视图延后释放。
func _remove_view(p_entry_id: StringName) -> void:
	var view: Control = _views.get(p_entry_id) as Control
	_views.erase(p_entry_id)
	_view_kinds.erase(p_entry_id)
	var is_adopted: bool = _adopted_ids.has(p_entry_id)
	_adopted_ids.erase(p_entry_id)
	if view == null or not is_instance_valid(view):
		return
	_disconnect_view(view, p_entry_id)
	if is_adopted:
		view.visible = false
		_apply_view_focus(view, false)
		return
	var parent: Node = view.get_parent()
	if parent != null:
		parent.remove_child(view)
	view.queue_free()


## 断开展示器为指定条目视图绑定的鼠标信号。[br]
## 场景预放视图之后仍可重新采用。
func _disconnect_view(p_view: Control, p_entry_id: StringName) -> void:
	var hover_handler: Callable = _on_view_mouse_entered.bind(p_entry_id)
	if p_view.mouse_entered.is_connected(hover_handler):
		p_view.mouse_entered.disconnect(hover_handler)
	var input_handler: Callable = _on_view_gui_input.bind(p_entry_id)
	if p_view.gui_input.is_connected(input_handler):
		p_view.gui_input.disconnect(input_handler)


## 扫描容器直接子节点中带 entry id 和 apply_state 的预放视图。[br]
## [param p_hide] 为 true 时先隐藏待采用。[br]
## 编辑器预览传 false 以保留场景可见性。
func _scan_scene_views(p_hide: bool = true) -> void:
	_scene_views.clear()
	_scene_view_kinds.clear()
	if view_container == null:
		return
	for child: Node in view_container.get_children():
		if not (child is Control):
			continue
		var view: Control = child as Control
		if not view.has_method("get_entry_id") or not view.has_method("apply_state"):
			continue
		var id_value: Variant = view.call("get_entry_id")
		if not (id_value is StringName or id_value is String):
			continue
		var scene_entry_id: StringName = StringName(str(id_value))
		if scene_entry_id.is_empty() or _scene_views.has(scene_entry_id):
			continue
		_scene_views[scene_entry_id] = view
		if view.has_method("get_view_kind"):
			_scene_view_kinds[scene_entry_id] = StringName(str(view.call("get_view_kind")))
		if p_hide:
			view.visible = false


## 清空全部已跟踪视图。
func _clear_views() -> void:
	var existing_ids: Array[StringName] = []
	for entry_id: StringName in _views.keys():
		existing_ids.append(entry_id)
	for entry_id: StringName in existing_ids:
		_remove_view(entry_id)


## 仅根据编辑器预览会话同步视图。[br]
## 不连接鼠标信号，也不修改菜单状态。
func _sync_preview_views() -> void:
	if not _is_editor_preview_active or _preview_session == null:
		_clear_preview_views()
		return
	var state: MenuState = _preview_session.state
	if state == null or _preview_container == null or not is_instance_valid(_preview_container):
		_clear_preview_views()
		return
	var valid_ids: Dictionary[StringName, bool] = {}
	var display_index: int = 0
	for entry: MenuEntryState in state.entries:
		if valid_ids.has(entry.id):
			continue
		valid_ids[entry.id] = true
		var view: Control = _preview_views.get(entry.id) as Control
		if view != null and not is_instance_valid(view):
			_preview_views.erase(entry.id)
			_preview_kinds.erase(entry.id)
			view = null
		var stored_kind: StringName = _preview_kinds.get(entry.id, &"")
		if view != null and stored_kind != entry.kind:
			_remove_preview_view(entry.id)
			view = null
		if view == null:
			view = _create_view(entry, _preview_adopted_ids)
			if view == null:
				continue
			_preview_views[entry.id] = view
			_preview_kinds[entry.id] = entry.kind
			_attach_view(view)
		elif view.get_parent() != _preview_container:
			_attach_view(view)
		_apply_view_state(view, entry)
		view.visible = entry.is_visible
		_apply_view_focus(view, entry.id == state.focus_id)
		_preview_container.move_child(view, display_index)
		display_index += 1
	var preview_ids: Array[StringName] = []
	for entry_id: StringName in _preview_views.keys():
		preview_ids.append(entry_id)
	for entry_id: StringName in preview_ids:
		if not valid_ids.has(entry_id):
			_remove_preview_view(entry_id)
	for entry_id: StringName in _scene_views.keys():
		if _preview_adopted_ids.has(entry_id):
			continue
		var authored: Control = _scene_views.get(entry_id) as Control
		if authored != null and is_instance_valid(authored):
			authored.visible = false


## 从编辑器预览映射移除一个视图。[br]
## 预放视图恢复原状，临时视图释放。
func _remove_preview_view(p_entry_id: StringName) -> void:
	var view: Control = _preview_views.get(p_entry_id) as Control
	_preview_views.erase(p_entry_id)
	_preview_kinds.erase(p_entry_id)
	var is_adopted: bool = _preview_adopted_ids.has(p_entry_id)
	_preview_adopted_ids.erase(p_entry_id)
	if view == null or not is_instance_valid(view):
		return
	if is_adopted:
		view.visible = _preview_original_visibility.get(p_entry_id, true)
		if view.has_method("show_editor_preview"):
			view.call("show_editor_preview")
		else:
			_apply_view_focus(view, false)
		return
	var parent: Node = view.get_parent()
	if parent != null:
		parent.remove_child(view)
	view.queue_free()


## 清空编辑器预览的全部视图映射。
func _clear_preview_views() -> void:
	var preview_ids: Array[StringName] = []
	for entry_id: StringName in _preview_views.keys():
		preview_ids.append(entry_id)
	for entry_id: StringName in preview_ids:
		_remove_preview_view(entry_id)


## 活动会话变化时清掉旧会话的视图，再为新会话重新建立视图。
func _on_active_session_changed(
	_p_previous_session: MenuSession,
	_p_current_session: MenuSession,
) -> void:
	if _is_pinned:
		if _p_current_session == _pinned_session:
			_sync_views()
		return
	_clear_views()
	_sync_views()


## 活动会话的通用状态变化到达时，按最新状态校对视图。
func _on_stack_changed() -> void:
	if _is_pinned:
		if stack == null or stack.get_active_session() != _pinned_session:
			return
	_sync_views()


## 焦点变化时只更新旧焦点与新焦点视图的焦点外观，不重建视图。
func _on_stack_focus_changed(
	p_previous_id: StringName,
	p_current_id: StringName,
) -> void:
	if _is_pinned:
		if stack == null or stack.get_active_session() != _pinned_session:
			return
	var previous_view: Control = get_view(p_previous_id)
	if previous_view != null:
		_apply_view_focus(previous_view, false)
	var current_view: Control = get_view(p_current_id)
	if current_view != null:
		_apply_view_focus(current_view, true)


## 把会话或栈的操作拒绝转成供所有者表现的反馈信号。
func _on_stack_action_rejected(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> void:
	if _is_pinned:
		if stack == null or stack.get_active_session() != _pinned_session:
			return
	feedback_requested.emit(p_entry_id, p_reason)


## 鼠标进入可见条目视图时，通过路由器请求聚焦该条目。
func _on_view_mouse_entered(p_entry_id: StringName) -> void:
	if _is_pinned:
		if stack == null or stack.get_active_session() != _pinned_session:
			return
	if router == null or not router.mouse_input_enabled:
		return
	var view: Control = get_view(p_entry_id)
	if view == null or not view.visible:
		return
	router.focus_entry(p_entry_id)


## 左键按下可见条目视图时先消费事件，再通过路由器请求激活该条目。
func _on_view_gui_input(p_event: InputEvent, p_entry_id: StringName) -> void:
	if _is_pinned:
		if stack == null or stack.get_active_session() != _pinned_session:
			return
	if router == null or not router.mouse_input_enabled:
		return
	if not (p_event is InputEventMouseButton):
		return
	var mouse_event: InputEventMouseButton = p_event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	var view: Control = get_view(p_entry_id)
	if view == null or not view.visible:
		return
	if view.is_inside_tree():
		view.accept_event()
	router.activate_entry(p_entry_id)
