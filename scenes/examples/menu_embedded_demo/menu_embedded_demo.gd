extends MenuShowcaseBase


##
## 内嵌子菜单与双来源演示。
##
## 界面、页眉、两个入口标签、返回结果栏，以及两条内嵌菜单的全部节点，
## 均静态声明在 menu_embedded_demo.tscn 中。脚本只负责装配控制器、绑定信号、
## 为内嵌视图分配高度、响应标签单击并展示内层返回值。
## 两个外层选项都显式声明 dim_outer = 0.0：进入任一条内层时不遮暗、不变暗外层。
##


## 外层「画面工坊」选项的条目 id。
const ENTRY_SCENE: StringName = &"scene_option"

## 外层「发布工坊」选项的条目 id。
const ENTRY_SOURCE: StringName = &"source_option"

## 当前外层焦点入口展开时为内嵌舞台保留的最小高度。
const ENTRY_STAGE_MIN_HEIGHT: float = 300.0


## 两个由展示器自动创建的 MenuEntryViewEmbedded，以条目 id 为键。
var _views: Dictionary[StringName, MenuEntryViewEmbedded] = {}

## 刚从内层返回的入口暂时收起舞台区，直到外层焦点离开或重新进入。
var _collapsed_entry: StringName = &""


## 外层菜单的输入路由器，负责鼠标与键盘操作。
@onready var _router: MenuInputRouter = $OuterRouter

## 外层菜单控制器，负责装配静态声明的页面与条目。
@onready var _controller: MenuController = $OuterController

## 外层菜单展示器，为入口按会话创建并管理内嵌视图。
@onready var _presenter: MenuPresenter = $OuterPresenter

## 「画面工坊」入口标签，单击后把外层焦点移到对应选项。
@onready var _scene_tab: Button = $PageMargin/PageColumn/EntryTabs/SceneTab

## 「发布工坊」入口标签，单击后把外层焦点移到对应选项。
@onready var _source_tab: Button = $PageMargin/PageColumn/EntryTabs/SourceTab

## 展示内层返回数据或取消状态的结果标签。
@onready var _return_value: Label = $PageMargin/PageColumn/ReturnPanel/ReturnRow/ReturnValue


func _ready() -> void:
	back_button = $PageMargin/PageColumn/Header/BackToHubButton
	page_title_label = $PageMargin/PageColumn/Header/Titles/PageTitle
	back_button.pressed.connect(_return_to_hub)
	_scene_tab.pressed.connect(_on_tab_pressed.bind(ENTRY_SCENE))
	_source_tab.pressed.connect(_on_tab_pressed.bind(ENTRY_SOURCE))
	# 鼠标悬停条目与点击确认从外层开始就生效；内嵌激活时插件会同步给内层路由器。
	_router.mouse_input_enabled = true
	if not _controller.setup():
		push_error("内嵌演示：外层菜单控制器装配失败。")
		return
	for entry_id: StringName in [ENTRY_SCENE, ENTRY_SOURCE]:
		var view: MenuEntryViewEmbedded = _presenter.get_view(entry_id) as MenuEntryViewEmbedded
		if view == null:
			push_error("内嵌演示：未创建入口 %s 的内嵌视图。" % entry_id)
			continue
		_views[entry_id] = view
		view.embedded_returned.connect(_on_embedded_returned)
	_controller.stack.focus_changed.connect(_on_outer_focus_changed)
	_refresh_shell()


## 按外层焦点调整两张内嵌视图的高度。内嵌视图是空壳 PanelContainer，
## 内容按设计高度自适应，因此只有当前入口分配舞台高度，其余折叠为 0 高。
func _refresh_shell() -> void:
	if _controller == null or _controller.stack == null:
		return
	var session: MenuSession = _controller.stack.get_active_session()
	if session == null or session.state == null:
		return
	var focus_id: StringName = session.state.focus_id
	if _collapsed_entry != &"" and _collapsed_entry != focus_id:
		_collapsed_entry = &""
	for entry_id: StringName in _views.keys():
		var view: MenuEntryViewEmbedded = _views[entry_id]
		if view == null:
			continue
		var expanded: bool = entry_id == focus_id and entry_id != _collapsed_entry
		view.size_flags_vertical = (
			Control.SIZE_EXPAND_FILL if expanded else Control.SIZE_FILL
		)
		view.custom_minimum_size = Vector2(0.0, ENTRY_STAGE_MIN_HEIGHT) if expanded else Vector2.ZERO
	set_tab_active(_scene_tab, focus_id == ENTRY_SCENE)
	set_tab_active(_source_tab, focus_id == ENTRY_SOURCE)


## 外层焦点改变时收起已离开入口的舞台，并同步入口标签与视图高度。
func _on_outer_focus_changed(_p_previous: StringName, p_current: StringName) -> void:
	if _collapsed_entry != &"" and _collapsed_entry != p_current:
		_collapsed_entry = &""
	_refresh_shell()


## 标签只负责移动外层会话的焦点，展示器会激活新入口的内嵌视图并释放旧入口的内层实例。
func _on_tab_pressed(p_entry_id: StringName) -> void:
	if _controller == null or _controller.stack == null:
		return
	var session: MenuSession = _controller.stack.get_active_session()
	if session == null or session.state == null:
		return
	if session.state.focus_id == p_entry_id:
		if _collapsed_entry != p_entry_id:
			return
		# 返回后焦点仍停在这个入口，内层已收起；先移开再回来，让插件重新创建内层实例。
		var other_id: StringName = ENTRY_SOURCE if p_entry_id == ENTRY_SCENE else ENTRY_SCENE
		if session.set_focus(other_id):
			session.set_focus(p_entry_id)
		return
	session.set_focus(p_entry_id)


## 接收内嵌视图返回的数据或取消状态，更新结果栏并暂时收起该入口。
func _on_embedded_returned(
	p_entry_id: StringName, p_value: Variant, p_cancelled: bool,
) -> void:
	_collapsed_entry = p_entry_id
	_return_value.text = _format_return_value(p_entry_id, p_value, p_cancelled)
	_refresh_shell()


## 把内层带回的原始数据整理为面向读者的一行中文说明，返回值本身不被改写。
func _format_return_value(
	p_entry_id: StringName, p_value: Variant, p_cancelled: bool,
) -> String:
	var name: String = "① 画面工坊" if p_entry_id == ENTRY_SCENE else "② 发布工坊"
	var value_field: String = "lighting" if p_entry_id == ENTRY_SCENE else "audience"
	var value_label: String = "光线" if p_entry_id == ENTRY_SCENE else "可见范围"
	var payload: Dictionary[String, Variant] = {}
	if p_cancelled:
		return "来自 %s：已取消（Esc），没有带回值；外层焦点已恢复并留在该入口。" % name
	if p_value is Dictionary:
		payload.assign(p_value as Dictionary)
	if payload.has(value_field):
		var detail: String = "%s「%s」" % [value_label, str(payload[value_field])]
		if payload.has("confirmed"):
			detail += "（子页已确认）" if bool(payload["confirmed"]) else "（子页取消，保留原值）"
		return "来自 %s：带回%s · 外层焦点已恢复。" % [name, detail]
	return "来自 %s：带回值 %s · 外层焦点已恢复。" % [name, str(p_value)]


## 内层正在接管输入时让路由器的 Esc 处理优先，内层已收起时由基类返回总入口。
func _is_escape_handled() -> bool:
	for view: MenuEntryViewEmbedded in _views.values():
		if view != null and view.is_embedded_active():
			return false
	return true
