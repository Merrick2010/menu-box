@tool
@icon("res://addons/menu_box/icons/menu_entry_view_default.svg")
class_name MenuEntryViewControl
extends Control


##
## 普通 [Control] 的菜单适配视图。
##
## 把一个 [Button]、[Label]、[TextureRect] 或任意控件设为 [member content_path]，[br]
## 由适配器绘制菜单面板和焦点标记，并把悬停、左键、禁用与焦点外观交给菜单运行时。[br]
## 原始控件不需要菜单脚本。[br]
## 复杂交互控件仍可使用自定义 [MenuEntryView] 接管。
##


## 自定义标记的只读几何测量与距离钳制。
const MenuEntryMarkerGeometry = preload(
	"res://addons/menu_box/resources/menu_entry_styles/menu_entry_marker_geometry.gd"
)


@export_group("Entry")
## 菜单条目与预放视图标识。[br]
## 作为预放子节点时必须与页面条目的 id 相同。
@export var entry_id: StringName = &"":
	set(p_value):
		entry_id = p_value

@export_group("Content")
## 原始控件相对本节点的路径。[br]
## 留空时取第一个非内部子控件。
@export var content_path: NodePath = ^""

## 原始 [BaseButton] 的 pressed 信号也转成菜单确认。[br]
## 关闭后仅保留菜单输入。
@export var forward_native_pressed: bool = true

@export_group("Presentation")
## 是否自动绘制皮肤选择的焦点标记。
@export var show_focus_marker: bool = true

## 原始控件相对本节点的四边内边距，顺序为左、上、右、下。
@export var content_padding: Vector2 = Vector2(22.0, 12.0)

## 标记与原始控件之间的横向间距。
@export var marker_gap: float = 10.0

## 没有皮肤最小尺寸时的包装控件自然宽高。
@export var default_minimum_size: Vector2 = Vector2(180.0, 64.0)

@export_group("Focus Marker")
## 指向视图中已有标记节点的路径，相对本视图解析。[br]
## 支持单个 [Sprite2D]、[AnimatedSprite2D]、[Control] 或子树根。优先级与内置通用视图相同。[br]
## 只有该条目聚焦时显示，失焦只隐藏，不销毁、不恢复原始位置。更换路径时恢复原节点状态。
@export var focus_marker_node_path: NodePath = ^"":
	set(p_value):
		if focus_marker_node_path == p_value:
			return
		focus_marker_node_path = p_value
		if is_node_ready():
			_refresh_style()


## 实际被包装的原始控件。
var _content: Control = null

## 适配器自己的提示音播放器。
var _feedback_player: AudioStreamPlayer = null

## 当前显示快照，供协议调用方读取。
var _view_state: MenuEntryViewState = null

## 当前是否按焦点绘制。
var _is_focused: bool = false

## 当前是否允许交互。
var _is_enabled: bool = true

## 当前由展示器选出的皮肤样式。
var _skin_style: MenuEntryStyle = null

## 当前绑定到菜单的输入路由器。
var _router: MenuInputRouter = null

## 是否允许指针转成菜单意图。
var _pointer_enabled: bool = false

## 全局最小尺寸限制。
var _global_minimum_limit: Vector2 = Vector2.ZERO

## 全局最大尺寸限制，零分量不限制。
var _global_maximum_limit: Vector2 = Vector2.ZERO

## 本视图最近一次写入的最小尺寸，用来识别外部直接设置的覆盖。
var _managed_minimum_size: Vector2 = Vector2.ZERO

## 外部是否直接设置过最小尺寸，直接设置后持续生效，直到显式清除。
var _has_minimum_size_override: bool = false

## 外部直接设置的最小尺寸，未锚定上下限前的原始值。
var _minimum_size_override: Vector2 = Vector2.ZERO

## 摆放项的固定标记覆盖是否启用。
var _placement_marker_override: bool = false

## 摆放项给出的固定标记矩形。
var _placement_marker_rect: Rect2 = Rect2()

## 无皮肤时的普通面板。
var _normal_style: StyleBoxFlat

## 无皮肤时的焦点面板。
var _focused_style: StyleBoxFlat

## 无皮肤时的禁用面板。
var _disabled_style: StyleBoxFlat

## 关闭面板时使用的空样式。
var _empty_style: StyleBoxEmpty

## 已绑定指针信号的原始控件及其后代。
var _pointer_nodes: Array[Control] = []

## 已连接信号的发送者、名称与回调，解绑时逐一断开。
var _connections: Array[SignalConnection] = []


## 适配器登记的一条原始控件信号连接。[br]
## 由连接辅助方法创建，保存发送者、信号名与回调，供解绑时精确断开。
class SignalConnection:
	## 发出信号的原生控件。
	var emitter: Object = null

	## 原生控件声明的信号名。
	var signal_name: StringName = &""

	## 适配器连接到原生信号的绑定回调。
	var callable: Callable = Callable()


## 原始控件进入适配前的自身 modulate。
var _authored_modulate: Color = Color.WHITE

## 按布局创建的场景标记宿主，未用到自定义标记时不创建。
var _marker_overlay: Node2D = null

## 当前皮肤场景创建的唯一运行时实例。
var _marker_scene_instance: Node = null

## 产生当前实例的场景资源，用来在样式更换时释放旧实例。
var _marker_scene_source: PackedScene = null

## 当前场景根相对本视图的视觉边界，用来预留位置。
var _marker_scene_bounds: Rect2 = Rect2()

## 当前接管的既有标记节点。
var _existing_marker: CanvasItem = null

## 接管前标记的可见性，释放时恢复。
var _existing_marker_visible: bool = true

## 接管前标记的本机位置，释放时恢复。
var _existing_marker_position: Vector2 = Vector2.ZERO

## 是否已经排队等待下一帧测量实际布局。
var _marker_layout_queued: bool = false


## 初始化自绘面板、提示音播放器和内容布局监听。
func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = default_minimum_size
	_managed_minimum_size = custom_minimum_size
	_normal_style = _make_style(Color(0.10, 0.14, 0.20, 0.96), Color(0.36, 0.44, 0.55, 0.9), 2)
	_focused_style = _make_style(Color(0.16, 0.24, 0.34, 1.0), Color(0.95, 0.72, 0.28, 1.0), 3)
	_disabled_style = _make_style(Color(0.08, 0.09, 0.12, 0.7), Color(0.24, 0.27, 0.32, 0.7), 2)
	_empty_style = StyleBoxEmpty.new()
	_feedback_player = AudioStreamPlayer.new()
	_feedback_player.name = "MenuFeedbackPlayer"
	add_child(_feedback_player)
	resized.connect(_on_resized)


## 进入场景树时解析内容路径并准备指针绑定。
func _ready() -> void:
	if _content == null and not content_path.is_empty():
		var candidate: Node = get_node_or_null(content_path)
		if candidate is Control:
			set_content_control(candidate as Control)
	elif _content == null:
		for child: Node in get_children():
			if child is Control and child != _feedback_player:
				set_content_control(child as Control)
				break
	_refresh_pointer_enabled()
	_refresh_style()
	_layout_content()


## 绑定输入路由器。[br]
## 视图生成、采用和皮肤刷新均由 [MenuPresenter] 负责。
func bind_router(p_router: MenuInputRouter) -> void:
	_router = p_router
	_refresh_pointer_enabled()


## 接收路由器的指针总开关。[br]
## 关闭后原始控件同样不接收鼠标。
func set_pointer_input_enabled(p_enabled: bool) -> void:
	_pointer_enabled = p_enabled
	_refresh_pointer_enabled()


## 返回条目标识，供展示器扫描、布局和输入路由识别。
func get_entry_id() -> StringName:
	return entry_id


## 预放适配器接受任意条目类型。
func get_view_kind() -> StringName:
	return &""


## 设置被包装的原始控件，自动脱离旧父节点并连接指针信号。[br]
## 新控件会成为适配器的直接子节点。[br]
## 传入 null 只解绑原控件。
func set_content_control(p_control: Control) -> void:
	if p_control == _content:
		return
	_unbind_content()
	_content = p_control
	if _content == null:
		return
	if _content.get_parent() != self:
		if _content.get_parent() != null:
			_content.get_parent().remove_child(_content)
		add_child(_content)
	_authored_modulate = _content.modulate
	_bind_pointer_tree(_content)
	_refresh_pointer_enabled()
	_layout_content()
	_refresh_style()


## 返回当前自动适配的原始控件，尚未绑定时为 null。
func get_content_control() -> Control:
	return _content


## 接收真实条目状态并更新包装的可用性。[br]
## 不创建或修改菜单条目。
func apply_state(p_entry: MenuEntryState) -> void:
	if p_entry == null:
		return
	entry_id = p_entry.id
	_is_enabled = p_entry.is_enabled
	visible = p_entry.is_visible
	_view_state = MenuEntryViewState.new(p_entry, _is_focused)
	if _content is BaseButton:
		(_content as BaseButton).disabled = not _is_enabled
	_refresh_style()
	_layout_content()


## 更新焦点外观，不改变菜单会话的焦点。
func set_focused(p_focused: bool) -> void:
	_is_focused = p_focused
	if _view_state != null:
		_view_state.focused = p_focused
	_refresh_style()


## 更新可用外观并同步原始 BaseButton 的 disabled。
func set_enabled(p_enabled: bool) -> void:
	_is_enabled = p_enabled
	if _view_state != null:
		_view_state.enabled = p_enabled
	if _content is BaseButton:
		(_content as BaseButton).disabled = not _is_enabled
	_refresh_style()


## 接收展示器选出的皮肤，null 时恢复内置深色外观。
func apply_skin_style(p_style: MenuEntryStyle) -> void:
	_skin_style = p_style
	_refresh_style()
	_layout_content()


## 接收展示器的皮肤全局尺寸限制，局部样式优先。
func apply_control_size_limits(p_minimum: Vector2, p_maximum: Vector2) -> void:
	_global_minimum_limit = Vector2(maxf(p_minimum.x, 0.0), maxf(p_minimum.y, 0.0))
	_global_maximum_limit = Vector2(maxf(p_maximum.x, 0.0), maxf(p_maximum.y, 0.0))
	_update_custom_minimum_size()
	_layout_content()


## 返回解析了皮肤全局值后的最小宽高限制，零分量不设下限。
func get_control_size_minimum() -> Vector2:
	var local: Vector2 = _skin_style.control_min_size if _skin_style != null else Vector2.ZERO
	var standalone: bool = _skin_style != null and _skin_style.override_control_size_limits
	return Vector2(
		maxf(local.x if standalone else (local.x if local.x > 0.0 else _global_minimum_limit.x), 0.0),
		maxf(local.y if standalone else (local.y if local.y > 0.0 else _global_minimum_limit.y), 0.0),
	)


## 返回解析了皮肤全局值后的最大宽高限制，零分量无上限。
func get_control_size_maximum() -> Vector2:
	var local: Vector2 = _skin_style.control_max_size if _skin_style != null else Vector2.ZERO
	var standalone: bool = _skin_style != null and _skin_style.override_control_size_limits
	return Vector2(
		maxf(local.x if standalone else (local.x if local.x > 0.0 else _global_maximum_limit.x), 0.0),
		maxf(local.y if standalone else (local.y if local.y > 0.0 else _global_maximum_limit.y), 0.0),
	)


## 返回不含尺寸上下限的包装自然尺寸，供 [MenuPlacementLayout] 自动决定大小。
func get_natural_size() -> Vector2:
	var natural: Vector2 = default_minimum_size
	if _skin_style != null and _skin_style.minimum_size.x > 0.0 and _skin_style.minimum_size.y > 0.0:
		natural = _skin_style.minimum_size
	if _content != null:
		natural = natural.max(_natural_content_minimum())
	var padding: Vector2 = _resolved_padding()
	var left: float = padding.x + _marker_reserved_width()
	if _has_fixed_marker():
		left = maxf(left, _active_marker_rect().end.x + marker_gap)
	return Vector2(maxf(natural.x + left + padding.x, 1.0), maxf(natural.y + padding.y * 2.0, 1.0))


## 摆放项覆盖固定焦点标记矩形。[br]
## 关闭时恢复皮肤设置。
func apply_focus_marker_override(p_enabled: bool, p_rect: Rect2) -> void:
	if _placement_marker_override == p_enabled and _placement_marker_rect == p_rect:
		return
	_placement_marker_override = p_enabled
	_placement_marker_rect = p_rect
	_layout_content()
	_update_custom_minimum_size()
	queue_redraw()


## 清除摆放项的固定焦点标记覆盖。
func clear_focus_marker_override() -> void:
	if not _placement_marker_override:
		return
	_placement_marker_override = false
	_placement_marker_rect = Rect2()
	_layout_content()
	_update_custom_minimum_size()
	queue_redraw()


## 显示当前快照，尚无状态时返回 null。
func get_view_state() -> MenuEntryViewState:
	return _view_state


## 返回适配器自己的提示音播放器。
func get_feedback_player() -> AudioStreamPlayer:
	return _feedback_player


## 播放一次提示音。[br]
## 离开场景树时在根节点创建自动释放的临时播放器。
func play_feedback_sound(p_stream: AudioStreamWAV) -> void:
	if p_stream == null:
		stop_feedback_sound()
		return
	if _feedback_player != null and _feedback_player.is_inside_tree():
		_feedback_player.stop()
		_feedback_player.stream = p_stream
		_feedback_player.play()
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = p_stream
	player.add_to_group("menu_box_feedback_players")
	tree.root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## 停止适配器持有的提示音。
func stop_feedback_sound() -> void:
	if _feedback_player != null and is_instance_valid(_feedback_player):
		_feedback_player.stop()


## 创建无皮肤时的圆角面板。
func _make_style(p_background: Color, p_border: Color, p_width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = p_background
	style.border_color = p_border
	style.set_border_width_all(p_width)
	style.set_corner_radius_all(12)
	return style


## 返回当前皮肤或内置的普通、焦点和禁用面板。
func _panel_for_state() -> StyleBox:
	if _skin_style != null and not _skin_style.show_panel:
		return _empty_style
	if _skin_style != null and _is_focused and _skin_style.focused_panel != null:
		return _skin_style.focused_panel
	if _skin_style != null and _is_enabled and _skin_style.normal_panel != null:
		return _skin_style.normal_panel
	if _skin_style != null and not _is_enabled and _skin_style.disabled_panel != null:
		return _skin_style.disabled_panel
	if _is_focused:
		return _focused_style
	if _is_enabled:
		return _normal_style
	return _disabled_style


## 把当前风格与状态同步到原始控件，重绘适配器自身。
func _refresh_style() -> void:
	if _content != null:
		_content.modulate = _authored_modulate
		if not _is_enabled:
			var disabled_tint: Color = Color(1.0, 1.0, 1.0, 0.55)
			if _skin_style != null:
				disabled_tint = _skin_style.disabled_modulate
			_content.modulate *= disabled_tint
	_sync_marker_sources()
	_update_custom_minimum_size()
	_layout_content()
	_schedule_marker_layout()
	queue_redraw()


## 计算允许强制占用的最小尺寸并夹取到已解析上下限，零上限不限制。[br]
## 自然尺寸不在此处兜底。较小控件由 [member clip_contents] 裁切内容，
## 自动摆放仍通过 [method get_natural_size] 取得完整内容尺寸。
## 调用方直接设置的最小尺寸优先于全局与局部下限，仍受控件最大尺寸限制约束。[br]
## 展示器重复刷新样式、改变焦点与全局限制都不会丢失该外部设置。
func _update_custom_minimum_size() -> void:
	if not custom_minimum_size.is_equal_approx(_managed_minimum_size):
		_minimum_size_override = custom_minimum_size
		_has_minimum_size_override = true
	var minimum_limit: Vector2 = get_control_size_minimum()
	var maximum_limit: Vector2 = get_control_size_maximum()
	var floor_size: Vector2 = (
		_minimum_size_override if _has_minimum_size_override else minimum_limit
	)
	floor_size.x = maxf(floor_size.x, minimum_limit.x)
	floor_size.y = maxf(floor_size.y, minimum_limit.y)
	if maximum_limit.x > 0.0:
		floor_size.x = minf(floor_size.x, maximum_limit.x)
	if maximum_limit.y > 0.0:
		floor_size.y = minf(floor_size.y, maximum_limit.y)
	custom_minimum_size = Vector2(maxf(floor_size.x, 0.0), maxf(floor_size.y, 0.0))
	_managed_minimum_size = custom_minimum_size


## 清除通过 [member Control.custom_minimum_size] 直接设置的最小尺寸覆盖。[br]
## 清除后立即恢复全局与局部控件限制，并刷新适配器布局。
func clear_minimum_size_override() -> void:
	if not _has_minimum_size_override:
		return
	_has_minimum_size_override = false
	_minimum_size_override = Vector2.ZERO
	_refresh_style()


## 返回皮肤内容边距，顺序为左、上、右、下。
func _resolved_padding() -> Vector2:
	# x 表示左右合计的基准，y 表示上下合计的基准；下面布局使用相同规则。
	if _skin_style != null:
		return Vector2(
			(maxf(float(_skin_style.padding_left), 0.0) + maxf(float(_skin_style.padding_right), 0.0)) * 0.5,
			(maxf(float(_skin_style.padding_top), 0.0) + maxf(float(_skin_style.padding_bottom), 0.0)) * 0.5,
		)
	return content_padding


## 返回当前生效的固定标记矩形，空矩形表示使用行内标记。
func _active_marker_rect() -> Rect2:
	if _placement_marker_override:
		if _placement_marker_rect.size.x > 0.0 and _placement_marker_rect.size.y > 0.0:
			return _placement_marker_rect
		return Rect2()
	if _skin_style != null:
		return _skin_style.focus_marker_rect
	return Rect2()


## 是否启用固定焦点标记区域。
func _has_fixed_marker() -> bool:
	var rect: Rect2 = _active_marker_rect()
	return rect.size.x > 0.0 and rect.size.y > 0.0


## 返回用于绘制的标记文字。
func _marker_text() -> String:
	return _skin_style.focus_marker if _skin_style != null else ">"


## 返回用于绘制的标记图标。[br]
## 固定矩形优先画图标。
func _marker_icon() -> Texture2D:
	return _skin_style.focus_icon if _skin_style != null else null


## 固定标记之外留在左侧的占位宽度。
func _marker_reserved_width() -> float:
	if _has_fixed_marker():
		return 0.0
	if not show_focus_marker:
		return 0.0
	var width: float = 24.0
	if _skin_style != null:
		width = maxf(_skin_style.marker_min_width, 0.0)
	if _marker_source_kind() == &"scene" and is_instance_valid(_marker_scene_instance):
		width = maxf(width, _marker_scene_bounds.size.x)
	return width + marker_gap


## 返回原始控件自身自然最小尺寸，不创建子节点。
func _natural_content_minimum() -> Vector2:
	return _content.get_combined_minimum_size()


## 计算左、上内边距，右侧也使用左侧基准，底部使用顶部基准以保持简洁一致的适配外观。
func _content_left() -> float:
	var padding: Vector2 = _resolved_padding()
	var left: float = padding.x
	if _has_fixed_marker():
		left = maxf(left, _active_marker_rect().end.x + marker_gap)
	else:
		left += _marker_reserved_width()
	return left


## 调整原始控件的位置与尺寸。[br]
## 不写到菜单条目或外部布局。
func _layout_content() -> void:
	if _content == null or not is_instance_valid(_content):
		return
	var padding: Vector2 = _resolved_padding()
	var left: float = _content_left()
	var top: float = padding.y
	_content.position = Vector2(left, top)
	_content.size = Vector2(maxf(size.x - left - padding.x, 0.0), maxf(size.y - top * 2.0, 0.0))


## 尺寸变化时立即同步内容位置并重绘标记。
func _on_resized() -> void:
	_layout_content()
	queue_redraw()


## 返回当前自定义标记的来源。[br]
## 自建场景与已有子树根可以覆盖内置文字或贴图。同级则按固定优先级选择。
func _marker_source_kind() -> StringName:
	var existing: CanvasItem = _resolve_existing_marker()
	if existing != null:
		if existing.get_child_count() > 0:
			return &"subtree"
	if _skin_style != null and _skin_style.focus_marker_scene != null:
		return &"scene"
	if existing != null:
		return &"node"
	if _skin_style != null and _skin_style.focus_icon != null:
		return &"texture"
	if not _marker_text().is_empty():
		return &"text"
	return &"none"


## 解析相对本视图的标记节点，并拒绝自身与祖先。
func _resolve_existing_marker() -> CanvasItem:
	if focus_marker_node_path.is_empty():
		return null
	var candidate: Node = get_node_or_null(focus_marker_node_path)
	if candidate == null or candidate == self or not (candidate is CanvasItem):
		return null
	var cursor: Node = self
	while cursor != null:
		if cursor == candidate:
			return null
		cursor = cursor.get_parent()
	return candidate as CanvasItem


## 按条目聚焦状态创建、复用或销毁场景标记，并同步已有节点。
func _sync_marker_sources() -> void:
	var kind: StringName = _marker_source_kind()
	_sync_existing_marker(kind)
	_sync_marker_scene(kind)


## 接管已有标记的显示与位置。失焦只隐藏，更换资源时恢复作者状态。
func _sync_existing_marker(p_kind: StringName) -> void:
	var active: bool = p_kind == &"node" or p_kind == &"subtree"
	var candidate: CanvasItem = _resolve_existing_marker() if active else null
	if candidate != _existing_marker:
		_restore_existing_marker()
	if candidate == null:
		return
	if _existing_marker == null:
		_existing_marker = candidate
		_existing_marker_visible = candidate.visible
		_existing_marker_position = candidate.position
	_existing_marker.visible = _is_focused
	if _is_focused:
		_existing_marker.position = _existing_marker_position


## 把接管过的已有标记还原到未聚焦前状态。
func _restore_existing_marker() -> void:
	if is_instance_valid(_existing_marker):
		_existing_marker.visible = _existing_marker_visible
		_existing_marker.position = _existing_marker_position
	_existing_marker = null


## 依来源懒创建场景实例。同一场景在初次聚焦时只创建一次，隐藏后复用。
func _sync_marker_scene(p_kind: StringName) -> void:
	var target_scene: PackedScene = null
	if p_kind == &"scene" and _skin_style != null:
		target_scene = _skin_style.focus_marker_scene
	if target_scene != _marker_scene_source:
		_dispose_marker_scene()
		_marker_scene_source = target_scene
	if target_scene == null:
		return
	if _marker_scene_instance == null and _is_focused:
		var scene_root: Node = target_scene.instantiate()
		if scene_root == null:
			return
		_marker_overlay = _ensure_marker_overlay()
		_marker_scene_instance = scene_root
		_marker_overlay.add_child(scene_root)
		_marker_scene_bounds = MenuEntryMarkerGeometry.visual_bounds(scene_root, self)
	if _marker_scene_instance != null:
		_marker_overlay.visible = _is_focused and p_kind == &"scene"
		if _is_focused and p_kind == &"scene":
			_marker_scene_bounds = MenuEntryMarkerGeometry.visual_bounds(_marker_scene_instance, self)


## 取得位于所有内容之后的共享二维宿主。
func _ensure_marker_overlay() -> Node2D:
	if not is_instance_valid(_marker_overlay):
		_marker_overlay = Node2D.new()
		_marker_overlay.name = "FocusMarkerOverlay"
		_marker_overlay.position = Vector2.ZERO
		add_child(_marker_overlay)
	return _marker_overlay


## 释放当前皮肤场景生成的运行时节点，已有作者节点不受影响。
func _dispose_marker_scene() -> void:
	if is_instance_valid(_marker_scene_instance):
		if _marker_scene_instance.get_parent() != null:
			_marker_scene_instance.get_parent().remove_child(_marker_scene_instance)
		_marker_scene_instance.queue_free()
	_marker_scene_instance = null
	_marker_scene_bounds = Rect2()
	if is_instance_valid(_marker_overlay):
		_marker_overlay.visible = false


## 合并同帧请求，等容器排好原始控件后再测量实际几何。
func _schedule_marker_layout() -> void:
	if _marker_layout_queued or not is_inside_tree():
		return
	_marker_layout_queued = true
	call_deferred(&"_update_marker_layout")


## 将文字或贴图钳制到标题允许范围内。已接管节点在原位上按实际边界钳制。
func _update_marker_layout() -> void:
	_marker_layout_queued = false
	if not _is_focused or not show_focus_marker:
		if is_instance_valid(_marker_overlay):
			_marker_overlay.visible = false
		return
	var kind: StringName = _marker_source_kind()
	if is_instance_valid(_existing_marker) and (kind == &"node" or kind == &"subtree"):
		_existing_marker.position = _existing_marker_position
		var existing_bounds: Rect2 = MenuEntryMarkerGeometry.visual_bounds(_existing_marker, self)
		_existing_marker.position.x += MenuEntryMarkerGeometry.clamp_offset(
			existing_bounds, _title_visual_rect(), _marker_limit_left(), _marker_limit_right()
		)
	if kind == &"scene" and is_instance_valid(_marker_scene_instance):
		_update_marker_scene_layout()
	queue_redraw()


## 把自建场景围绕行内占位或固定矩形居中，再按左右距离钳制。
func _update_marker_scene_layout() -> void:
	if not is_instance_valid(_marker_overlay):
		return
	_marker_overlay.position = Vector2.ZERO
	_marker_overlay.visible = true
	var measured: Rect2 = MenuEntryMarkerGeometry.visual_bounds(_marker_scene_instance, self)
	if measured.size.x <= 0.0 or measured.size.y <= 0.0:
		return
	_marker_scene_bounds = measured
	var target: Rect2 = _scene_slot_rect()
	if _has_fixed_marker():
		target = _active_marker_rect()
	if target.size.x <= 0.0 or target.size.y <= 0.0:
		return
	var centered: Rect2 = Rect2(target.position + (target.size - measured.size) * 0.5, measured.size)
	var clamped_x: float = centered.position.x + MenuEntryMarkerGeometry.clamp_offset(
		centered, _title_visual_rect(), _marker_limit_left(), _marker_limit_right()
	)
	var visual_offset_x: float = clamped_x - measured.position.x
	var visual_offset_y: float = centered.position.y - measured.position.y
	_marker_scene_instance.position += Vector2(visual_offset_x, visual_offset_y)


## 给自建场景预留的行内竖向区域，宽度取配置值与场景实际宽度中的较大者。
func _scene_slot_rect() -> Rect2:
	var padding: Vector2 = _resolved_padding()
	var width: float = 24.0
	if _skin_style != null:
		width = _skin_style.marker_min_width
	width = maxf(width, _marker_scene_bounds.size.x)
	return Rect2(padding.x, padding.y, width, maxf(size.y - padding.y * 2.0, 0.0))


## 返回左右最大标记距离，零表示不限制。
func _marker_limit_left() -> float:
	return _skin_style.marker_max_distance_left if _skin_style != null else 0.0


## 返回右侧最大标记距离，零表示不限制。
func _marker_limit_right() -> float:
	return _skin_style.marker_max_distance_right if _skin_style != null else 0.0


## 标题控件的实际矩形，转换到本视图坐标。
func _title_visual_rect() -> Rect2:
	if _content == null or not is_instance_valid(_content):
		return Rect2()
	var rect: Rect2 = MenuEntryMarkerGeometry.transform_rect(
		get_global_transform().affine_inverse(), _content.get_global_rect()
	)
	return MenuEntryMarkerGeometry.control_text_visual_rect(_content, rect)


## 内置行内文字或贴图在左侧预留位中的居中矩形。
func _inline_builtin_rect() -> Rect2:
	var padding: Vector2 = _resolved_padding()
	var width: float = 24.0
	if _skin_style != null:
		width = maxf(_skin_style.marker_min_width, 0.0)
	return Rect2(padding.x, padding.y, width, maxf(size.y - padding.y * 2.0, 0.0))


## 从固定矩形的理想位置得到经过皮肤距离钳制的实际绘制矩形。
func _clamped_fixed_marker_rect() -> Rect2:
	var rect: Rect2 = _active_marker_rect()
	rect.position.x += _marker_clamp_delta(rect)
	return rect


## 对指定矩形应用当前皮肤的左右钳制。
func _marker_clamp_delta(p_rect: Rect2) -> float:
	if _skin_style == null or not _is_focused:
		return 0.0
	return MenuEntryMarkerGeometry.clamp_offset(
		p_rect, _title_visual_rect(), _marker_limit_left(), _marker_limit_right()
	)


## 自绘状态面板与固定矩形标记。[br]
## 原始控件显示在其上。
func _draw() -> void:
	var panel: StyleBox = _panel_for_state()
	if panel != null and not (panel is StyleBoxEmpty):
		panel.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	if not _is_focused or not show_focus_marker:
		return
	var kind: StringName = _marker_source_kind()
	if kind != &"texture" and kind != &"text":
		return
	var rect: Rect2 = _active_marker_rect() if _has_fixed_marker() else _inline_builtin_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	rect.position.x += _marker_clamp_delta(rect)
	var icon: Texture2D = _marker_icon()
	if kind == &"texture" and icon != null:
		var texture_size: Vector2 = icon.get_size()
		if texture_size.x > 0.0 and texture_size.y > 0.0:
			var factor: float = minf(rect.size.x / texture_size.x, rect.size.y / texture_size.y)
			var fitted: Vector2 = texture_size * factor
			var draw_rect: Rect2 = Rect2(rect.position + (rect.size - fitted) * 0.5, fitted)
			draw_texture_rect(icon, draw_rect, false, Color.WHITE)
		return
	var text: String = _marker_text()
	if text.is_empty():
		return
	var color: Color = _skin_style.marker_color if _skin_style != null else Color(0.95, 0.72, 0.28)
	if not _is_enabled:
		color = _skin_style.marker_disabled_color if _skin_style != null else Color(0.45, 0.45, 0.45)
	var font: Font = get_theme_default_font()
	var font_size: int = 26
	if _skin_style != null:
		if _skin_style.marker_font != null:
			font = _skin_style.marker_font
		if _skin_style.marker_font_size > 0:
			font_size = _skin_style.marker_font_size
	while font_size > 1 and font.get_height(font_size) > rect.size.y:
		font_size -= 1
	var text_height: float = font.get_height(font_size)
	var baseline: Vector2 = Vector2(
		rect.position.x,
		rect.position.y + (rect.size.y - text_height) * 0.5 + font.get_ascent(font_size),
	)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)


## 绑定原始控件树上的悬停、按钮和普通控件点击信号。
func _bind_pointer_tree(p_control: Control) -> void:
	_pointer_nodes.append(p_control)
	if not p_control.has_meta(&"_menubox_adapter_original_mouse_filter"):
		p_control.set_meta(&"_menubox_adapter_original_mouse_filter", p_control.mouse_filter)
		p_control.set_meta(&"_menubox_adapter_original_focus_mode", p_control.focus_mode)
		p_control.set_meta(&"_menubox_adapter_original_cursor", p_control.mouse_default_cursor_shape)
	var entered: Callable = _on_pointer_entered.bind(p_control)
	_connect_pointer_signal(p_control, &"mouse_entered", entered)
	if p_control is BaseButton:
		p_control.focus_mode = Control.FOCUS_NONE
		var pressed: Callable = _on_native_pressed.bind(p_control)
		_connect_pointer_signal(p_control, &"pressed", pressed)
	else:
		var gui: Callable = _on_pointer_gui_input.bind(p_control)
		_connect_pointer_signal(p_control, &"gui_input", gui)
	for child: Node in p_control.get_children():
		if child is Control:
			_bind_pointer_tree(child as Control)


## 连接一条原始控件信号并保留发送者，确保解绑时从正确的对象断开。
func _connect_pointer_signal(p_emitter: Object, p_signal: StringName, p_callable: Callable) -> void:
	if not p_emitter.is_connected(p_signal, p_callable):
		p_emitter.connect(p_signal, p_callable)
	var connection: SignalConnection = SignalConnection.new()
	connection.emitter = p_emitter
	connection.signal_name = p_signal
	connection.callable = p_callable
	_connections.append(connection)


## 清理旧内容节点的连接并恢复原输入属性。
func _unbind_content() -> void:
	for connection: SignalConnection in _connections:
		var emitter: Object = connection.emitter
		var callback: Callable = connection.callable
		if emitter != null and is_instance_valid(emitter) and callback.is_valid():
			if emitter.is_connected(connection.signal_name, callback):
				emitter.disconnect(connection.signal_name, callback)
	_connections.clear()
	for node: Control in _pointer_nodes:
		if not is_instance_valid(node):
			continue
		if node.has_meta(&"_menubox_adapter_original_mouse_filter"):
			node.mouse_filter = int(node.get_meta(&"_menubox_adapter_original_mouse_filter"))
			node.focus_mode = int(node.get_meta(&"_menubox_adapter_original_focus_mode"))
			node.mouse_default_cursor_shape = int(node.get_meta(&"_menubox_adapter_original_cursor"))
			node.remove_meta(&"_menubox_adapter_original_mouse_filter")
			node.remove_meta(&"_menubox_adapter_original_focus_mode")
			node.remove_meta(&"_menubox_adapter_original_cursor")
	_pointer_nodes.clear()


## 按路由器和指针开关更新原始节点过滤器与焦点模式。
func _refresh_pointer_enabled() -> void:
	var active: bool = _pointer_enabled and _router != null
	for node: Control in _pointer_nodes:
		if not is_instance_valid(node):
			continue
		if active:
			var original: int = int(node.get_meta(
				&"_menubox_adapter_original_mouse_filter", Control.MOUSE_FILTER_STOP
			))
			node.mouse_filter = original
			if original == Control.MOUSE_FILTER_IGNORE:
				node.mouse_filter = Control.MOUSE_FILTER_STOP
			node.focus_mode = Control.FOCUS_NONE
			var original_cursor: int = int(node.get_meta(
				&"_menubox_adapter_original_cursor", Control.CURSOR_ARROW
			))
			node.mouse_default_cursor_shape = original_cursor
			if original_cursor == Control.CURSOR_ARROW:
				node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if node.has_meta(&"_menubox_adapter_original_mouse_filter"):
				node.mouse_filter = int(node.get_meta(&"_menubox_adapter_original_mouse_filter"))
				node.focus_mode = int(node.get_meta(&"_menubox_adapter_original_focus_mode"))
				node.mouse_default_cursor_shape = int(node.get_meta(&"_menubox_adapter_original_cursor"))


## 鼠标进入原始控件时请求路由聚焦，不直接改会话。
func _on_pointer_entered(p_control: Control) -> void:
	if not _pointer_enabled or _router == null or not is_instance_valid(p_control):
		return
	_router.focus_entry(entry_id)


## 原始 BaseButton 的 pressed 转成一次菜单确认。
func _on_native_pressed(p_control: BaseButton) -> void:
	if not forward_native_pressed or not _pointer_enabled:
		return
	if _router == null or not is_instance_valid(p_control):
		return
	_router.activate_entry(entry_id)


## 非 BaseButton 的左键按下转成一次菜单确认并接受事件，避免向外层重复传播。
func _on_pointer_gui_input(p_event: InputEvent, p_control: Control) -> void:
	if not _pointer_enabled or _router == null or not is_instance_valid(p_control):
		return
	var mouse: InputEventMouseButton = p_event as InputEventMouseButton
	if mouse == null or mouse.button_index != MOUSE_BUTTON_LEFT or not mouse.pressed:
		return
	if _router.activate_entry(entry_id):
		p_control.accept_event()
