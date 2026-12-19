@tool
@icon("res://addons/menu_box/icons/menu_entry_view_base.svg")
class_name MenuEntryViewBase
extends PanelContainer


##
## 菜单条目视图基类：处理状态接收、预览和皮肤引用，把绘制留给子类。
##
## [MenuPresenter] 在创建或复用一个视图时调用 [method apply_state] 与
## [method set_focused]，并在选中皮肤时调用 [method apply_skin_style]。
## 子类覆写 [method _render_entry_view]，从 [MenuEntryViewState] 读取文本与状态，
## 自行搭建节点、修改颜色或播放动画即可。基类默认不绘制任何可见内容。[br]
## 场景预放的视图不必继承本类；展示器仍按鸭子类型调用这些同名方法。
## 继承本类的视图则自动获得编辑器预览、统一快照和皮肤数据传递。[br]
## 本类不读取输入、不申请键盘焦点，也不修改会话状态。
##


## 场景中预先设置的条目标识，也由 [method apply_state] 更新。[br]
## 展示器扫描预放视图时读取 [method get_entry_id]，预览标题为空时用它作回退。
@export var entry_id: StringName = &"":
	set(p_value):
		entry_id = p_value
		_refresh_standalone_preview()

## 编辑器独立预览的标题；为空时依次使用 [member entry_id] 和“菜单条目”。
@export var preview_label: String = "":
	set(p_value):
		preview_label = p_value
		_refresh_standalone_preview()

## 编辑器独立预览的值文本，默认“预览”；为空时值文本为空。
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


## 最近一次交给子类的显示快照；尚未收到状态或预览前为 null。
var _view_state: MenuEntryViewState = null

## 最近一次由展示器传入的样式，默认 null 表示沿用默认外观。
var _skin_style: MenuEntryStyle = null

## 当前视觉是否按聚焦状态绘制，不代表会话焦点或键盘焦点。
var _is_focused: bool = false

## 当前视觉是否按可用状态绘制，不代表业务条目的实时状态。
var _is_enabled: bool = true

## 是否已经收到真实条目状态；为 true 时导出属性不再触发独立预览。
var _has_applied_state: bool = false


## 初始化基础交互属性，并移除 PanelContainer 的默认可见面板。
##
## 子类若定义自己的 [code]_init[/code]，应先调用 [code]super()[/code]；[br]
## 子类需要面板时自行添加子节点或覆盖 panel 样式，无需修改本类。
func _init() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE


## 接收一份真实条目状态，更新可见性并重绘视图。
##
## [param p_entry] 为 null 时直接返回，保留现有显示与接管状态。[br]
## 非 null 时替换显示快照，保留当前焦点外观，并调用 [method _render_entry_view]。[br]
## 本方法不聚焦条目、不修改可用性或任何菜单状态。
func apply_state(p_entry: MenuEntryState) -> void:
	if p_entry == null:
		return
	_has_applied_state = true
	entry_id = p_entry.id
	_is_enabled = p_entry.is_enabled
	visible = p_entry.is_visible
	_view_state = MenuEntryViewState.new(p_entry, _is_focused)
	_render_entry_view(_view_state)


## 设置是否绘制焦点外观，只更新本地视觉并重绘。
##
## [param p_focused] 为 true 表示当前焦点；不申请键盘焦点，也不修改会话状态。
func set_focused(p_focused: bool) -> void:
	_is_focused = p_focused
	if _view_state != null:
		_view_state.focused = p_focused
		_render_entry_view(_view_state)


## 设置是否绘制为可用状态，只更新本地视觉并重绘。
##
## [param p_enabled] 为 false 时子类可降低透明度或改变颜色；不修改条目状态。
func set_enabled(p_enabled: bool) -> void:
	_is_enabled = p_enabled
	if _view_state != null:
		_view_state.enabled = p_enabled
		_render_entry_view(_view_state)


## 接收展示器解析后的皮肤样式，保存引用并触发一次重绘。
##
## [param p_style] 可为 null，表示恢复默认外观。基类只保存并重绘；[br]
## 子类可覆写此方法先调整布局，或在 [method _render_entry_view] 中读取
## [method get_skin_style]。样式资源由调用方拥有，本类不修改它。
func apply_skin_style(p_style: MenuEntryStyle) -> void:
	_skin_style = p_style
	if _view_state != null:
		_render_entry_view(_view_state)


## 退出真实状态接管，用 preview_* 属性生成模拟快照并重绘。
##
## 不改变自身 visible、entry_id 或任何菜单状态；编辑器和运行时均可调用。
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


## 返回预放视图声明的 kind；默认 [code]&""[/code] 表示服务任意类型。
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


## 返回当前是否按焦点绘制；不代表会话焦点或键盘焦点。
func is_focused() -> bool:
	return _is_focused


## 返回当前是否按可用状态绘制；不代表业务条目的实时状态。
func is_enabled() -> bool:
	return _is_enabled


## 返回最近一次显示快照；尚无数据时为 null。
##
## 返回对象归本视图所有，调用方只应读取，不应改写后期待菜单状态同步。
func get_view_state() -> MenuEntryViewState:
	return _view_state


## 返回展示器最近传入的皮肤样式；没有匹配样式时为 null。
func get_skin_style() -> MenuEntryStyle:
	return _skin_style


## 子类覆写的绘制入口，接收本次状态、焦点和预览数据的统一快照。
##
## [param _p_view_state] 是刚生成的新快照，调用方保证非 null。[br]
## 基类实现为空。建议只在这里根据快照更新节点或自绘，不要修改条目状态。
func _render_entry_view(_p_view_state: MenuEntryViewState) -> void:
	pass


## 在编辑器且尚未接管真实状态时，按 preview_* 字段刷新模拟显示。
##
## 运行时不执行；由导出属性 setter 和子类初始化末尾触发，不修改 visible。
func _refresh_standalone_preview() -> void:
	if not Engine.is_editor_hint() or _has_applied_state:
		return
	show_editor_preview()
