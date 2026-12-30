@tool
@icon("res://addons/menu_box/icons/menu_entry_view.svg")
class_name MenuEntryViewEmbedded
extends MenuEntryView


##
## 在菜单条目中承载真实 Control 子场景的通用视图。
##
## 默认确认后进入：外层先浏览同级条目，确认或点击当前条目后才创建内层菜单。[br]
## 进入后把外层路由的意图转发给内层 MenuController，外层栈暂停处理。[br]
## 内层根页面显式返回后恢复外层焦点，不自动弹出外层页面。[br]
## 场景来自 PackedScene 或既有节点，外观由条目、页面、项目三层配置决定。
##


## 内层根菜单显式返回时发出，供所有者刷新外层或决定是否再返回上一层。[br]
## [param p_entry_id] 是承载本次内嵌内容的外层条目标识。[br]
## [param p_return_value] 是内层返回携带的数据。[br]
## [param p_cancelled] 为 true 表示取消返回，否则为正常返回。
signal embedded_returned(p_entry_id: StringName, p_return_value: Variant, p_cancelled: bool)


## 内层内容与焦点高亮所在的宿主，归本视图所有。
var _host: Control = null

## 当前内嵌内容根节点。折叠后可能为 null，除非关闭每次重建。
var _embedded_root: Control = null

## 当前实例的内层控制器和内层路由器。
var _inner_controller: MenuController = null

## 当前实例的内层路由器。
var _inner_router: MenuInputRouter = null

## 当前绑定的外层路由器，由展示器传入。
var _outer_router: MenuInputRouter = null

## 当前生效的配置，由最具体层合并而来。
var _effective_scene: PackedScene = null

## 条目直接提供的既有节点来源，优先级高于场景资源。
var _effective_source: Control = null

## 内层高亮目标相对根节点的路径。
var _effective_target: NodePath = NodePath("")

## 最具体层提供的自定义外层高亮样式。
var _effective_focus_style: StyleBox = null

## 内层接管期间保留在外层槽位上的弱高亮样式。
var _effective_active_outer_style: StyleBox = null

## 自动强调内层焦点控件的样式，非空时启用动态焦点跟随。
var _effective_inner_focus_style: StyleBox = null

## 合并后的规则，写入简单值便于运行时查询。
var _rule_highlight_whole: bool = true

## 是否优先采用皮肤提供的聚焦面板。
var _rule_use_skin: bool = true

## 是否暂停外层菜单并接管意图。
var _rule_pause_outer: bool = true

## 合并后的进入方式。确认后进入时才注册待机拦截器，聚焦进入时随焦点展开。
var _rule_activation_mode: MenuEmbeddedConfig.ActivationMode = (
	MenuEmbeddedConfig.ActivationMode.ON_CONFIRM
)

## 每次重新进入是否重建内嵌实例。
var _rule_recreate: bool = true

## 禁用条目是否显示不同的内嵌外观。
var _rule_disabled_enabled: bool = false

## 禁用外观的最终乘法颜色。
var _rule_disabled_color: Color = Color.WHITE

## 禁用颜色是否只应用于指定路径。
var _rule_disabled_selected_only: bool = false

## 需要单独变色的内嵌节点路径。
var _rule_disabled_paths: Array[NodePath] = []

## 是否正在与内层交互。
var _is_embedded_active: bool = false

## 内层路由是否已经由外层拦截器接管，避免重复注册。
var _is_interceptor_added: bool = false

## 当前高亮是否交给外层面板绘制。
var _uses_outer_panel: bool = false

## 指定目标上的高亮层，归本视图所有并随目标释放。
var _focus_overlay: Panel = null

## 当前内层焦点控件上的动态高亮层，归本视图所有并随目标释放。
var _inner_focus_overlay: Panel = null

## 动态高亮层当前跟随的控件。
var _inner_overlay_target: Control = null

## 是否已经排队等待下一次延迟刷新内层高亮。
var _inner_refresh_queued: bool = false

## 指定目标原始面板样式，用于移除临时高亮。
var _overlay_target: Control = null

## 子控件原始鼠标过滤，用于折叠时拦截点击。
var _pointer_filters: Dictionary[int, int] = {}

## 禁用前的原始 modulate，用于恢复。
var _modulates: Dictionary[int, Color] = {}

## 合并后的外层变暗浓度，0 表示不处理。
var _effective_dim_outer: float = 0.0

## 外层同级视图在变暗前的原始 modulate。
var _outer_dim_modulates: Dictionary[int, Color] = {}


## 创建透明的外层容器与内容宿主。
func _init() -> void:
	super()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_host = Control.new()
	_host.name = "EmbeddedContentHost"
	_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_host)


## 离开场景树时移除对外层路由的拦截并释放内层连接。
func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	_restore_outer_dimension()
	_detach_interceptor()
	_disconnect_inner_signals()
	if _inner_router != null and is_instance_valid(_inner_router):
		if _inner_router.intent_processed.is_connected(_on_inner_intent_processed):
			_inner_router.intent_processed.disconnect(_on_inner_intent_processed)


## 跟随目标控件在容器排版或父级移动后的实际矩形，[br]
## 首次激活时控件尚未完成布局，独立画布层必须逐帧校正而不是只依赖尺寸变化。
func _process(_p_delta: float) -> void:
	if _inner_focus_overlay != null and is_instance_valid(_inner_focus_overlay):
		_sync_inner_focus_overlay_geometry()


## 由展示器绑定外层输入路由器，重复绑定会先解绑旧路由器。[br]
## [param p_router] 可以为 null，表示没有可转发的输入来源。
func bind_router(p_router: MenuInputRouter) -> void:
	if _outer_router == p_router:
		_sync_outer_interceptor_registration()
		return
	if _is_interceptor_added and _outer_router != null:
		_outer_router.remove_intent_interceptor(_is_outer_intent_intercepted)
	_is_interceptor_added = false
	_outer_router = p_router
	_sync_outer_interceptor_registration()


## 返回当前内嵌内容根节点，尚未创建或已释放时为 null。[br]
## 用于读取内层状态或调试，不要用它绕过内层控制器直接改菜单。
func get_embedded_root() -> Control:
	return _embedded_root


## 返回当前内层菜单控制器。内容尚未创建或没有控制器时为 null。
func get_inner_controller() -> MenuController:
	return _inner_controller


## 当前是否处于内层交互状态，外层方向与确认意图是否被接管取决于此值。
func is_embedded_active() -> bool:
	return _is_embedded_active


## 读取本次快照中的配置继承层。总是按全局、页面、条目从通用到具体排列。
func _build_layers() -> Array[MenuEmbeddedConfig]:
	var layers: Array[MenuEmbeddedConfig] = []
	var global_config: MenuEmbeddedConfig = MenuEmbeddedConfig.get_project_config()
	if global_config != null:
		layers.append(global_config)
	if _view_state != null:
		var page_config: Variant = _view_state.metadata.get(&"embedded_page_config")
		if page_config is MenuEmbeddedConfig and page_config != global_config:
			layers.append(page_config as MenuEmbeddedConfig)
		var entry_config: Variant = _view_state.metadata.get(&"embedded_config")
		if entry_config is MenuEmbeddedConfig and entry_config != global_config:
			layers.append(entry_config as MenuEmbeddedConfig)
	return layers


## 读取最具体的非空字符串路径。空路径不会遮住上层配置。
func _resolve_path(p_layers: Array[MenuEmbeddedConfig]) -> NodePath:
	for index: int in range(p_layers.size() - 1, -1, -1):
		var value: Variant = p_layers[index].get("focus_target_path")
		if value is NodePath and not (value as NodePath).is_empty():
			return value as NodePath
	return NodePath("")


## 读取最具体的非空关注点样式或负值变暗参数。
func _resolve_non_null(p_layers: Array[MenuEmbeddedConfig], p_property: StringName) -> Variant:
	for index: int in range(p_layers.size() - 1, -1, -1):
		var value: Variant = p_layers[index].get(p_property)
		if value != null and (not value is float or float(value) >= 0.0):
			if value is NodePath and (value as NodePath).is_empty():
				continue
			return value
	return null


## 应用状态前先读取并保存生效规则，再折叠上一份内容并按需创建新实例。
## [param p_state] 是最新外层快照，由基类保证非空。
func _render_entry_view(p_state: MenuEntryViewState) -> void:
	_apply_config(p_state)
	if Engine.is_editor_hint():
		_refresh_visuals()
		return
	var can_interact: bool = _is_focused and p_state.visible and _is_enabled
	if can_interact and not _is_embedded_active \
			and _rule_activation_mode == MenuEmbeddedConfig.ActivationMode.ON_FOCUS:
		_activate_embedded()
	elif not can_interact and _is_embedded_active:
		_fold_embedded()
	_refresh_visuals()


## 重新解析三层配置并写入当前有效字段，不立即创建节点。
func _apply_config(p_state: MenuEntryViewState) -> void:
	var layers: Array[MenuEmbeddedConfig] = _build_layers()
	_effective_scene = null
	var source_value: Variant = p_state.metadata.get(&"embedded_source")
	if source_value is Control and is_instance_valid(source_value):
		_effective_source = source_value as Control
	_effective_target = _resolve_path(layers)
	var style_value: Variant = _resolve_non_null(layers, &"focus_style")
	_effective_focus_style = style_value as StyleBox if style_value is StyleBox else null
	var active_outer_value: Variant = _resolve_non_null(layers, &"active_outer_style")
	_effective_active_outer_style = (
		active_outer_value as StyleBox if active_outer_value is StyleBox else null
	)
	var inner_focus_value: Variant = _resolve_non_null(layers, &"inner_focus_style")
	_effective_inner_focus_style = (
		inner_focus_value as StyleBox if inner_focus_value is StyleBox else null
	)
	var scene_value: Variant = _resolve_non_null(layers, &"scene")
	_effective_scene = scene_value as PackedScene if scene_value is PackedScene else null
	_rule_highlight_whole = MenuEmbeddedConfig.is_toggle_enabled(
		layers, &"override_highlight_whole_option", &"highlight_whole_option", true)
	_rule_use_skin = MenuEmbeddedConfig.is_toggle_enabled(
		layers, &"override_use_skin_highlight", &"use_skin_highlight", true)
	_rule_pause_outer = MenuEmbeddedConfig.is_toggle_enabled(
		layers, &"override_pause_outer", &"pause_outer", true)
	_rule_activation_mode = MenuEmbeddedConfig.resolve_activation_mode(layers)
	_rule_recreate = MenuEmbeddedConfig.is_toggle_enabled(
		layers, &"override_recreate_on_enter", &"recreate_on_enter", true)
	_rule_disabled_enabled = MenuEmbeddedConfig.is_toggle_enabled(
		layers, &"override_disabled_appearance", &"disabled_appearance", true)
	_rule_disabled_selected_only = MenuEmbeddedConfig.is_toggle_enabled(
		layers, &"override_disabled_paths", &"disabled_selected_only", false)
	_rule_disabled_paths.clear()
	for index: int in range(layers.size() - 1, -1, -1):
		if layers[index].override_disabled_paths:
			_rule_disabled_paths = layers[index].disabled_paths.duplicate()
			break
	_rule_disabled_color = Color.WHITE
	var has_disabled_override: bool = false
	for index: int in range(layers.size() - 1, -1, -1):
		if layers[index].override_disabled_modulate:
			_rule_disabled_color = layers[index].disabled_modulate
			has_disabled_override = true
			break
	if not has_disabled_override and _skin_style != null:
		_rule_disabled_color = _skin_style.disabled_modulate
	_effective_dim_outer = 0.0
	for index: int in range(layers.size() - 1, -1, -1):
		var dim_value: float = layers[index].dim_outer
		if dim_value >= 0.0:
			_effective_dim_outer = clampf(dim_value, 0.0, 1.0)
			break


## 进入内层：按需创建实例、绑定内层路由并安装外层拦截器。
func _activate_embedded() -> void:
	if _embedded_root == null or not is_instance_valid(_embedded_root):
		_create_instance()
	if _embedded_root == null:
		return
	_is_embedded_active = _inner_router != null and is_instance_valid(_inner_router)
	_restore_pointer_filters()
	if _inner_router != null:
		_inner_router.set_process_unhandled_input(false)
		if _outer_router != null:
			_inner_router.mouse_input_enabled = _outer_router.mouse_input_enabled
	_sync_outer_interceptor_registration()
	_apply_outer_dimension()


## 折叠内层并恢复外层操作。配置为每次重建时释放旧实例，下次进入重新创建。
func _fold_embedded() -> void:
	_is_embedded_active = false
	_restore_outer_dimension()
	_sync_outer_interceptor_registration()
	_suppress_pointer_subtree(_embedded_root)
	if _rule_recreate:
		_dispose_instance()


## 释放当前内嵌实例与内部引用。
func _dispose_instance() -> void:
	_detach_interceptor()
	_disconnect_inner_signals()
	_restore_outer_dimension()
	_clear_focus_overlay()
	_clear_inner_focus_overlay()
	_restore_modulates()
	_embedded_root = null
	_inner_controller = null
	_inner_router = null
	_pointer_filters.clear()
	_modulates.clear()
	if _host != null:
		for child: Node in _host.get_children():
			_host.remove_child(child)
			child.queue_free()


## 从 PackedScene 或既有 Control 创建独立实例，并找到其中的 MenuController。
func _create_instance() -> void:
	if _embedded_root != null and is_instance_valid(_embedded_root):
		return
	var created: Control = null
	if _effective_source != null and is_instance_valid(_effective_source):
		var copy: Node = _effective_source.duplicate()
		if copy is Control:
			created = copy as Control
		elif copy != null:
			copy.free()
	elif _effective_scene != null:
		var instance: Node = _effective_scene.instantiate()
		if instance is Control:
			created = instance as Control
		elif instance != null:
			instance.free()
	if created == null:
		push_warning("MenuEntryViewEmbedded 需要 Control 根的场景或来源节点。")
		return
	_embedded_root = created
	_embedded_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_embedded_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_host.add_child(_embedded_root)
	_embedded_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cache_pointer_filters(_embedded_root)
	_cache_modulates(_embedded_root)
	_inner_controller = _find_controller(_embedded_root)
	if _inner_controller != null:
		if not _inner_controller.is_setup():
			_inner_controller.setup()
		_inner_router = _inner_controller.router
		if _inner_router != null:
			_inner_router.intent_processed.connect(_on_inner_intent_processed)
		var inner_stack: MenuStack = _inner_controller.stack
		if inner_stack != null:
			inner_stack.focus_changed.connect(_on_inner_focus_changed)
			inner_stack.active_session_changed.connect(_on_inner_session_changed)


## 解除对内层栈信号的监听，保留内容实例与展示器自己的连接。
func _disconnect_inner_signals() -> void:
	if _inner_controller == null or not is_instance_valid(_inner_controller):
		return
	var inner_stack: MenuStack = _inner_controller.stack
	if inner_stack == null:
		return
	if inner_stack.focus_changed.is_connected(_on_inner_focus_changed):
		inner_stack.focus_changed.disconnect(_on_inner_focus_changed)
	if inner_stack.active_session_changed.is_connected(_on_inner_session_changed):
		inner_stack.active_session_changed.disconnect(_on_inner_session_changed)


## 内层焦点变化后延迟重绘强调层，确保新的内层视图已经同步。
func _on_inner_focus_changed(_p_previous: StringName, _p_current: StringName) -> void:
	_queue_inner_focus_refresh()


## 内层压栈或弹栈后同样刷新，使强调层跟随新页面的初始焦点。
func _on_inner_session_changed(_p_previous: MenuSession, _p_current: MenuSession) -> void:
	_queue_inner_focus_refresh()


## 合并同帧多次焦点变化，只安排一次延迟刷新。
func _queue_inner_focus_refresh() -> void:
	if not _is_embedded_active:
		return
	if _inner_refresh_queued:
		return
	_inner_refresh_queued = true
	_flush_inner_focus_refresh.call_deferred()


## 在当前内层焦点已经落到受管视图后更新强调层。
func _flush_inner_focus_refresh() -> void:
	_inner_refresh_queued = false
	if not is_inside_tree() or not _is_embedded_active:
		return
	_refresh_visuals()


## 在创建的内容树中寻找第一个 MenuController。
func _find_controller(p_node: Node) -> MenuController:
	if p_node is MenuController:
		return p_node as MenuController
	for child: Node in p_node.get_children():
		var found: MenuController = _find_controller(child)
		if found != null:
			return found
	return null


## 安装拦截器失败后允许下一次重新尝试。
func _detach_interceptor() -> void:
	if _outer_router != null and _is_interceptor_added:
		_outer_router.remove_intent_interceptor(_is_outer_intent_intercepted)
	_is_interceptor_added = false


## 根据焦点、启用状态和进入方式维护外层拦截器。[br]
## 确认后进入时即使仍在待机也要监听当前条目的确认或点击。[br]
## 仅聚焦进入时只有已经接管才注册，关闭暂停后不再接管后续方向键。
func _sync_outer_interceptor_registration() -> void:
	if _outer_router == null or _view_state == null or not _view_state.visible \
			or not _is_focused or not _is_enabled:
		_detach_interceptor()
		return
	var should_intercept: bool = false
	if _is_embedded_active:
		should_intercept = _rule_pause_outer and _inner_router != null \
				and is_instance_valid(_inner_router)
	else:
		should_intercept = (
			_rule_activation_mode == MenuEmbeddedConfig.ActivationMode.ON_CONFIRM
		)
	if should_intercept and not _is_interceptor_added:
		_outer_router.add_intent_interceptor(_is_outer_intent_intercepted)
		_is_interceptor_added = true
	elif not should_intercept and _is_interceptor_added:
		_detach_interceptor()


## 外层路由器的拦截回调。内层接管期间消费全部意图并同步转发，[br]
## 避免同一按键同时改变内层与外层焦点。待机时只接管进入当前条目的确认与点击。[br]
## 没有内层路由器时不消费，由外层照常处理。
func _is_outer_intent_intercepted(p_intent: MenuIntent) -> bool:
	if not is_instance_valid(self) or not _is_enabled or not _is_focused \
			or _view_state == null or not _view_state.visible or p_intent == null:
		return false
	if _is_embedded_active:
		if not _rule_pause_outer:
			return false
		if _inner_router == null or not is_instance_valid(_inner_router):
			return false
		if _outer_router != null:
			_inner_router.mouse_input_enabled = _outer_router.mouse_input_enabled
		_inner_router.route_intent(p_intent)
		return true
	if _rule_activation_mode != MenuEmbeddedConfig.ActivationMode.ON_CONFIRM:
		return false
	var is_confirm: bool = p_intent.kind == MenuIntent.Kind.CONFIRM
	var is_self_click: bool = p_intent.kind == MenuIntent.Kind.ACTIVATE \
			and p_intent.entry_id == entry_id
	if not is_confirm and not is_self_click:
		return false
	_activate_embedded()
	if not _is_embedded_active:
		_refresh_visuals()
		_sync_outer_interceptor_registration()
		return false
	_refresh_visuals()
	return true


## 内层顶层显式返回时结束本次嵌入交互，不让返回指令冒泡到暂停的外层栈。[br]
## 内层仍有父页面时正常的压栈弹栈由内层栈自己完成。
func _on_inner_intent_processed(
	_p_intent: MenuIntent,
	p_result: MenuResult,
	p_previous_session: MenuSession,
	_p_previous_entry: MenuEntryState,
) -> void:
	if not _is_embedded_active or p_result == null:
		return
	if p_result.kind != MenuResult.Kind.POP and p_result.kind != MenuResult.Kind.CANCEL_REQUESTED:
		return
	if _inner_controller == null:
		return
	var inner_stack: MenuStack = _inner_controller.stack
	if inner_stack.get_depth() > 1 or inner_stack.get_active_session() != p_previous_session:
		return
	var cancelled: bool = p_result.kind == MenuResult.Kind.CANCEL_REQUESTED
	_fold_embedded()
	_refresh_visuals()
	embedded_returned.emit(entry_id, p_result.return_value, cancelled)


## 记录内容树原始鼠标过滤，并递归保存以便恢复。
func _cache_pointer_filters(p_node: Node) -> void:
	if p_node is Control:
		_pointer_filters[p_node.get_instance_id()] = (p_node as Control).mouse_filter
	for child: Node in p_node.get_children():
		_cache_pointer_filters(child)


## 折叠时让内层内容不再抢鼠标，点击会回到外层条目。
func _suppress_pointer_subtree(p_node: Control) -> void:
	if p_node == null or not is_instance_valid(p_node):
		return
	if p_node != _embedded_root:
		p_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in p_node.get_children():
		if child is Control:
			_suppress_pointer_subtree(child as Control)


## 展开时恢复内容树中仍然有效的原始鼠标过滤。
func _restore_pointer_filters() -> void:
	if _embedded_root != null and _pointer_filters.has(_embedded_root.get_instance_id()):
		_embedded_root.mouse_filter = _pointer_filters[_embedded_root.get_instance_id()] as int
	_restore_filter_children(_embedded_root)


## 递归恢复子控件的鼠标过滤。
func _restore_filter_children(p_node: Node) -> void:
	for child: Node in p_node.get_children():
		if child is Control and _pointer_filters.has(child.get_instance_id()):
			(child as Control).mouse_filter = _pointer_filters[child.get_instance_id()] as int
		_restore_filter_children(child)


## 保存内容树所有 Control 的原始 modulate。
func _cache_modulates(p_node: Node) -> void:
	if p_node is Control:
		_modulates[p_node.get_instance_id()] = (p_node as Control).modulate
	for child: Node in p_node.get_children():
		_cache_modulates(child)


## 恢复 disabled 之外的原始 modulate，保留当前实例。
func _restore_modulates() -> void:
	if _embedded_root == null or not is_instance_valid(_embedded_root):
		return
	_apply_base_modulates(_embedded_root)


## 递归恢复原始颜色。
func _apply_base_modulates(p_node: Node) -> void:
	if p_node is Control and _modulates.has(p_node.get_instance_id()):
		(p_node as Control).modulate = _modulates[p_node.get_instance_id()] as Color
	for child: Node in p_node.get_children():
		_apply_base_modulates(child)


## 刷新面板、指定目标高亮、禁用外观与内层可用性。
func _refresh_visuals() -> void:
	_clear_focus_overlay()
	_clear_inner_focus_overlay()
	if _embedded_root != null and is_instance_valid(_embedded_root):
		_restore_modulates()
		if _rule_disabled_enabled and not _is_enabled:
			_apply_disabled_modulates()
	_refresh_outer_panel()
	if not Engine.is_editor_hint() and _inner_controller != null \
			and is_instance_valid(_inner_controller):
		if _inner_router != null:
			_inner_router.enabled = _is_embedded_active and _is_enabled \
					and _view_state != null and _view_state.enabled
	_apply_outer_dimension()
	_refresh_inner_focus_overlay()
	if not Engine.is_editor_hint():
		_sync_outer_interceptor_registration()


## 按当前浓度变暗同级的外层条目视图，不改动内嵌内容自身。[br]
## 未处于内层交互、浓度为 0 或没有父容器时只恢复先前改动的视图。
func _apply_outer_dimension() -> void:
	_restore_outer_dimension()
	if not _is_embedded_active or _effective_dim_outer <= 0.0:
		return
	var container: Node = get_parent()
	if container == null:
		return
	var factor: Color = Color(1.0, 1.0, 1.0, 1.0 - _effective_dim_outer)
	for sibling: Node in container.get_children():
		if sibling == self or not sibling is Control:
			continue
		var target: Control = sibling as Control
		_outer_dim_modulates[target.get_instance_id()] = target.modulate
		target.modulate = target.modulate * factor


## 恢复被 [method _apply_outer_dimension] 修改过的同级视图颜色。
func _restore_outer_dimension() -> void:
	for target_id: int in _outer_dim_modulates.keys():
		var target: Variant = instance_from_id(target_id)
		if target is Control and is_instance_valid(target):
			(target as Control).modulate = _outer_dim_modulates[target_id] as Color
	_outer_dim_modulates.clear()


## 选择并应用整个外层面板的高亮。
func _refresh_outer_panel() -> void:
	_uses_outer_panel = false
	if _is_focused and _is_enabled:
		if _is_layered_highlight_active():
			var outer_style: StyleBox = _effective_active_outer_style
			if outer_style == null:
				outer_style = _make_fallback_outer_style()
			add_theme_stylebox_override("panel", outer_style)
			_uses_outer_panel = true
			return
		var target: Control = _find_target(_effective_target)
		if target != null and not _rule_highlight_whole:
			_install_focus_overlay(target)
			remove_theme_stylebox_override("panel")
			return
		if target == null and not _rule_highlight_whole:
			remove_theme_stylebox_override("panel")
			return
		if target != null:
			remove_theme_stylebox_override("panel")
			_install_focus_overlay(target)
			return
		var selected_style: StyleBox = _choose_focus_style()
		if selected_style != null:
			add_theme_stylebox_override("panel", selected_style)
			_uses_outer_panel = true
		return
	remove_theme_stylebox_override("panel")


## 当前是否应把外层弱高亮与内层动态强调分开绘制。
func _is_layered_highlight_active() -> bool:
	return _is_embedded_active and (
		_rule_activation_mode == MenuEmbeddedConfig.ActivationMode.ON_CONFIRM
		or _effective_active_outer_style != null
		or _effective_inner_focus_style != null
	)


## 在真实内层焦点控件上叠加动态强调层，不占用该控件的输入焦点。
func _refresh_inner_focus_overlay() -> void:
	_clear_inner_focus_overlay()
	if not _is_focused or not _is_enabled or not _is_layered_highlight_active() \
			or _inner_router == null:
		return
	var target: Control = _find_inner_focus_target()
	if target == null:
		return
	var selected_style: StyleBox = _effective_inner_focus_style
	if selected_style == null:
		selected_style = _choose_focus_style()
	_inner_focus_overlay = Panel.new()
	_inner_focus_overlay.name = "MenuEmbeddedInnerFocusOverlay"
	_inner_focus_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inner_focus_overlay.focus_mode = Control.FOCUS_NONE
	_inner_focus_overlay.add_theme_stylebox_override("panel", selected_style)
	target.add_child(_inner_focus_overlay)
	# Container 会重新布局普通子控件，独立画布坐标才能覆盖完整内容区与内边距。
	_inner_focus_overlay.top_level = true
	_inner_overlay_target = target
	_sync_inner_focus_overlay_geometry()
	target.item_rect_changed.connect(_on_inner_overlay_target_geometry_changed)


## 让动态强调层覆盖当前目标控件的完整矩形，包括样式占用的内边距。
func _sync_inner_focus_overlay_geometry() -> void:
	if _inner_focus_overlay == null or not is_instance_valid(_inner_focus_overlay):
		return
	if _inner_overlay_target == null or not is_instance_valid(_inner_overlay_target):
		return
	_inner_focus_overlay.global_position = _inner_overlay_target.global_position
	_inner_focus_overlay.size = _inner_overlay_target.size


## 内层控件因容器排列改变位置或尺寸时同步强调层边界。
func _on_inner_overlay_target_geometry_changed() -> void:
	_sync_inner_focus_overlay_geometry()


## 返回内层当前焦点对应的受管视图，仅接受当前嵌入根之内的控件。
func _find_inner_focus_target() -> Control:
	if _embedded_root == null or not is_instance_valid(_embedded_root) \
			or _inner_controller == null or not is_instance_valid(_inner_controller):
		return null
	var inner_stack: MenuStack = _inner_controller.stack
	if inner_stack == null:
		return null
	var active_session: MenuSession = inner_stack.get_active_session()
	if active_session == null or active_session.state == null:
		return null
	var inner_presenter: MenuPresenter = _inner_controller.presenter
	if inner_presenter == null:
		return null
	var view: Control = inner_presenter.get_view(active_session.state.focus_id)
	if view == null or not is_instance_valid(view) or not _embedded_root.is_ancestor_of(view):
		return null
	return view


## 移除内层焦点上的动态强调层，保留内层控件自身的样式与焦点。
func _clear_inner_focus_overlay() -> void:
	if _inner_overlay_target != null and is_instance_valid(_inner_overlay_target):
		if _inner_overlay_target.item_rect_changed.is_connected(
			_on_inner_overlay_target_geometry_changed
		):
			_inner_overlay_target.item_rect_changed.disconnect(
				_on_inner_overlay_target_geometry_changed
			)
	if _inner_focus_overlay != null and is_instance_valid(_inner_focus_overlay):
		var parent: Node = _inner_focus_overlay.get_parent()
		if parent != null:
			parent.remove_child(_inner_focus_overlay)
		_inner_focus_overlay.queue_free()
	_inner_focus_overlay = null
	_inner_overlay_target = null


## 依次选择皮肤高亮、配置高亮和内置描边。
func _choose_focus_style() -> StyleBox:
	if _rule_use_skin and _skin_style != null and _skin_style.focused_panel != null:
		return _skin_style.focused_panel
	if _effective_focus_style != null:
		return _effective_focus_style
	var fallback: StyleBoxFlat = StyleBoxFlat.new()
	fallback.bg_color = Color(0.91, 0.74, 0.38, 0.13)
	fallback.border_color = Color(0.95, 0.79, 0.44, 0.95)
	fallback.set_border_width_all(2)
	fallback.set_corner_radius_all(8)
	return fallback


## 为内层活动期间的外层槽位绘制比内层强调层更弱的通用底衬。[br]
## 明暗与透明度刻意低于 [method _choose_focus_style]，让视觉焦点落在内层。[br]
## 返回不共享的可复用结果，调用方负责按主题替换，不修改皮肤或配置资源。
func _make_fallback_outer_style() -> StyleBox:
	var fallback: StyleBoxFlat = StyleBoxFlat.new()
	fallback.bg_color = Color(0.91, 0.74, 0.38, 0.055)
	fallback.border_color = Color(0.95, 0.79, 0.44, 0.42)
	fallback.set_border_width_all(1)
	fallback.set_corner_radius_all(8)
	return fallback


## 按相对路径寻找焦点目标，允许留空返回根。
func _find_target(p_path: NodePath) -> Control:
	if _embedded_root == null or not is_instance_valid(_embedded_root):
		return null
	if p_path.is_empty():
		return null
	if _embedded_root.has_node(p_path):
		var found: Node = _embedded_root.get_node(p_path)
		if found is Control:
			return found as Control
	return null


## 在指定目标上覆盖一个可随容器缩放的高亮层，鼠标事件全部透传。
func _install_focus_overlay(p_target: Control) -> void:
	_clear_focus_overlay()
	_focus_overlay = Panel.new()
	_focus_overlay.name = "MenuEmbeddedFocusOverlay"
	_focus_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_overlay.show_behind_parent = true
	_focus_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_focus_overlay.add_theme_stylebox_override("panel", _choose_focus_style())
	p_target.add_child(_focus_overlay, false, Node.INTERNAL_MODE_BACK)
	_overlay_target = p_target


## 移除指定目标上的临时高亮层。
func _clear_focus_overlay() -> void:
	if _focus_overlay != null and is_instance_valid(_focus_overlay):
		var parent: Node = _focus_overlay.get_parent()
		if parent != null:
			parent.remove_child(_focus_overlay)
		_focus_overlay.queue_free()
	_focus_overlay = null
	_overlay_target = null


## 对全部内容或指定路径应用乘法禁用颜色。
func _apply_disabled_modulates() -> void:
	if _rule_disabled_selected_only:
		for path: NodePath in _rule_disabled_paths:
			if _embedded_root.has_node(path):
				var node: Node = _embedded_root.get_node(path)
				if node is Control and _modulates.has(node.get_instance_id()):
					var original: Color = _modulates[node.get_instance_id()] as Color
					(node as Control).modulate = original * _rule_disabled_color
		return
	if _modulates.has(_embedded_root.get_instance_id()):
		var original: Color = _modulates[_embedded_root.get_instance_id()] as Color
		_embedded_root.modulate = original * _rule_disabled_color
