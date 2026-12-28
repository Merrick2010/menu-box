@tool
@icon("res://addons/menu_box/icons/menu_presenter.svg")
class_name MenuPresenter
extends Node


##
## 菜单展示器。
##
## 把活动会话的条目状态同步为 Control 视图，并处理焦点、可见性、鼠标交互与拒绝反馈。[br]
## 按约定优先级选择预放视图、自定义场景、内嵌视图、工厂或通用视图，并按 [member skin] 匹配外观。[br]
## 只负责呈现，不修改菜单业务状态，也不处理标题、音频或过场动画。[br]
## 另提供不连接菜单栈、不修改菜单状态的编辑器预览通道。
##


## 菜单操作被会话或栈拒绝时同步发出，供所有者播放音效、抖动等反馈。[br]
## 普通绑定转发菜单栈的拒绝。固定模式仅在固定会话为活动会话时转发。[br]
## [param entry_id] 是拒绝携带的标识，通常为被操作的条目 id。
## 无焦点或栈级错误时也可能为空标识或页面 id。[br]
## [param reason] 是 [MenuResult.RejectionReason] 中的拒绝原因。
## 正常但无变化的结果不触发本信号，展示器自身不播放任何反馈。
signal feedback_requested(entry_id: StringName, reason: MenuResult.RejectionReason)


## 配置了内嵌内容的条目自动采用的视图场景。
const EMBEDDED_VIEW_SCENE: PackedScene = preload(
	"res://addons/menu_box/nodes/views/menu_entry_view_embedded.tscn"
)


@export_group("Presentation")
## 承载条目视图的容器控件。[br]
## 受管视图挂为它的直接子节点，并按条目顺序依次移到从索引 0 开始的位置。
## 预放视图也只从直接子节点扫描，非 Control 子节点不参与。[br]
## 为 null 时无法扫描或同步，运行时保留空视图集合，预览也不会启动。[br]
## bind 系列以容器参数覆盖本字段，unbind 保留它。运行时直接赋值后需 refresh。
@export var view_container: Control = null

## 可选的条目视图模板场景。[br]
## 没有兼容的预放视图且工厂未返回 Control 时，为每个新条目实例化一次。
## 根节点须为 Control。否则释放非 null 的实例、推送警告并回退为通用视图。[br]
## 模板实例归展示器管理，移除或清理时摘除并延后释放。
## 修改本字段不会自动替换已有视图，需 refresh 或等待该条目创建新视图。
@export var entry_view_scene: PackedScene = null

@export_group("Skin")
## 可选的菜单皮肤。[br]
## 每次同步视图时通过 [method MenuSkin.get_style_for] 为条目选择样式，
## 再调用视图可选的 apply_skin_style(style) 方法。[br]
## 未匹配时传入 null。[br]
## 皮肤只影响实现了该方法的视图，预放视图和自定义脚本都可以采用。[br]
## 修改本字段后需调用 [method refresh] 才会重新应用已存在的视图。
@export var skin: MenuSkin = null


## 已绑定并用于展示的菜单栈。[br]
## 只由 [method bind]、[method bind_session] 写入，由 [method unbind] 清空。
## 非 null 时展示器连接其会话切换、状态、焦点与拒绝信号。[br]
## 直接给该字段赋值不会建立连接或同步视图。展示器不拥有栈的生命周期。
var stack: MenuStack = null

## 可选的输入路由器，用于把悬停与左键点击转成菜单意图。[br]
## 指针处理先检查 [member MenuInputRouter.mouse_input_enabled] 再请求聚焦或激活。
## 为 null、该开关关闭或路由器总开关关闭时不生成意图，不播放拒绝反馈。[br]
## bind 系列写入本字段，unbind 清空。展示器只引用，不拥有其生命周期。
var router: MenuInputRouter = null

## 是否固定到指定会话而不是跟随栈顶会话。[br]
## [method bind] 设为 false，[method bind_session] 设为 true，unbind 恢复 false。[br]
## 固定时展示会话取 [member _pinned_session]，各信号处理器也会检查当前活动会话。
var _is_pinned: bool = false

## 固定展示的会话，仅在 [member _is_pinned] 为 true 时有意义，未绑定时为 [code]null[/code]。[br]
## bind_session 写入，bind 与 unbind 清空。可为 null，此时固定展示为空。
## 它不必是栈顶，展示器也不拥有其生命周期。
var _pinned_session: MenuSession = null

## 当前直接监听变化的固定会话，未绑定时为 [code]null[/code]。[br]
## 只由 [_connect_pinned_session] 写入、[_disconnect_pinned_session] 清空。[br]
## 重绑时仍用本字段断开旧会话，不依赖已经写入的新目标。它只为不在栈顶的固定会话
## 补发同步通知，不拥有会话。
var _signal_session: MenuSession = null

## 可选的条目视图工厂，未设置时取无效的 [code]Callable()[/code]。[br]
## 需要新视图且无兼容预放视图时，以 [code](p_entry: MenuEntryState)[/code] 同步调用它。[br]
## 示例参数名：[code]p_entry[/code] 是待创建视图的完整条目状态，可按实现需要改名。[br]
## 返回类型须为 [Control]。[br]
## 只有返回 Control 才采用，null 或其它返回值都继续回退。[br]
## 已复用的视图不会再次调用工厂。运行时可赋值，变更后需 refresh 才重建现有视图。
var entry_view_factory: Callable = Callable()

## 运行时通道的 entry id 到视图实例映射，可为空。[br]
## 包含采用的预放视图与展示器创建的受管视图，不含未采用的预放候选。
## 由 [method _sync_views] 填充、[method _remove_view] 删除，清理或切换会话时清空。
var _views: Dictionary[StringName, Control] = {}

## 运行时映射中每个 entry id 对应的条目 kind，可为空。[br]
## 在创建或采用视图时记录 entry.kind，与当前 kind 不同则重建该视图。
## 与 [member _views] 同步增删，不保存未采用预放视图声明的 kind。
var _view_kinds: Dictionary[StringName, StringName] = {}

## 从容器直接子节点扫描到的候选预放视图，按 entry id 索引，可为空。[br]
## 每个 id 只保留先扫描到的合法候选。重新扫描会先清空整组映射，再按当前节点填充。
## 展示器只借用被采用的视图，不拥有这些场景节点的生命周期。
var _scene_views: Dictionary[StringName, Control] = {}

## 候选预放视图声明的可选 kind，键与 [member _scene_views] 对应。[br]
## 缺失、空值或空 StringName 表示通配。非空时须与条目 kind 相等才可采用。
var _scene_view_kinds: Dictionary[StringName, StringName] = {}

## 运行时映射中当前采用自场景预放的 entry id 集合，值仅作标记，可为空。[br]
## [method _create_view] 采用预放视图时写入，[method _remove_view] 据此只隐藏并
## 清除焦点外观，而不摘除或释放。移除时从集合擦除。
var _adopted_ids: Dictionary[StringName, bool] = {}

## 编辑器预览通道当前读取的会话，未绑定时为 [code]null[/code]。[br]
## [method preview_session] 设置，[method clear_editor_preview] 清空。
## 展示器只读取其 state，不修改也不拥有该会话。
var _preview_session: MenuSession = null

## 编辑器预览通道的 entry id 到视图实例映射，可为空。[br]
## 包含采用的预放视图与预览临时创建的视图，按 id 与 kind 复用。
## 由 [method _sync_preview_views] 维护，与运行时 [member _views] 分离。
var _preview_views: Dictionary[StringName, Control] = {}

## 编辑器预览映射中每个 entry id 创建或采用视图时的条目 kind，可为空。[br]
## 用于识别 kind 变化并重建预览视图。与 [member _preview_views] 同步增删。
var _preview_kinds: Dictionary[StringName, StringName] = {}

## 编辑器预览通道中当前采用自场景预放的 entry id 集合，值仅作标记，可为空。[br]
## [method _remove_preview_view] 据此恢复原可见性与独立预览外观，不摘除或释放视图。
var _preview_adopted_ids: Dictionary[StringName, bool] = {}

## 编辑器预览启动时记录的预放视图原始 visible，按 entry id 索引，可为空。[br]
## 结束预览或移除采用的视图时据此恢复。只记录可见性，不记录原始子节点顺序。
var _preview_original_visibility: Dictionary[StringName, bool] = {}

## 当前是否处于编辑器预览通道，仅在编辑器预览期间为 [code]true[/code]。[br]
## [method preview_session] 收到非 null 会话且 view_container 非 null 时置为 true，
## [method clear_editor_preview] 复位。[method refresh] 据此选择重建预览或运行时视图。
var _is_editor_preview_active: bool = false

## 激活编辑器预览时使用的容器，即当时的 view_container，未绑定时为 [code]null[/code]。[br]
## 预览同步用它检查父节点并调整顺序。重复预览时与当前 view_container 比较决定是否重启。
var _preview_container: Control = null

## 当前连接布局变化通知的运行时容器，未绑定时为 [code]null[/code]。[br]
## 绑定运行时容器时记录，重新绑定或解绑时断开旧通知。为 null 时不监听布局变化。
var _layout_container: Control = null

## 是否已经安排了运行时窗口的首次布局采集。[br]
## 首次同步窗口策略时置为 true，采集函数等待一帧后复位。避免同一帧的多次焦点或布局
## 通知重复安排采集。不改变策略缓存或条目状态。
var _window_initialization_pending: bool = false

## 上次同步运行时视图时对应的菜单状态。[br]
## 与 [member _layout_policy] 一起识别策略替换，避免把上一策略重排后的临时坐标当作新布局。
var _layout_policy_state: MenuState = null

## 上次同步运行时视图时使用的导航策略实例。[br]
## 实例或状态变化时清除各条目的旧矩形，并为新的窗口策略重新测量完整布局。
var _layout_policy: NavigationPolicy = null

## 运行时通道中由二维窗口临时调整列数的网格容器。[br]
## 未调整过时为 null。恢复时若当前值仍是最后写入的列数，就写回作者列数。
var _runtime_grid_source: GridContainer = null

## 最近一次接管时 [member _runtime_grid_source] 的作者列数。[br]
## 只用于恢复仍未被作者改动的值。作者主动改列数时保留新值，下次接管以新值为基准。
var _runtime_grid_authored_columns: int = 0

## 展示器最近一次写入 [member _runtime_grid_source] 的列数。[br]
## 用于区分二维窗口的临时改列与作者随后主动设置的列数。只有当前值仍等于本字段时才恢复。
var _runtime_grid_applied_columns: int = 0

## 是否已经安排了编辑器预览窗口的首次布局采集。[br]
## 与运行时标记分开，预览等待一帧后复位。不改变预览会话或策略缓存。
var _preview_window_initialization_pending: bool = false

## 上次同步预览视图时对应的菜单状态。[br]
## 与 [member _preview_layout_policy] 一起识别预览策略替换，避免复用其他策略的几何信息。
var _preview_layout_state: MenuState = null

## 上次同步预览视图时使用的导航策略实例。[br]
## 实例或状态变化时清除预览条目的旧矩形，并让新的窗口策略重新采集布局。
var _preview_layout_policy: NavigationPolicy = null

## 编辑器预览通道中由二维窗口临时调整列数的网格容器。[br]
## 与运行时通道分开保存，未调整过时为 null。预览结束时恢复作者列数。
var _preview_grid_source: GridContainer = null

## [member _preview_grid_source] 在调整前的作者列数。[br]
## 运行时与预览可能使用同一容器，各自保留原值，避免互相覆盖。
var _preview_grid_authored_columns: int = 0

## 本次路由意图对应的条目视图，未绑定时为 null。[br]
## 在意图派发前记录，结果通知到达后据此选择需要播放提示音的条目。
var _feedback_view: Control = null

## 本次路由意图对应条目的样式，未绑定时为 null。[br]
## 在意图派发前从皮肤解析，结果通知到达后用于取得对应槽位的提示音。
var _feedback_style: MenuEntryStyle = null

## 本次经展示器悬停入口发起、尚在等待路由处理的条目标识，未悬停时为 null。[br]
## 只用于区分展示器自身的鼠标悬停聚焦与外部显式聚焦，调用返回后立即清空。
var _hover_focus_request: StringName = &""

## 本次路由意图是否由展示器的鼠标悬停入口发起，结果处理后立即清空。[br]
## 仅在路由成功生成并同步处理聚焦意图时参与移动音效判断。
var _feedback_hover_focus: bool = false


## 绑定菜单栈、可选路由器和容器，取消固定并立即为当前活动会话建立视图。[br]
## 先结束预览、断开旧栈信号并清理旧运行时视图，再保存参数、扫描预放视图。
## 重复调用不会保留旧会话的视图或旧栈连接。[br]
## [param p_stack] 是要跟随的菜单栈，可为 null。此时仍保存路由器和容器、扫描并隐藏
## 预放候选，但不连接信号也不建立视图。[br]
## [param p_router] 是可选鼠标路由器。[br]
## [param p_container] 是可选目标容器。传入时覆盖 [member view_container]。[br]
## 无返回值，不拥有传入对象，也不修改固定目标以外的业务状态。
func bind(
	p_stack: MenuStack,
	p_router: MenuInputRouter = null,
	p_container: Control = null,
) -> void:
	_is_pinned = false
	_pinned_session = null
	_bind_stack(p_stack, p_router, p_container)


## 绑定菜单栈并把展示器固定到指定会话，其他会话成为活动会话时保留当前视图。[br]
## 先置固定标志并设置目标，再执行与 [method bind] 相同的清理、保存和扫描。
## 不验证目标是否在栈中。栈非 null 时会直接监听固定会话的状态与焦点信号，
## 因此目标即使空闲，其视图仍会刷新。[br]
## 重新绑定或解绑会断开旧目标的直连。
## [param p_stack] 是菜单栈，可为 null。为 null 时保存字段后直接返回，
## 不连接信号，即使固定会话非 null 也不会首次同步视图。[br]
## [param p_session] 是要固定展示的会话，可为 null。为 null 时不建立视图，
## 直到宿主重新绑定或切换固定目标。[br]
## [param p_router] 是可选鼠标路由器。[br]
## [param p_container] 是可选目标容器。传入时覆盖 [member view_container]。[br]
## 无返回值，不修改会话或栈的业务状态。
func bind_session(
	p_stack: MenuStack,
	p_session: MenuSession,
	p_router: MenuInputRouter = null,
	p_container: Control = null,
) -> void:
	_is_pinned = true
	_pinned_session = p_session
	_bind_stack(p_stack, p_router, p_container)


## 返回固定展示的会话，无参数。[br]
## 未固定，或固定目标本身为 null 时返回 null。它不必是栈顶，也不验证仍在栈中。
func get_pinned_session() -> MenuSession:
	if not _is_pinned:
		return null
	return _pinned_session


## 判断是否固定到 [param p_session]，按对象引用比较。[br]
## [param p_session] 是待比较的会话，可为 null。未固定时始终返回 false。[br]
## [b]返回：[/b]已固定且目标与参数为同一对象时为 true。固定到 null 时仅 null 返回 true。
## 本方法不检查会话是否在栈中，也不修改状态。
func is_pinned_to(p_session: MenuSession) -> bool:
	return _is_pinned and _pinned_session == p_session


## 返回展示器实际呈现的会话，无参数。[br]
## 固定时直接返回 [member _pinned_session]，即使它不是栈顶或不在栈中。
## 未固定时 stack 为 null 返回 null，否则返回 stack.get_active_session()，空栈也为 null。[br]
## 本方法只选择来源，不检查 state 是否为 null，也不创建或修改会话。
func get_presented_session() -> MenuSession:
	if _is_pinned:
		return _pinned_session
	if stack == null:
		return null
	return stack.get_active_session()


## 完成旧绑定清理、字段保存、预放扫描、信号连接与首次视图同步。[br]
## [param p_stack] 是新菜单栈，可为 null。为 null 时保存其余字段并扫描后直接返回。[br]
## [param p_router] 是新的可选路由器，写入 [member router]，不连接其信号。[br]
## [param p_container] 是新的可选容器，写入 [member view_container]。[br]
## 顺序为清除预览、断开旧栈信号、清理运行时视图、保存字段、扫描并隐藏候选。
## 栈非 null 时连接四个通知信号，仅当实际呈现会话非 null 时同步视图。
## 无返回值，不改固定标志。
func _bind_stack(
	p_stack: MenuStack,
	p_router: MenuInputRouter,
	p_container: Control,
) -> void:
	clear_editor_preview()
	_disconnect_stack()
	_clear_views()
	_disconnect_layout_container()
	stack = p_stack
	router = p_router
	view_container = p_container
	_connect_router()
	_connect_layout_container()
	_scan_scene_views()
	if stack == null:
		return
	stack.active_session_changed.connect(_on_active_session_changed)
	stack.changed.connect(_on_stack_changed)
	stack.focus_changed.connect(_on_stack_focus_changed)
	stack.action_rejected.connect(_on_stack_action_rejected)
	_connect_pinned_session()
	if get_presented_session() != null:
		_sync_views()


## 结束预览并解绑：断开菜单栈信号、清理运行时视图，并清空栈与路由器引用。[br]
## 保留 [member view_container]，取消固定状态，清空预放视图扫描缓存。[br]
## 采用的预放视图只隐藏并清除焦点外观。受管视图摘除并延后释放。[br]
## 不释放展示器自身，不改变栈或会话的业务状态。无参数、无返回值。
func unbind() -> void:
	clear_editor_preview()
	_disconnect_stack()
	_clear_views()
	_disconnect_layout_container()
	stack = null
	router = null
	_is_pinned = false
	_pinned_session = null
	_scene_views.clear()
	_scene_view_kinds.clear()


## 按当前绑定、容器与工厂设置立即重建当前通道的全部视图。[br]
## 预览激活时，记下预览会话后清理预览，再用同一会话重新进入预览，不转为运行时绑定。[br]
## 否则清理运行时视图、重新扫描并隐藏候选预放视图，再按当前活动或固定会话同步。
## 无栈、无容器或无可呈现状态时保持空视图。[br]
## 可用于运行时修改容器、工厂或视图场景之后。无参数、无返回值，
## 仍使用已有 MenuSession，不修改菜单业务状态。
func refresh() -> void:
	if _is_editor_preview_active:
		var preview_session: MenuSession = _preview_session
		clear_editor_preview()
		preview_session(preview_session)
		return
	_clear_views()
	_scan_scene_views()
	_sync_views()


## 用 [param p_session] 的状态驱动编辑器预览，不连接菜单栈，也不绑定鼠标输入。[br]
## [param p_session] 是提供 state 的预览会话，可为 null。为 null 时等价于
## [method clear_editor_preview] 并直接返回。[br]
## 预览已激活且 [member _preview_container] 有效并等于当前 view_container 时，
## 只替换预览会话并刷新视图。同 id 同 kind 复用，不重新扫描预放视图。[br]
## 否则先清理旧预览。当前 view_container 为 null 时直接返回。有效时激活预览，
## 记录容器、扫描直接子节点并保存预放视图原可见性，再同步。[br]
## 新视图优先级为兼容的预放视图、条目自己的 view_scene、自动内嵌视图、有效的工厂 Control、
## 全局视图场景、通用 [MenuEntryViewDefault]。
## 新建实例不设 owner。无返回值，不修改 p_session、栈或路由器的绑定。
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


## 结束编辑器预览，释放临时视图并恢复预放视图的可见性与独立预览外观。[br]
## 未激活时只清空预览会话引用并返回。无参数、无返回值，重复调用安全。[br]
## 激活时先恢复记录的原始 visible，再移除预览映射：采用的视图恢复原可见性，
## 有 show_editor_preview 则调用它，否则只清除焦点外观。临时视图摘除并延后释放。[br]
## 预放视图不被释放，容器中的原始顺序不会还原。最后清除活跃标志、预览会话、
## 预览容器、预放候选映射与原始可见性记录。不影响运行时的 [member _views]。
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


## 返回 [param p_entry_id] 当前对应的受管视图。[br]
## [param p_entry_id] 是要查询的条目标识，不做额外格式校验。[br]
## 先检查运行时 [member _views]：存在该键就返回其结果。否则查预览
## [member _preview_views]。仅被扫描并隐藏、未被采用的预放视图不在任一映射中。[br]
## [b]返回：[/b]找到的 Control。两侧都没有时返回 null。无副作用。
func get_view(p_entry_id: StringName) -> Control:
	if not _views.has(p_entry_id):
		return _preview_views.get(p_entry_id) as Control
	return _views.get(p_entry_id) as Control


## 断开本展示器连接的全部通知信号，并清空直接监听会话的引用。[br]
## 先经 [_disconnect_pinned_session] 解除固定会话的直连，再在当前 [member stack] 非 null 时
## 仅检查并断开 active_session_changed、changed、focus_changed、action_rejected 上本实例的回调。[br]
## 不移除其他监听者，不清理视图，也不清空 stack 或固定目标。重复调用安全，无参数、无返回值。
func _disconnect_stack() -> void:
	_disconnect_pinned_session()
	_disconnect_router()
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


## 连接当前路由器的意图生成与处理通知，无参数、无返回值。[br]
## [member router] 为 null 时直接返回。已连接的同一回调不会重复连接。[br]
## 意图生成时记录来源视图，处理完成后按最终结果让该视图播放自己的提示音。
func _connect_router() -> void:
	if router == null:
		return
	if not router.intent_generated.is_connected(_on_router_intent_generated):
		router.intent_generated.connect(_on_router_intent_generated)
	if not router.intent_processed.is_connected(_on_router_intent_processed):
		router.intent_processed.connect(_on_router_intent_processed)
	if not router.enabled_toggled.is_connected(_on_router_pointer_state_changed):
		router.enabled_toggled.connect(_on_router_pointer_state_changed)
	if not router.mouse_input_toggled.is_connected(_on_router_pointer_state_changed):
		router.mouse_input_toggled.connect(_on_router_pointer_state_changed)


## 断开本展示器与当前路由器的通知，无参数、无返回值。[br]
## 只移除本实例的回调，其他监听者保持连接。
func _disconnect_router() -> void:
	if router == null:
		return
	if router.intent_generated.is_connected(_on_router_intent_generated):
		router.intent_generated.disconnect(_on_router_intent_generated)
	if router.intent_processed.is_connected(_on_router_intent_processed):
		router.intent_processed.disconnect(_on_router_intent_processed)
	if router.enabled_toggled.is_connected(_on_router_pointer_state_changed):
		router.enabled_toggled.disconnect(_on_router_pointer_state_changed)
	if router.mouse_input_toggled.is_connected(_on_router_pointer_state_changed):
		router.mouse_input_toggled.disconnect(_on_router_pointer_state_changed)
	_feedback_view = null
	_feedback_style = null
	_feedback_hover_focus = false
	_hover_focus_request = &""


## 在路由意图派发前记录来源条目视图与样式，无返回值。[br]
## [param p_intent] 是即将派发的意图。只处理当前活动会话由本展示器呈现的情况。[br]
## 确认和取消读取当前焦点条目，激活读取意图指定的条目。移动音效改为在结果
## 通知中按新焦点目标解析，因此这里只记录悬停聚焦的来源。
func _on_router_intent_generated(p_intent: MenuIntent) -> void:
	_feedback_view = null
	_feedback_style = null
	_feedback_hover_focus = false
	if p_intent == null or stack == null:
		return
	var session: MenuSession = stack.get_active_session()
	if session == null or session.state == null or session != get_presented_session():
		return
	if (
		p_intent.kind == MenuIntent.Kind.FOCUS
		and _hover_focus_request != &""
		and p_intent.entry_id == _hover_focus_request
	):
		_feedback_hover_focus = true
	var entry: MenuEntryState = null
	match p_intent.kind:
		MenuIntent.Kind.CONFIRM, MenuIntent.Kind.CANCEL:
			entry = session.get_focused_entry()
		MenuIntent.Kind.ACTIVATE:
			entry = session.state.find_entry(p_intent.entry_id)
	if entry == null:
		return
	var view: Control = _views.get(entry.id) as Control
	if view == null or not is_instance_valid(view):
		return
	_feedback_view = view
	if skin != null:
		_feedback_style = skin.get_style_for(entry)


## 根据一次已派发意图的最终结果触发来源视图的提示音，无返回值。[br]
## [param p_intent] 是原始意图，[param p_result] 是最终结果。[br]
## 确认或激活成功播放确认音，包括动作返回 [constant MenuResult.Kind.NONE] 留在本页。
## 禁用拒绝播放禁用确认音，接受取消播放取消音。[br]
## 实际移入新条目时由目标条目视图播放目标样式的移动音。[br]
## 只有展示器自身悬停引起的聚焦移动才受目标的悬停开关控制。[br]
## 其他拒绝和显式聚焦静音。[br]
## 直接调用菜单栈而不经路由器时不会记录来源，因此不播放。
func _on_router_intent_processed(
	p_intent: MenuIntent,
	p_result: MenuResult,
	_p_session: MenuSession,
	_p_entry: MenuEntryState,
) -> void:
	var view: Control = _feedback_view
	var style: MenuEntryStyle = _feedback_style
	var hover_focus: bool = _feedback_hover_focus
	_feedback_view = null
	_feedback_style = null
	_feedback_hover_focus = false
	if p_intent == null or p_result == null:
		return
	if p_intent.kind == MenuIntent.Kind.MOVE or (
		p_intent.kind == MenuIntent.Kind.FOCUS and hover_focus
	):
		_play_move_feedback(p_intent, p_result, hover_focus)
		return
	if view == null or not is_instance_valid(view):
		return
	if style == null or style.sound == null or not view.has_method("play_feedback_sound"):
		return
	var stream: AudioStreamWAV = null
	if p_intent.kind == MenuIntent.Kind.CONFIRM or p_intent.kind == MenuIntent.Kind.ACTIVATE:
		if p_result.kind == MenuResult.Kind.REJECTED:
			if p_result.reason == MenuResult.RejectionReason.ENTRY_DISABLED:
				stream = style.sound.disabled_confirm_sound
		else:
			stream = style.sound.confirm_sound
	elif (
		p_intent.kind == MenuIntent.Kind.CANCEL
		and p_result.kind == MenuResult.Kind.CANCEL_REQUESTED
	):
		stream = style.sound.cancel_sound
	if stream == null:
		return
	view.call("play_feedback_sound", stream)


## 根据成功的焦点移动结果，在目标条目视图上播放目标样式的移动音，无返回值。[br]
## [param p_intent] 是移动或聚焦的原始意图，[param p_result] 是处理结果。[br]
## [param p_hover_focus] 表示原意图是否由展示器自身的鼠标悬停入口发起。[br]
## 只接受 [constant MenuResult.Kind.FOCUS_MOVED]，目标必须属于当前正在呈现的
## 活动会话。边界、拒绝和未改变焦点均静音。显式聚焦不播。[br]
## 悬停时还须开启 [member MenuSound.play_move_sound_on_hover]。
## 缺失样式、流、视图或播放能力时静音。
func _play_move_feedback(
	p_intent: MenuIntent, p_result: MenuResult, p_hover_focus: bool
) -> void:
	if p_result.kind != MenuResult.Kind.FOCUS_MOVED or p_result.entry_id == &"":
		return
	if p_intent.kind == MenuIntent.Kind.FOCUS and not p_hover_focus:
		return
	if skin == null or stack == null:
		return
	var session: MenuSession = stack.get_active_session()
	if session == null or session.state == null or session != get_presented_session():
		return
	var target: MenuEntryState = session.state.find_entry(p_result.entry_id)
	if target == null:
		return
	var style: MenuEntryStyle = skin.get_style_for(target)
	if style == null or style.sound == null:
		return
	if (
		p_intent.kind == MenuIntent.Kind.FOCUS
		and not style.sound.play_move_sound_on_hover
	):
		return
	var stream: AudioStreamWAV = style.sound.move_sound
	if stream == null:
		return
	var view: Control = _views.get(target.id) as Control
	if view == null or not is_instance_valid(view):
		return
	if not view.has_method("play_feedback_sound"):
		return
	view.call("play_feedback_sound", stream)


## 为固定会话连接不经过菜单栈的状态与焦点通知，无参数、无返回值。[br]
## [member stack] 已由调用方保存，未固定或固定目标为 null 时不连接。成功连接后把目标写入
## [member _signal_session]。[br]
## 活动会话仍由栈转发，这两个回调会跳过它，避免重复同步。
func _connect_pinned_session() -> void:
	if not _is_pinned or _pinned_session == null:
		return
	_signal_session = _pinned_session
	_signal_session.changed.connect(_on_pinned_session_changed)
	_signal_session.focus_changed.connect(_on_pinned_session_focus_changed)


## 断开展示器对 [_signal_session] 的两个直连，并把记录清空，无参数、无返回值。[br]
## 会话已被释放时不访问其信号，只清除记录。[br]
## 没有记录时直接返回，不改变固定目标或栈。
func _disconnect_pinned_session() -> void:
	if _signal_session != null and is_instance_valid(_signal_session):
		if _signal_session.changed.is_connected(_on_pinned_session_changed):
			_signal_session.changed.disconnect(_on_pinned_session_changed)
		if _signal_session.focus_changed.is_connected(_on_pinned_session_focus_changed):
			_signal_session.focus_changed.disconnect(_on_pinned_session_focus_changed)
	_signal_session = null


## 按当前运行时会话的条目状态校对视图实例、顺序与显示内容。[br]
## stack 或 view_container 为 null，或呈现会话及其 state 为 null 时，先清空运行时视图
## 并返回。否则按 [member MenuState.entries] 顺序去重遍历，无参数、无返回值。[br]
## 保留 id 与 kind 均未变的视图。kind 变化先移除旧视图，缺失则经
## [method _create_view] 创建并记录 entry.kind，再连接 mouse_entered 与 gui_input
## （绑定 entry id）并由 [method _attach_view] 挂载。复用的视图若父节点不对也会重新挂载。[br]
## 每个视图先接受可选的 apply_skin_style（按皮肤选择或 null），再接受可选的 apply_state、visible = entry.is_visible、可选的
## set_focused（仅 entry.id == state.focus_id 为 true），再按条目顺序移到容器前部。[br]
## 最后移除已不在条目集合中的视图：采用的预放视图隐藏并清焦点，自建视图摘除后延后释放。
## 不修改条目或焦点。即使视图缺少 apply_state 或 set_focused，也继续同步可见性与顺序。
func _sync_views() -> void:
	if stack == null or view_container == null:
		_clear_views()
		return
	var session: MenuSession = get_presented_session()
	if session == null or session.state == null:
		_clear_views()
		return
	var state: MenuState = session.state
	var policy: NavigationPolicy = session.policy
	var window_policy: WindowNavigationPolicy = policy as WindowNavigationPolicy
	if _layout_policy_state != state or _layout_policy != policy:
		_restore_runtime_viewport_columns()
		_layout_policy_state = state
		_layout_policy = policy
		for entry: MenuEntryState in state.entries:
			entry.view_rect = Rect2()
		if window_policy != null:
			window_policy.invalidate_layout_cache(state)
	var window_ready: bool = window_policy == null or window_policy.is_layout_ready(state)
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
			_connect_native_view(view, entry.id)
			_attach_view(view)
		elif view.get_parent() != view_container:
			_attach_view(view)
		_apply_view_skin(view, entry)
		_apply_view_state(view, entry)
		view.visible = entry.is_visible
		_apply_view_focus(view, entry.id == state.focus_id)
		_apply_pointer_input(view)
		view_container.move_child(view, display_index)
		display_index += 1
	var existing_ids: Array[StringName] = []
	for entry_id: StringName in _views.keys():
		existing_ids.append(entry_id)
	for entry_id: StringName in existing_ids:
		if not valid_ids.has(entry_id):
			_remove_view(entry_id)
	if window_policy != null:
		if window_ready:
			_apply_runtime_window(state, window_policy)
		elif not _window_initialization_pending:
			_window_initialization_pending = true
			call_deferred("_finish_window_initialization")
	_refresh_embedded_dimensions(_views)
	call_deferred("_capture_view_layout")


## 在全部可见视图布局完成后记录原始几何，再裁出首屏窗口。[br]
## 运行时栈或会话已切换、展示器已释放时不写缓存。先等待一帧让容器完成排列，再把当前视图
## 矩形写入状态并交给策略保存。随后重新同步，此后的焦点移动都不再重建这份完整几何。
func _finish_window_initialization() -> void:
	if not is_inside_tree():
		_window_initialization_pending = false
		return
	await get_tree().process_frame
	_window_initialization_pending = false
	if stack == null or view_container == null:
		return
	var session: MenuSession = get_presented_session()
	if session == null or session.state == null:
		return
	var window_policy: WindowNavigationPolicy = session.policy as WindowNavigationPolicy
	if window_policy == null or window_policy.is_layout_ready(session.state):
		return
	_capture_view_layout_for(session.state)
	window_policy.remember_layout(session.state)
	_layout_policy_state = session.state
	_layout_policy = window_policy
	_sync_views()


## 按窗口策略设置运行时视图可见性，并把窗口条目移到容器前部。[br]
## [param p_state] 是当前呈现状态，[param p_policy] 是已准备好布局的窗口策略。
## 窗口外或状态隐藏的视图不可见。显示顺序与策略返回的标识顺序一致。
## 只调整受管视图，不创建或释放节点，不修改焦点。
func _apply_runtime_window(
	p_state: MenuState,
	p_policy: WindowNavigationPolicy,
) -> void:
	_sync_runtime_viewport_columns(p_state, p_policy)
	var presented: Array[StringName] = p_policy.get_presented_entry_ids(p_state)
	var shown: Dictionary[StringName, bool] = {}
	var display_index: int = 0
	for entry_id: StringName in presented:
		var view: Control = _views.get(entry_id) as Control
		if view == null or not is_instance_valid(view) or view.get_parent() != view_container:
			continue
		shown[entry_id] = true
		view.visible = true
		view_container.move_child(view, display_index)
		display_index += 1
	for entry: MenuEntryState in p_state.entries:
		if shown.has(entry.id) and entry.is_visible:
			continue
		var view: Control = _views.get(entry.id) as Control
		if view != null and is_instance_valid(view):
			view.visible = false


## 让运行时网格容器按当前窗口策略显示正确的列数。[br]
## [param p_state] 是当前状态，[param p_policy] 是正在应用的窗口策略。
## 第一次接管网格时保存作者列数。二维窗口使用实际可用列数，否则恢复作者列数。
## 非网格容器或列数未变化时不写入，不修改条目、焦点或策略。
func _sync_runtime_viewport_columns(
	p_state: MenuState,
	p_policy: WindowNavigationPolicy,
) -> void:
	var grid: GridContainer = view_container as GridContainer
	if grid == null:
		return
	if _runtime_grid_source != grid:
		_runtime_grid_source = grid
		_runtime_grid_authored_columns = grid.columns
		_runtime_grid_applied_columns = grid.columns
	elif grid.columns != _runtime_grid_applied_columns:
		_runtime_grid_authored_columns = grid.columns
		_runtime_grid_applied_columns = grid.columns
	var wanted: int = _runtime_grid_authored_columns
	var columns: int = p_policy.get_viewport_columns(p_state)
	if p_policy.has_grid_viewport() and columns > 0:
		wanted = columns
	if grid.columns != wanted:
		grid.columns = wanted
	_runtime_grid_applied_columns = grid.columns


## 把运行时网格容器恢复到接管前的作者列数。[br]
## 没有接管或容器已失效时只清空记录。重复调用安全，不修改其他布局属性或菜单状态。
func _restore_runtime_viewport_columns() -> void:
	if _runtime_grid_source != null and is_instance_valid(_runtime_grid_source):
		var unchanged_since_apply: bool = (
			_runtime_grid_source.columns == _runtime_grid_applied_columns
		)
		if unchanged_since_apply and _runtime_grid_source.columns != _runtime_grid_authored_columns:
			_runtime_grid_source.columns = _runtime_grid_authored_columns
	_runtime_grid_source = null
	_runtime_grid_authored_columns = 0
	_runtime_grid_applied_columns = 0


## 监听当前运行时容器的布局变化，无参数、无返回值。[br]
## 记录 [member view_container] 为 [member _layout_container]。非 null 时连接
## resized。[br]
## 若它是 [Container]，还连接 sort_children。[br]
## 两者都转为延后同步布局矩形。
## 不扫描、不创建视图，也不修改菜单状态。
func _connect_layout_container() -> void:
	_layout_container = view_container
	if _layout_container == null:
		return
	_layout_container.resized.connect(_on_view_layout_changed)
	var container: Container = _layout_container as Container
	if container != null:
		container.sort_children.connect(_on_view_layout_changed)


## 断开 [member _layout_container] 上本展示器连接的布局通知，无参数、无返回值。[br]
## 实例已失效或引用为 null 时只清空引用。只断开仍连接的 resized 与 sort_children，
## 保留其他监听者，不修改视图或菜单状态。
func _disconnect_layout_container() -> void:
	if _layout_container == null or not is_instance_valid(_layout_container):
		_layout_container = null
		return
	if _layout_container.resized.is_connected(_on_view_layout_changed):
		_layout_container.resized.disconnect(_on_view_layout_changed)
	var container: Container = _layout_container as Container
	if container != null and container.sort_children.is_connected(_on_view_layout_changed):
		container.sort_children.disconnect(_on_view_layout_changed)
	_layout_container = null


## 容器尺寸或布局变化时延后同步视图矩形，无参数、无返回值。[br]
## 只安排 [method _capture_view_layout] 延后执行，不立即写状态、不改焦点或发出信号。
func _on_view_layout_changed() -> void:
	call_deferred("_capture_view_layout")


## 把当前展示会话各条目的实际视图矩形同步到状态，无参数、无返回值。[br]
## 没有可展示会话或其状态时直接返回。否则委托 [method _capture_view_layout_for]，
## 写入各条目的 [member MenuEntryState.view_rect]，不改焦点或业务字段。
func _capture_view_layout() -> void:
	var session: MenuSession = get_presented_session()
	if session == null or session.state == null:
		return
	_capture_view_layout_for(session.state)


## 按 [param p_state] 的条目从运行时视图映射采集布局矩形。[br]
## [param p_state] 是当前呈现的状态。有受管视图且父节点为 [member view_container]
## 时写入 [method Control.get_rect]，坐标相对该容器。[br]
## 缺失或已无效时写入空矩形。[br]
## 不修改视图布局、不发出菜单通知，也不读取编辑器预览映射。
func _capture_view_layout_for(p_state: MenuState) -> void:
	for entry: MenuEntryState in p_state.entries:
		var view: Control = _views.get(entry.id) as Control
		if (
			view == null
			or not is_instance_valid(view)
			or view.get_parent() != view_container
		):
			entry.view_rect = Rect2()
		else:
			entry.view_rect = view.get_rect()


## 确保 [param p_view] 挂在当前 [member view_container] 的直接子节点下。[br]
## [param p_view] 是待挂载的 Control，调用方保证非 null。[br]
## 容器为 null 或视图已在其下时直接返回。若视图另有父节点，先摘除但不释放，
## 再调用 add_child 加入容器。无返回值，不改映射、owner 或可见性。
func _attach_view(p_view: Control) -> void:
	if view_container == null:
		return
	var parent: Node = p_view.get_parent()
	if parent != view_container:
		if parent != null:
			parent.remove_child(p_view)
		view_container.add_child(p_view)
	if p_view.has_method("bind_router"):
		p_view.call("bind_router", router)


## 为 [param p_entry] 选择或新建一个视图，不负责挂载、连信号或应用状态。[br]
## [param p_entry] 是当前条目，提供 id、kind，并原样传给工厂。[br]
## [param p_adopted_ids] 是所属通道的采用标记字典。采用预放视图时把该 id 写入。[br]
## 优先级依次为：[br]
## 1. [member _scene_views] 中同 id 的候选：须非 null、仍有效、父节点就是
## view_container，且声明 kind 为空或等于 entry.kind。满足则标记采用并返回原实例。[br]
## 2. 条目的 [member MenuEntryState.view_scene] 非 null：实例化，根为 Control 则返回。
## 根为其它 Node 时释放该实例、push_warning 后继续回退。[br]
## 3. 条目有嵌入式来源或有效场景配置：实例化自动内嵌视图。[br]
## 4. [member entry_view_factory] 有效且返回 Control：返回其结果。其它返回值静默回退。[br]
## 5. [member entry_view_scene] 非 null：实例化，根为 Control 则返回。根为其它 Node
## 时释放该实例、push_warning 后回退。实例化为 null 时也回退。[br]
## 6. 新建并返回。[br]
## 不设置 owner、父节点或 visible，不隐藏不采用的候选。无信号或状态副作用。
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
	if p_entry.view_scene != null:
		var entry_instance: Node = p_entry.view_scene.instantiate()
		if entry_instance is Control:
			return entry_instance as Control
		if entry_instance != null:
			entry_instance.free()
		push_warning("MenuEntry.view_scene 的根节点不是 Control，已回退下一级视图。")
	var embedded_source: Variant = p_entry.metadata.get(&"embedded_source")
	var has_source: bool = embedded_source is Control and is_instance_valid(embedded_source)
	if has_source or MenuEmbeddedConfig.resolve_entry_scene(p_entry) != null:
		var embedded_view: Control = EMBEDDED_VIEW_SCENE.instantiate() as Control
		if embedded_view != null:
			return embedded_view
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
		push_warning("MenuPresenter.entry_view_scene 的根节点不是 Control，已回退通用视图。")
	return MenuEntryViewDefault.new()


## 把当前皮肤为 [param p_entry] 选出的样式交给 [param p_view]，无返回值。[br]
## [param p_view] 是受管视图，调用方保证非 null。[br]
## [param p_entry] 是最新条目状态，用于按 id 与 kind 匹配样式。[br]
## 用 has_method 做鸭子类型检查，只调用实现了 apply_skin_style 的视图。
## 未配置 [member skin] 或没有匹配样式时仍传入 null，让可重置的视图恢复内置外观。
func _apply_view_skin(p_view: Control, p_entry: MenuEntryState) -> void:
	if not p_view.has_method("apply_skin_style"):
		return
	var style: MenuEntryStyle = null
	if skin != null:
		style = skin.get_style_for(p_entry)
	p_view.call("apply_skin_style", style)
	if p_view.has_method("apply_control_size_limits"):
		var global_minimum: Vector2 = skin.control_min_size if skin != null else Vector2.ZERO
		var global_maximum: Vector2 = skin.control_max_size if skin != null else Vector2.ZERO
		p_view.call("apply_control_size_limits", global_minimum, global_maximum)


## 若 [param p_view] 实现了 apply_state 方法，就把 [param p_entry] 传给它。[br]
## [param p_view] 是受管视图，调用方保证非 null。用 has_method 做鸭子类型检查，
## 不要求继承 [MenuEntryViewDefault]，也不校验方法签名。[br]
## [param p_entry] 是最新条目状态，原对象传入供视图刷新显示。展示器随后仍会
## 自行写入 view.visible。无返回值，不直接修改条目或其它字段。
func _apply_view_state(p_view: Control, p_entry: MenuEntryState) -> void:
	if p_view.has_method("apply_state"):
		p_view.call("apply_state", p_entry)


## 若 [param p_view] 实现了 set_focused 方法，就把 [param p_focused] 传给它。[br]
## [param p_view] 是受管视图，调用方保证非 null。用 has_method 检查可选能力。[br]
## [param p_focused] 为 true 表示按当前焦点显示，为 false 表示取消焦点外观。
## 只影响显示，不改条目、会话焦点或视图可见性。无返回值。
func _apply_view_focus(p_view: Control, p_focused: bool) -> void:
	if p_view.has_method("set_focused"):
		p_view.call("set_focused", p_focused)


## 从运行时映射移除一个条目的视图，并隐藏或释放该实例。[br]
## [param p_entry_id] 是要移除的 entry id。无论记录是否存在，都先擦除
## [member _views]、[member _view_kinds] 与该 id 的 [member _adopted_ids] 标记。[br]
## 记录为 null 或实例已无效时到此返回。有效视图先断开本展示器绑定的鼠标回调。
## 采用的预放视图只设 visible = false 并调用可选 set_focused(false)，留在容器不释放。[br]
## 其它受管视图立即从父节点摘除，再 queue_free 延后释放。无返回值，
## 不修改会话状态、预放候选映射或预览映射。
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


## 断开本展示器为 [param p_view] 与 [param p_entry_id] 绑定的鼠标回调。[br]
## [param p_view] 是待清理的视图。[param p_entry_id] 是绑定回调时追加的条目 id，
## 用于重建相同的 Callable 做 is_connected 检查。[br]
## 只处理 mouse_entered 的 _on_view_mouse_entered 与 gui_input 的 _on_view_gui_input。
## 不释放、不隐藏视图，也不影响其他监听者。无返回值。
func _disconnect_view(p_view: Control, p_entry_id: StringName) -> void:
	var hover_handler: Callable = _on_view_mouse_entered.bind(p_entry_id)
	if p_view.mouse_entered.is_connected(hover_handler):
		p_view.mouse_entered.disconnect(hover_handler)
	var input_handler: Callable = _on_view_gui_input.bind(p_entry_id)
	if p_view.gui_input.is_connected(input_handler):
		p_view.gui_input.disconnect(input_handler)
	var value_handler: Callable = _on_native_value_changed.bind(p_entry_id)
	if (
		p_view.has_signal(&"native_value_changed")
		and p_view.is_connected(&"native_value_changed", value_handler)
	):
		p_view.disconnect(&"native_value_changed", value_handler)
	var focus_handler: Callable = _on_native_focus_requested.bind(p_entry_id)
	if (
		p_view.has_signal(&"native_focus_requested")
		and p_view.is_connected(&"native_focus_requested", focus_handler)
	):
		p_view.disconnect(&"native_focus_requested", focus_handler)


## 为原生条目视图接入菜单会话和焦点路由，无返回值。[br]
## [param p_view] 是新建的受管视图。[param p_entry_id] 是运行时唯一标识。[br]
## 仅处理声明了对应信号的原生视图，普通自定义视图保持原有行为。
func _connect_native_view(p_view: Control, p_entry_id: StringName) -> void:
	if p_view.has_signal(&"native_value_changed"):
		var value_handler: Callable = _on_native_value_changed.bind(p_entry_id)
		if not p_view.is_connected(&"native_value_changed", value_handler):
			p_view.connect(&"native_value_changed", value_handler)
	if p_view.has_signal(&"native_focus_requested"):
		var focus_handler: Callable = _on_native_focus_requested.bind(p_entry_id)
		if not p_view.is_connected(&"native_focus_requested", focus_handler):
			p_view.connect(&"native_focus_requested", focus_handler)
	if p_view.has_signal(&"native_pointer_focus_requested"):
		var pointer_handler: Callable = _on_native_pointer_focus_requested.bind(p_entry_id)
		if not p_view.is_connected(&"native_pointer_focus_requested", pointer_handler):
			p_view.connect(&"native_pointer_focus_requested", pointer_handler)


## 将原生控件的用户值写回展示器正在呈现的会话，无返回值。[br]
## [param p_value] 是控件给出的新值。[param p_entry_id] 是来源条目标识。[br]
## 只更新值，不发送菜单意图、不播放提示音，也不移动焦点。
func _on_native_value_changed(p_value: Variant, p_entry_id: StringName) -> void:
	var session: MenuSession = get_presented_session()
	if session == null or session.state == null:
		return
	session.set_entry_value(p_entry_id, p_value)


## 把原生控件通过键盘或非鼠标方式获得的焦点同步到菜单，无返回值。[br]
## [param p_entry_id] 是发出请求的原生条目。此处直接路由聚焦意图，因此只受路由器
## 总开关约束，不读取鼠标开关。视图缺失、隐藏或会话拒绝时保持原状态。
func _on_native_focus_requested(p_entry_id: StringName) -> void:
	if router == null:
		return
	var view: Control = get_view(p_entry_id)
	if view == null or not view.visible:
		return
	router.route_intent(MenuIntent.focus(p_entry_id))


## 把原生控件上的鼠标悬停同步到菜单焦点，无返回值。[br]
## [param p_entry_id] 是发出请求的原生条目。只有展示器当前允许鼠标操作且视图
## 可见时才询问路由器，因此关闭鼠标开关或总开关时不会改变焦点。
func _on_native_pointer_focus_requested(p_entry_id: StringName) -> void:
	if not _is_pointer_input_allowed():
		return
	var view: Control = get_view(p_entry_id)
	if view == null or not view.visible:
		return
	_hover_focus_request = p_entry_id
	router.focus_entry(p_entry_id)
	_hover_focus_request = &""


## 判断当前是否应把鼠标交由菜单视图处理，无参数。[br]
## 预览不接收操作。路由总开关或鼠标开关关闭时返回 false。固定模式还要求固定会话
## 位于栈顶，普通模式在存在可显示会话时返回 true。
func _is_pointer_input_allowed() -> bool:
	if _is_editor_preview_active or router == null:
		return false
	if not router.enabled or not router.mouse_input_enabled:
		return false
	if _is_pinned:
		return stack != null and stack.get_active_session() == _pinned_session
	return true


## 按当前路由器与固定会话状态同步一个视图的鼠标能力，无返回值。[br]
## [param p_view] 是候选视图。只有提供 set_pointer_input_enabled 的视图会被调用，
## 普通视图和未接入该协议的第三方视图保持不变。
func _apply_pointer_input(p_view: Control) -> void:
	if p_view == null or not is_instance_valid(p_view):
		return
	if p_view.has_method(&"set_pointer_input_enabled"):
		p_view.call(&"set_pointer_input_enabled", _is_pointer_input_allowed())


## 把所有运行时及预览视图重新同步到当前鼠标许可状态，无参数、无返回值。[br]
## 用于路由器开关变化或固定会话不再位于栈顶而视图需要保留的场景。
func _sync_all_view_pointer_input() -> void:
	for view: Control in _views.values():
		_apply_pointer_input(view)
	for view: Control in _preview_views.values():
		_apply_pointer_input(view)


## 主路由器启用状态或鼠标开关变化时同步视图，无返回值。[br]
## [param _p_enabled] 是变化后的开关值。具体许可由 [method _is_pointer_input_allowed]
## 综合判断。键盘焦点不因鼠标关闭而清除。
func _on_router_pointer_state_changed(_p_enabled: bool) -> void:
	_sync_all_view_pointer_input()


## 扫描 [member view_container] 的直接子节点，重建候选预放视图及 kind 映射。[br]
## [param p_hide] 为 true 时隐藏所有候选预放视图，预览首次启动
## 传 false 以保留场景可见性，并由 [method preview_session] 另行记录原值。[br]
## 先清空两个候选映射，容器为 null 时直接返回。按子节点顺序只接受 Control，
## 它须同时实现 get_entry_id 与 apply_state，且前者返回 StringName 或 String。[br]
## 标识转为 StringName 后须非空且尚未登记，同 id 只保留先发现的候选。[br]
## kind 取可选的 get_view_kind 返回值并转为 StringName，缺失时按空通配处理。[br]
## 不验证 kind 是否匹配条目，不采用或挂载视图。无返回值。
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


## 清空运行时通道跟踪的全部视图，无参数、无返回值。[br]
## 先复制 [member _views] 的键，再逐个调用 [method _remove_view]，避免遍历中改字典。[br]
## 采用的预放视图隐藏并清除焦点，受管视图摘除延后释放。
## 不清理预览映射、[member _scene_views] 或 [member _scene_view_kinds]。
func _clear_views() -> void:
	_restore_runtime_viewport_columns()
	var session: MenuSession = get_presented_session()
	if session != null and session.state != null:
		for entry: MenuEntryState in session.state.entries:
			entry.view_rect = Rect2()
		var policy: NavigationPolicy = session.policy
		if policy is WindowNavigationPolicy:
			(policy as WindowNavigationPolicy).invalidate_layout_cache(session.state)
	if _layout_policy_state != null:
		if _layout_policy is WindowNavigationPolicy:
			(_layout_policy as WindowNavigationPolicy).invalidate_layout_cache(_layout_policy_state)
	_layout_policy_state = null
	_layout_policy = null
	var existing_ids: Array[StringName] = []
	for entry_id: StringName in _views.keys():
		existing_ids.append(entry_id)
	for entry_id: StringName in existing_ids:
		_remove_view(entry_id)


## 仅根据编辑器预览会话同步视图，不连接鼠标信号，也不修改菜单状态。[br]
## 预览未激活或会话为 null 时清理预览视图后返回。会话的 state 为 null，
## 或 [member _preview_container] 为 null、已失效时同样清理预览视图，但不关闭预览标志。[br]
## 否则按 [member MenuState.entries] 顺序去重：失效实例先从 [member _preview_views]
## 与 [member _preview_kinds] 擦除该 id 再重建。
## 同 id 同 kind 复用，kind 变化先移除再经 [method _create_view] 创建并记录 entry.kind。[br]
## 新视图经 [method _attach_view] 挂载。复用视图的父节点不是预览容器时也重新挂载。
## 不连接 mouse_entered 或 gui_input。[br]
## 每个视图依次接受可选的 apply_state、visible = entry.is_visible、可选的
## set_focused（entry.id == state.focus_id），再按条目顺序移到预览容器前部。[br]
## 移除不再声明的预览视图。最后隐藏 [member _scene_views] 中尚未被采用的候选。
## 无参数、无返回值，不写入会话或条目状态。
func _sync_preview_views() -> void:
	if not _is_editor_preview_active or _preview_session == null:
		_clear_preview_views()
		return
	var state: MenuState = _preview_session.state
	if state == null or _preview_container == null or not is_instance_valid(_preview_container):
		_clear_preview_views()
		return
	var policy: NavigationPolicy = _preview_session.policy
	var window_policy: WindowNavigationPolicy = policy as WindowNavigationPolicy
	if _preview_layout_state != state or _preview_layout_policy != policy:
		_restore_preview_viewport_columns()
		_preview_layout_state = state
		_preview_layout_policy = policy
		for entry: MenuEntryState in state.entries:
			entry.view_rect = Rect2()
		if window_policy != null:
			window_policy.invalidate_layout_cache(state)
	var window_ready: bool = window_policy == null or window_policy.is_layout_ready(state)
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
		_apply_view_skin(view, entry)
		_apply_view_state(view, entry)
		view.visible = entry.is_visible
		_apply_view_focus(view, entry.id == state.focus_id)
		_apply_pointer_input(view)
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
	if window_policy != null:
		if window_ready:
			_apply_preview_window(state, window_policy)
		elif not _preview_window_initialization_pending:
			_preview_window_initialization_pending = true
			call_deferred("_finish_preview_window_initialization")
	_refresh_embedded_dimensions(_preview_views)


## 在全部外层条目更新完样式后，让正在交互的内嵌视图重新应用变暗。[br]
## [param p_views] 是当前通道的条目标识到视图的映射。只调用支持该规则的视图。
func _refresh_embedded_dimensions(p_views: Dictionary[StringName, Control]) -> void:
	for view: Control in p_views.values():
		if view != null and is_instance_valid(view) and view.has_method("_apply_outer_dimension"):
			view.call("_apply_outer_dimension")


## 在预览的全部可见视图完成布局后保存几何并裁出首屏。[br]
## 预览已关闭、会话或容器已改变时不写缓存。等待一帧后把预览视图矩形写入状态，
## 调用策略的 [method WindowNavigationPolicy.remember_layout] 再刷新预览。
func _finish_preview_window_initialization() -> void:
	if not is_inside_tree():
		_preview_window_initialization_pending = false
		return
	await get_tree().process_frame
	_preview_window_initialization_pending = false
	if not _is_editor_preview_active or _preview_session == null:
		return
	var state: MenuState = _preview_session.state
	if state == null or _preview_container == null or not is_instance_valid(_preview_container):
		return
	var policy: WindowNavigationPolicy = _preview_session.policy as WindowNavigationPolicy
	if policy == null or policy.is_layout_ready(state):
		return
	_capture_preview_layout_for(state)
	policy.remember_layout(state)
	_preview_layout_state = state
	_preview_layout_policy = policy
	_sync_preview_views()


## 把预览映射中的实际控件矩形写入状态，供窗口策略记录完整几何。[br]
## [param p_state] 是当前预览状态。缺失、失效或不在预览容器的视图写入空矩形，
## 有效视图写入相对预览容器的 [method Control.get_rect]。不改变布局或菜单状态。
func _capture_preview_layout_for(p_state: MenuState) -> void:
	for entry: MenuEntryState in p_state.entries:
		var view: Control = _preview_views.get(entry.id) as Control
		if (
			view == null
			or not is_instance_valid(view)
			or view.get_parent() != _preview_container
		):
			entry.view_rect = Rect2()
		else:
			entry.view_rect = view.get_rect()


## 按预览窗口策略控制可见性与子节点顺序。[br]
## [param p_state] 是当前预览状态，[param p_policy] 是已经准备好布局的窗口策略。
## 只处理 [member _preview_views] 里的临时或采用的视图，窗口之外全部隐藏。
func _apply_preview_window(p_state: MenuState, p_policy: WindowNavigationPolicy) -> void:
	_sync_preview_viewport_columns(p_state, p_policy)
	var presented: Array[StringName] = p_policy.get_presented_entry_ids(p_state)
	var shown: Dictionary[StringName, bool] = {}
	var display_index: int = 0
	for entry_id: StringName in presented:
		var view: Control = _preview_views.get(entry_id) as Control
		if view == null or not is_instance_valid(view) or view.get_parent() != _preview_container:
			continue
		shown[entry_id] = true
		view.visible = true
		_preview_container.move_child(view, display_index)
		display_index += 1
	for entry: MenuEntryState in p_state.entries:
		if shown.has(entry.id) and entry.is_visible:
			continue
		var view: Control = _preview_views.get(entry.id) as Control
		if view != null and is_instance_valid(view):
			view.visible = false


## 让预览网格容器按当前窗口策略显示正确的列数。[br]
## [param p_state] 是预览状态，[param p_policy] 是正在应用的窗口策略。
## 第一次接管网格时保存作者列数。二维窗口使用实际可用列数，否则恢复作者列数。
## 非网格容器或列数未变化时不写入，不修改条目、焦点或预览会话。
func _sync_preview_viewport_columns(
	p_state: MenuState,
	p_policy: WindowNavigationPolicy,
) -> void:
	var grid: GridContainer = _preview_container as GridContainer
	if grid == null:
		return
	if _preview_grid_source != grid:
		_preview_grid_source = grid
		_preview_grid_authored_columns = grid.columns
	var wanted: int = _preview_grid_authored_columns
	var columns: int = p_policy.get_viewport_columns(p_state)
	if p_policy.has_grid_viewport() and columns > 0:
		wanted = columns
	if grid.columns != wanted:
		grid.columns = wanted


## 把预览网格容器恢复到接管前的作者列数。[br]
## 没有接管或容器已失效时只清空记录。重复调用安全，不修改其他布局属性或预览条目。
func _restore_preview_viewport_columns() -> void:
	if _preview_grid_source != null and is_instance_valid(_preview_grid_source):
		if _preview_grid_source.columns != _preview_grid_authored_columns:
			_preview_grid_source.columns = _preview_grid_authored_columns
	_preview_grid_source = null
	_preview_grid_authored_columns = 0


## 从预览映射移除 [param p_entry_id] 的视图，并恢复预放实例或释放临时实例。[br]
## [param p_entry_id] 是要移除的预览条目标识。先擦除 [member _preview_views]、
## [member _preview_kinds] 与该 id 的 [member _preview_adopted_ids] 标记。[br]
## 记录为 null 或实例已无效时到此返回。若此前标记为采用，则恢复记录的原可见性
## （未记录时按 true 处理）。有 show_editor_preview 就调用它，否则仅在视图实现了
## set_focused 时调用它以清除焦点外观。预放视图留在容器不释放，也不还原原始子节点位置。[br]
## 否则是临时视图：从父节点摘除并 queue_free 延后释放。无返回值。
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


## 清空预览通道跟踪的全部视图，无参数、无返回值。[br]
## 复制 [member _preview_views] 的键并逐个调用 [method _remove_preview_view]：
## 采用的恢复原可见性与独立预览外观，临时创建的摘除并延后释放。[br]
## 不关闭预览标志，也不清空预览会话、容器、预放候选或原始可见性记录。
func _clear_preview_views() -> void:
	_restore_preview_viewport_columns()
	if _preview_layout_state != null:
		if _preview_layout_policy is WindowNavigationPolicy:
			(_preview_layout_policy as WindowNavigationPolicy).invalidate_layout_cache(
				_preview_layout_state
			)
		_preview_layout_state = null
		_preview_layout_policy = null
	var preview_ids: Array[StringName] = []
	for entry_id: StringName in _preview_views.keys():
		preview_ids.append(entry_id)
	for entry_id: StringName in preview_ids:
		_remove_preview_view(entry_id)


## 菜单栈活动会话切换时的同步处理，无返回值。[br]
## [param _p_previous_session] 是切换前的会话，本实现不读取。保留以匹配栈信号。[br]
## [param _p_current_session] 是新的栈顶会话。[br]
## 固定模式仅当新会话就是固定目标时调用 [method _sync_views]。切到其他会话时
## 既不清理也不刷新，现有视图保留。普通模式不直接使用两个切换参数，先清理全部
## 运行时视图，再由 [method _sync_views] 读取栈的当前活动会话并同步。
## 该会话为 null 或其 state 为 null 时结果为空。只改展示映射和视图，不改栈或会话。
func _on_active_session_changed(
	_p_previous_session: MenuSession,
	_p_current_session: MenuSession,
) -> void:
	if _is_pinned:
		if _p_current_session == _pinned_session:
			_sync_views()
		else:
			_sync_all_view_pointer_input()
		return
	_clear_views()
	_sync_views()


## 菜单栈报告活动会话状态变化时按最新状态校对视图，无参数、无返回值。[br]
## 固定模式下，栈为 null 或栈顶不是固定目标时直接返回并保留现有视图。
## 否则与普通模式一样调用 [method _sync_views] 复用、更新、增删并排序。[br]
## 不清空全部视图，不修改菜单状态。固定会话不在栈顶时，其变化不由栈转发。
func _on_stack_changed() -> void:
	if _is_pinned:
		if stack == null or stack.get_active_session() != _pinned_session:
			_sync_all_view_pointer_input()
			return
	_sync_views()


## 响应菜单栈的焦点变化通知，只切换相关视图的焦点外观，不重建视图。[br]
## [param p_previous_id] 是变化前的焦点条目标识。为空或无对应视图时忽略。[br]
## [param p_current_id] 是变化后的焦点条目标识。同样可为空，按 [method get_view] 查找。[br]
## 固定模式下栈为 null 或栈顶不是固定目标时直接返回。否则先对旧视图调用可选的
## set_focused(false)，再对新视图调用 set_focused(true)。同一 id 时后者生效。[br]
## 不更新文本、可见性或映射，不修改菜单状态。无返回值。
func _on_stack_focus_changed(
	p_previous_id: StringName,
	p_current_id: StringName,
) -> void:
	if _is_pinned:
		if stack == null or stack.get_active_session() != _pinned_session:
			return
	_apply_session_focus_change(p_previous_id, p_current_id)


## 把一次会话焦点变化应用到旧的与新的条目视图，无返回值。[br]
## [param p_previous_id] 是变化前的条目标识，[param p_current_id] 是变化后的条目标识。[br]
## 缺失的视图忽略。先清除旧焦点外观，再设置新焦点外观，不对条目或会话状态作修改。
func _apply_session_focus_change(p_previous_id: StringName, p_current_id: StringName) -> void:
	var previous_view: Control = get_view(p_previous_id)
	if previous_view != null:
		_apply_view_focus(previous_view, false)
	var current_view: Control = get_view(p_current_id)
	if current_view != null:
		_apply_view_focus(current_view, true)


## 固定会话直接报告状态变化时刷新该会话的视图，无参数、无返回值。[br]
## 未固定、记录已更换或会话正处于栈顶时不处理。[br]
## 栈顶变化由 [_on_stack_changed] 转发同步。
## 其余情况调用 [method _sync_views]，使常驻可见的暂停层也能更新文本、布局和焦点外观。
func _on_pinned_session_changed() -> void:
	if not _is_pinned or _signal_session == null or _pinned_session != _signal_session:
		return
	if stack == null or stack.get_active_session() == _pinned_session:
		return
	_sync_views()


## 固定会话直接报告焦点变化时更新暂停层视图，无参数、无返回值。[br]
## [param p_previous_id] 是变化前的条目标识，[param p_current_id] 是变化后的条目标识。[br]
## 未固定、记录已更换或会话正处于栈顶时不处理。[br]
## 其余情况调用 [_apply_session_focus_change]。
func _on_pinned_session_focus_changed(
	p_previous_id: StringName,
	p_current_id: StringName,
) -> void:
	if not _is_pinned or _signal_session == null or _pinned_session != _signal_session:
		return
	if stack == null or stack.get_active_session() == _pinned_session:
		return
	_apply_session_focus_change(p_previous_id, p_current_id)


## 把菜单栈的拒绝通知转为 [signal feedback_requested]，无返回值。[br]
## [param p_entry_id] 是拒绝携带的条目标识或栈级错误相关标识，原样转发。[br]
## [param p_reason] 是拒绝原因，原样转发。[br]
## 固定模式下栈为 null 或栈顶不是固定目标时忽略。普通模式转发所有栈拒绝。
## 只转发通知，不自行生成反馈效果，也不改变会话、栈或视图。
func _on_stack_action_rejected(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> void:
	if _is_pinned:
		if stack == null or stack.get_active_session() != _pinned_session:
			return
	feedback_requested.emit(p_entry_id, p_reason)


## 鼠标进入 [param p_entry_id] 的视图时，经路由器请求聚焦该条目，无返回值。[br]
## [param p_entry_id] 是绑定时记录、被进入视图对应的条目标识。[br]
## 顺序：固定模式下若栈为空或栈顶不是固定目标则返回。router 为 null 或
## [member MenuInputRouter.mouse_input_enabled] 为 false 也返回。再取对应视图，
## 缺失或不可见则返回。最后调用 router.focus_entry(p_entry_id)。[br]
## 不直接改焦点，路由器总开关 enabled 与后续会话校验决定是否生成意图。
## 被拒绝时由栈的 action_rejected 回流为反馈信号。
func _on_view_mouse_entered(p_entry_id: StringName) -> void:
	if not _is_pointer_input_allowed():
		return
	var view: Control = get_view(p_entry_id)
	if view == null or not view.visible:
		return
	_hover_focus_request = p_entry_id
	router.focus_entry(p_entry_id)
	_hover_focus_request = &""


## 左键按下 [param p_entry_id] 的可见视图时，先消费事件再请求激活条目。[br]
## [param p_event] 是视图收到的 GUI 输入。仅 InputEventMouseButton、pressed 为 true
## 且 button_index 为 MOUSE_BUTTON_LEFT 才继续，其它输入立即返回。[br]
## [param p_entry_id] 是绑定时记录的条目标识。固定模式下栈为空或栈顶不是固定目标、
## router 为 null、mouse_input_enabled 为 false、视图缺失或隐藏时忽略。[br]
## 条件满足且视图在场景树中时，先调用 accept_event() 消费事件，再同步调用
## router.activate_entry(p_entry_id)，不检查返回值。无返回值。[br]
## 路由器总开关与后续选中、动作校验由路由器和会话处理。事件已消费后即使激活被拒绝
## 也不会回退。不处理释放、右键或移动，不直接修改菜单状态。
func _on_view_gui_input(p_event: InputEvent, p_entry_id: StringName) -> void:
	if not _is_pointer_input_allowed():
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
