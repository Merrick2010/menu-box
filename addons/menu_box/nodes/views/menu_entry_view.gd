@tool
@icon("res://addons/menu_box/icons/menu_entry_view.svg")
class_name MenuEntryView
extends PanelContainer


##
## 自定义菜单条目视图基类。
##
## 接收状态、焦点与皮肤信息，并把实际绘制留给子类覆写的 [method _render_entry_view]。[br]
## 提供编辑器预览、统一显示快照与皮肤数据传递，不读取输入或修改会话状态。
##


## 场景中预先设置的条目标识，也由 [method apply_state] 更新。[br]
## 展示器扫描预放视图时读取 [method get_entry_id]，预览标题为空时用它作回退。
@export var entry_id: StringName = &"":
	set(p_value):
		entry_id = p_value
		_refresh_standalone_preview()

## 编辑器独立预览的标题。[br]
## 为空时依次使用 [member entry_id] 和“菜单条目”。
@export var preview_label: String = "":
	set(p_value):
		preview_label = p_value
		_refresh_standalone_preview()

## 编辑器独立预览的值文本，默认“预览”。[br]
## 为空时值文本为空。
@export var preview_value_text: String = "预览":
	set(p_value):
		preview_value_text = p_value
		_refresh_standalone_preview()

## 编辑器独立预览是否显示焦点外观，默认 [code]true[/code]。
@export var preview_focused: bool = true:
	set(p_value):
		preview_focused = p_value
		_refresh_standalone_preview()

## 编辑器独立预览是否显示为可用状态，默认 [code]true[/code]。
@export var preview_enabled: bool = true:
	set(p_value):
		preview_enabled = p_value
		_refresh_standalone_preview()


## 最近一次交给子类的显示快照。[br]
## 尚未收到状态或预览前为 null。
var _view_state: MenuEntryViewState = null

## 最近一次由展示器传入的样式，默认 null 表示沿用默认外观。
var _skin_style: MenuEntryStyle = null

## 当前视觉是否按聚焦状态绘制，不代表会话焦点或键盘焦点。
var _is_focused: bool = false

## 当前视觉是否按可用状态绘制，不代表业务条目的实时状态。
var _is_enabled: bool = true

## 是否已经收到真实条目状态。[br]
## 为 true 时导出属性不再触发独立预览。
var _has_applied_state: bool = false

## 本视图自己的提示音播放器。[br]
## 创建视图时加入为子节点，由 [method play_feedback_sound] 使用。
var _feedback_player: AudioStreamPlayer = null


## 初始化基础交互属性，并移除 PanelContainer 的默认可见面板。[br]
## 同时创建本视图的提示音播放器。[br]
## 子类若定义自己的 [code]_init[/code]，应先调用 [code]super()[/code]。[br]
## [br]
## 子类需要面板时自行添加子节点或覆盖 panel 样式，无需修改本类。
func _init() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	_feedback_player = AudioStreamPlayer.new()
	_feedback_player.name = "MenuFeedbackPlayer"
	add_child(_feedback_player)


## 接收一份真实条目状态，更新可见性并重绘视图。[br]
## [param p_entry] 为 null 时直接返回，保留现有显示与接管状态。[br]
## 非 null 时替换显示快照，保留当前焦点外观，并调用 [method _render_entry_view]。[br]
## 本方法不聚焦条目、不修改可用性或任何菜单状态。
func apply_state(p_entry: MenuEntryState) -> void:
	if p_entry == null:
		return
	if entry_id != p_entry.id:
		stop_feedback_sound()
	_has_applied_state = true
	entry_id = p_entry.id
	_is_enabled = p_entry.is_enabled
	visible = p_entry.is_visible
	_view_state = MenuEntryViewState.new(p_entry, _is_focused)
	_render_entry_view(_view_state)


## 设置是否绘制焦点外观，只更新本地视觉并重绘。[br]
## [param p_focused] 为 true 表示当前焦点。[br]
## 不申请键盘焦点，也不修改会话状态。
func set_focused(p_focused: bool) -> void:
	_is_focused = p_focused
	if _view_state != null:
		_view_state.focused = p_focused
		_render_entry_view(_view_state)


## 设置是否绘制为可用状态，只更新本地视觉并重绘。[br]
## [param p_enabled] 为 false 时子类可降低透明度或改变颜色。[br]
## 不修改条目状态。
func set_enabled(p_enabled: bool) -> void:
	_is_enabled = p_enabled
	if _view_state != null:
		_view_state.enabled = p_enabled
		_render_entry_view(_view_state)


## 接收展示器解析后的皮肤样式，保存引用并触发一次重绘。[br]
## [param p_style] 可为 null，表示恢复默认外观。基类只保存并重绘。[br]
## [br]
## 子类可覆写此方法先调整布局，或在 [method _render_entry_view] 中读取
## [method get_skin_style]。样式资源由调用方拥有，本类不修改它。
func apply_skin_style(p_style: MenuEntryStyle) -> void:
	_skin_style = p_style
	if _view_state != null:
		_render_entry_view(_view_state)


## 退出真实状态接管，用 preview_* 属性生成模拟快照并重绘。[br]
## 不改变自身 visible、entry_id 或任何菜单状态。[br]
## 编辑器和运行时均可调用。
func show_editor_preview() -> void:
	_has_applied_state = false
	_is_enabled = preview_enabled
	_is_focused = preview_focused
	var label_text: String = preview_label
	if label_text.is_empty():
		label_text = String(entry_id) if not entry_id.is_empty() else "菜单条目"
	_view_state = MenuEntryViewState.new()
	_view_state.entry_id = entry_id
	_view_state.label = label_text
	_view_state.value_text = preview_value_text
	_view_state.focused = preview_focused
	_view_state.enabled = preview_enabled
	_view_state.visible = visible
	_view_state.using_preview = true
	_render_entry_view(_view_state)


## 返回最近的条目或场景预放标识，尚未设置时为 [code]&""[/code]。
func get_entry_id() -> StringName:
	return entry_id


## 返回预放视图声明的 kind。[br]
## 默认 [code]&""[/code] 表示服务任意类型。
func get_view_kind() -> StringName:
	return &""


## 返回最近快照中已经解析的标题文本，尚未收到状态时为空字符串。
func get_label_text() -> String:
	if _view_state == null:
		return ""
	return _view_state.label


## 返回最近快照中已经解析的值文本，尚未收到状态时为空字符串。
func get_value_text() -> String:
	if _view_state == null:
		return ""
	return _view_state.value_text


## 返回当前是否按焦点绘制。[br]
## 不代表会话焦点或键盘焦点。
func is_focused() -> bool:
	return _is_focused


## 返回本视图自己的提示音播放器。[br]
## 播放器随视图创建，默认没有音频流。[br]
## 视图离开场景树后若由展示器派发提示音，会改用临时的场景根播放器，
## 此时本方法仍返回原播放器。
func get_feedback_player() -> AudioStreamPlayer:
	return _feedback_player


## 播放本条目的一次提示音。[br]
## [param p_stream] 是要播放的 WAV，为 null 时等价于停止当前提示音。[br]
## 正常持有时复用自身播放器并从头播放。视图已被移除时，
## 在场景根创建一次性播放器，播放结束自动释放。无返回值。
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
	player.name = "MenuFeedbackPlayer"
	player.stream = p_stream
	player.add_to_group("menu_box_feedback_players")
	tree.root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## 停止本视图自己的提示音，无返回值。[br]
## 没有音频流或播放器已释放时也安全。不影响其他视图的声音。
func stop_feedback_sound() -> void:
	if _feedback_player != null and is_instance_valid(_feedback_player):
		_feedback_player.stop()


## 返回当前是否按可用状态绘制。[br]
## 不代表业务条目的实时状态。
func is_enabled() -> bool:
	return _is_enabled


## 返回最近一次显示快照。[br]
## 尚无数据时为 null。[br]
## 返回对象归本视图所有，调用方只应读取，不应改写后期待菜单状态同步。
func get_view_state() -> MenuEntryViewState:
	return _view_state


## 返回展示器最近传入的皮肤样式。[br]
## 没有匹配样式时为 null。
func get_skin_style() -> MenuEntryStyle:
	return _skin_style


## 子类覆写的绘制入口，接收本次状态、焦点和预览数据的统一快照。[br]
## [param _p_view_state] 是刚生成的新快照，调用方保证非 null。[br]
## 基类实现为空。建议只在这里根据快照更新节点或自绘，不要修改条目状态。
func _render_entry_view(_p_view_state: MenuEntryViewState) -> void:
	pass


## 在编辑器且尚未接管真实状态时，按 preview_* 字段刷新模拟显示。[br]
## 运行时不执行。[br]
## 由导出属性 setter 和子类初始化末尾触发，不修改 visible。
func _refresh_standalone_preview() -> void:
	if not Engine.is_editor_hint() or _has_applied_state:
		return
	show_editor_preview()
