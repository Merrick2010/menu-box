@tool
@icon("res://addons/menu_box/icons/menu_scene_host.svg")
class_name MenuSceneHost
extends Control


##
## 场景式子菜单宿主。
##
## 把打包场景、固定节点或工厂节点接入共享 [MenuStack]，并管理分层显示、暂停与释放。[br]
## 支持弹出式与常驻预览层、父层暗化以及下层输入隔离。[br]
## 父层暂停策略由最上方场景子页的登记项决定。[br]
## 页面是否复用由 [member MenuPage.reuse_session] 决定，递归打开同一页面仍创建新实例。
##


## 子菜单层成为最上方活动子菜单层时发出，可用于播放进入过渡。
## 新层首次显示或旧层重新回到最上方时同步触发。被另一页面覆盖不会让它保持顶层。
## 每轮同步先发停用通知，再发激活通知。重复同步但顶层身份不变时不会再次发出。
## [param page_id] 该层登记时的子菜单页面标识。
## [param scene_root] 该层的场景根 [Control]，发出时仍有效。
## [param session] 该层的 [MenuSession]。
signal layer_activated(page_id: StringName, scene_root: Control, session: MenuSession)

## 子菜单层被新层覆盖、弹出或隐藏时发出，此时场景实例仍然有效。
## 被其他页面覆盖、因栈顶变成普通页面而隐藏、弹出、替换或清栈时同步触发。
## 此时根和会话仍有效，但根可能已经隐藏并停用，之后可能进入空闲池或被释放。
## [param page_id] 该层登记时的子菜单页面标识。
## [param scene_root] 该层的场景根 [Control]，发出时仍有效。
## [param session] 该层的 [MenuSession]，发出时仍保留在宿主记录中。
signal layer_deactivated(page_id: StringName, scene_root: Control, session: MenuSession)

## 宿主释放已建立的场景层且根仍有效时发出，此时根已隐藏、停用但仍有效。
## 非复用层离开栈、注销页面释放空闲层，以及 detach 的清理或退出节点树强制清理时都会触发。
## 复用层仅弹出并进入空闲池时不触发。回调返回后宿主会从父节点摘除根并 queue_free。校验失败、
## 未形成层记录的临时根直接丢弃，不发本信号。
## [param page_id] 被释放层登记时的子菜单页面标识。
## [param scene_root] 即将被摘除并延迟释放的场景根 [Control]。
signal layer_released(page_id: StringName, scene_root: Control)


## 可在检查器中配置的场景式子菜单列表。
## 默认空数组。仅在 [method attach] 时批量注册，数组中的 null 项会使接入整体失败。
## 成功接入后增删、替换数组元素不会同步工厂或登记映射，请使用 [method register_submenu]
## 与 [method unregister_submenu]。宿主保存已登记资源的引用：就地修改 parent_mode 会影响后续同步，
## 修改 scene 只影响之后的新实例，已创建的层不会重建。接入失败不改本数组，结构留待打开时校验。
@export var submenus: Array[MenuSceneRegistration] = []

## 基础菜单所在的整层根节点。[br]
## 留空时使用控制器的根展示器的 view_container。[br]
## 宿主只接管它的 process_mode 以冻结或恢复整层处理，不改可见性、布局或归属。[br]
## 不得是宿主自身、宿主祖先或宿主后代。显式引用或回退容器重叠时推警告并跳过，其他空值或失效引用
## 同样跳过。成功解析时在接入时保存一次原始模式，此后恢复都写回该快照。
@export var base_layer: Control = null

## 子菜单打开时覆盖在下层菜单上的黑色遮罩浓度。
## 取值 0.0 到 1.0，默认 0.0，不显示遮罩。[br]
## 1.0 表示不透明纯黑，0.5 表示叠加一层半透明黑色遮罩。
## 该属性只改变显示，不修改任何节点的 modulate，也不影响输入隔离或暂停策略。
@export_range(0.0, 1.0, 0.01, "suffix:%") var parent_dim_opacity: float = 0.0:
	set = _set_parent_dim_opacity


## 当前连接并在其中登记页面的控制器，未连接时为 null。
## 接入成功后指向控制器，接入失败、detach 成功或退出节点树清理后被清空。宿主不取得其所有权。
var controller: MenuController = null

## 是否已经连接到控制器。
## 默认 false。仅在全部登记成功并准备同步后设为 true，清理开始或接入失败时为 false。[br]
## 未接入时页面工厂直接返回 null。该标志不表示共享栈中是否还有活动层。
var _is_attached: bool = false

## 当前使用的共享菜单上下文。
## 接入后等于控制器的 context，默认 null。宿主在其中登记和注销页面工厂，场景页会话也使用它解析动作。
var _context: MenuContext = null

## 当前使用的共享会话栈。
## 接入后等于控制器的 stack，默认 null。宿主监听其活动会话变化并读取会话列表，自身不压弹栈。
var _stack: MenuStack = null

## 页面标识到登记信息的映射。
## 默认空字典。成功接入或运行时登记时写入，注销或清理时移除。[br]
## 页面工厂用它查找场景，同步流程用它按顶层页面标识取得 parent_mode。仅登记流程写入此映射。
var _registrations: Dictionary[StringName, MenuSceneRegistration] = {}

## 本宿主向上下文登记的页面标识集合。
## 默认空字典，键为页面标识、值为 true。只在 MenuContext.register_page 成功后记入。[br]
## 用于 attach 失败时回滚，以及清理时只注销本宿主登记过的页面。注销或清理时移除。
var _registered_page_ids: Dictionary[StringName, bool] = {}

## 会话到场景层记录的映射，包含活动层与空闲复用层。
## 默认空字典。新层创建时加入，[method _release_layer] 时移除。
## 空闲层的根仍可通过它查询，只是隐藏停用。[br]
## 键存在也表示该会话归属于宿主，根展示器据此排除场景会话。
var _layers_by_session: Dictionary[MenuSession, MenuSceneLayer] = {}

## 空闲可复用场景层的列表，同一页面按后进先出顺序取用。
## 默认空数组。列表尾部是最近归还的层。
## 只含 reuse_session 为 true、已离栈并隐藏停用的记录，不含活动层。取空或清理时移除记录。
var _idle_layers: Array[MenuSceneLayer] = []

## 当前存活的活动层与空闲层记录。
## 默认空数组。新层追加到末尾，释放时移除，因而顺序通常是创建顺序。遍历时可能因信号回调而变动，
## 回收与清理流程会先复制数组。get_layer_count 统计此数组，
## 已释放但尚未到 queue_free 时机的根不再计入。
var _all_layers: Array[MenuSceneLayer] = []

## 控制器的根展示器，由宿主固定到最上方的普通（非宿主）会话。
## 接入时保存控制器的 presenter，默认 null。detach 成功时交还原栈绑定，清理后引用置空。[br]
## base_layer 为空时，其 view_container 也是基础层的回退候选。
var _root_presenter: MenuPresenter = null

## 连接前根展示器使用的路由器。
## 接入时保存控制器的 router，默认 null。固定根展示器和 detach 恢复普通绑定时都用它，清理后置空。
var _root_original_router: MenuInputRouter = null

## 根展示器上一次固定到的会话。
## 默认 null。与 _root_has_pinned 配合，目标未变时跳过重复绑定，普通会话目标改变时重新固定。
var _root_last_target: MenuSession = null

## 根展示器是否已经被宿主固定过。
## 默认 false。接入和清理时复位。根展示器有效时首次同步必定调用 bind_session，
## 即使目标会话为 null 也视为已固定。
var _root_has_pinned: bool = false

## 解析得到的基础菜单整层根节点。
## 默认 null。只有成功解析且未与宿主重叠时非空，可能是 base_layer 或根展示器的 view_container。
var _base_control: Control = null

## 冻结前基础层的节点处理模式。
## 默认 PROCESS_MODE_INHERIT。仅在 _has_saved_base_mode 为 true 时有效，
## 是恢复基础层时写回的接入时快照。
var _saved_base_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT

## 是否已经保存基础层的节点处理模式。
## 默认 false。成功解析基础层时置 true，恢复或清理后清为 false。
## 为 false 时宿主不会改动基础层处理模式。
var _has_saved_base_mode: bool = false

## 由宿主创建、仅覆盖宿主区域的鼠标输入拦截层。
## 默认 null，成功接入后为非 null 的 Control。
## mouse_filter 为 STOP、不获取焦点、铺满宿主且初始隐藏。[br]
## 只在最上方活动场景层存在时可见，正常由宿主管理，detach 或清理后 queue_free 并置空。
var _input_blocker: Control = null

## 宿主创建的黑色遮罩，随 parent_dim_opacity 调整并在子菜单打开时位于下层之上。
## 默认 null，由宿主管理生命周期，鼠标事件直接穿透。
var _parent_dim_overlay: ColorRect = null

## 是否正在执行分层同步，防止信号回调递归破坏状态。
## 默认 false。同步期间再次请求只记录到 _sync_requested，由外层循环补跑，清理时复位。
var _is_syncing: bool = false

## 同步期间是否又收到了同步请求。
## 默认 false。外层每轮开始清为 false，轮中任一时刻被置 true 都会多跑一轮，多次请求合并。
var _sync_requested: bool = false


## 单个子菜单场景层及其会话的运行时记录。
## 不继承 [Node]。宿主的每个活动场景会话对应一条记录，复用期间同一记录在活动与空闲之间切换。[br]
## 记录同时保存在 _all_layers 等索引中，直到释放才被移除。根节点的延迟释放由记录之外的流程负责。
class MenuSceneLayer:
	## 登记时使用的子菜单页面标识。
	## 默认 &""，创建时从打开请求写入。用于空闲池分组、按页计数和查 parent_mode，释放前不变。
	var page_id: StringName = &""

	## 实例化得到的场景根节点。
	## 默认 null。新层隐藏加入宿主，活动时按层显示，
	## 空闲或释放前隐藏停用，释放时摘除并 queue_free。
	var scene_root: Control = null

	## 场景内声明菜单条目的页面。
	## 默认 null。新层创建时递归找到的唯一 [MenuPage]，用于创建会话并读取复用配置。
	var page: MenuPage = null

	## 本层展示并复用的菜单会话。
	## 默认 null。新建时由 page.create_session 创建，复用或空闲期间保留同一对象及其条目状态。
	var session: MenuSession = null

	## 本层内所有观察该会话的展示器。
	## 默认空数组。新层创建时从场景根及后代递归收集并逐一固定到本层会话，复用时不重新收集。
	var presenters: Array[MenuPresenter] = []

	## 会话弹出后是否保留场景实例供下次打开复用。
	## 默认 true。创建时复制 [member MenuPage.reuse_session] 的快照。true 时隐藏停用后入空闲池，
	## false 时离栈即释放。以后修改页面属性不会改变已有层。
	var reuse_session: bool = true

	## 进入停用或空闲前场景根节点原本的节点处理模式。
	## 默认 PROCESS_MODE_INHERIT。创建时保存。顶层或 INPUT_ONLY 下层恢复此值，
	## 空闲或释放前设为 DISABLED。
	var original_process_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT

	## 是否位于空闲复用池中。
	## 默认 false。送入空闲池或开始释放时置 true，取回复用时置 false。为 true 的记录不算活动层，
	## 不阻挡 detach 或注销，但可能仍留在 _all_layers 中直到被释放。
	var is_idle: bool = false

	## 当前是否是最上方的活动场景层。
	## 默认 false。只有共享栈当前会话对应的非空闲层为 true，用于识别激活/停用边沿并发信号。
	var is_top_active: bool = false

	## 场景根是否由调用方提供。默认 false，打包场景和工厂创建的节点由宿主释放。
	## 为 true 时宿主只借用节点，归还时恢复原父节点、顺序、可见性与处理模式。
	var is_borrowed: bool = false

	## 借用节点的原父节点。默认 null，仅在 is_borrowed 为 true 时有效。
	var original_parent: Node = null

	## 借用节点在原父节点中的序号。默认 -1，表示原来没有父节点。
	var original_index: int = -1

	## 借用节点使用前的可见性。默认 true，归还时写回。
	var original_visible: bool = true


## 退出节点树时，若尚连接控制器则执行不可拒绝的清理。
## 等价于 _teardown(false, true)：释放全部活动与空闲层，注销宿主页面并恢复基础层，
## 但不会把根展示器重新绑定到普通栈。宿主不尝试修改树外节点的归属。
func _exit_tree() -> void:
	if _is_attached:
		_teardown(false, true)


## 非编辑器运行时让宿主自身忽略鼠标。若接入早于入树，此时补齐内部拦截层。
## 不连接控制器，也不创建或绑定会话。已存在有效拦截层时不会重复创建。
func _ready() -> void:
	if Engine.is_editor_hint():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _is_attached:
		_ensure_input_blocker()
		_ensure_parent_dim_overlay()


## 连接控制器，把 [member submenus] 整批登记为上下文中的场景页面工厂。[br]
## 成功后保存控制器的上下文、栈、展示器与路由器，接管基础层冻结并立即同步当前会话栈。
## 此调用只登记工厂，不实例化场景。根展示器和基础层的调整可能随之发生。
## [param p_controller] 要连接的控制器，必须已 setup 且 context、stack 非空。
## 同一控制器重复调用直接返回 true。传入 null、连接到另一个控制器、控制器未就绪，
## 或任一条目为 null、缺少标识/场景、标识重复、与已有页面冲突时返回 false。
## 失败会推错误或返回失败，并回滚本次已注册的页面与内部引用，不留下部分登记。
## 不修改控制器原有页面和运行模式，也不改动 [member submenus]。
func attach(p_controller: MenuController) -> bool:
	if p_controller == null:
		push_error("MenuSceneHost 无法连接为 null 的 MenuController。")
		return false
	if _is_attached:
		if controller == p_controller:
			return true
		push_error("MenuSceneHost 已经连接到另一个 MenuController。")
		return false
	if not p_controller.is_setup() or p_controller.context == null or p_controller.stack == null:
		push_error("MenuSceneHost 需要已 setup 的 MenuController。")
		return false
	controller = p_controller
	_context = p_controller.context
	_stack = p_controller.stack
	for authored: MenuSceneRegistration in submenus:
		if authored == null:
			push_error("MenuSceneHost 的 submenus 中存在 null 登记，已取消连接。")
			_rollback_attach()
			return false
		if not _register_page(authored):
			_rollback_attach()
			return false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_input_blocker()
	_ensure_parent_dim_overlay()
	_root_presenter = controller.presenter
	_root_original_router = controller.router
	_root_last_target = null
	_root_has_pinned = false
	_resolve_base_control()
	_is_attached = true
	for registration: MenuSceneRegistration in _registrations.values():
		if (
			registration.display_mode == MenuSceneRegistration.DisplayMode.PERSISTENT
			and not _create_persistent_layer(registration)
		):
			_teardown(false)
			return false
	if not _stack.active_session_changed.is_connected(_on_active_session_changed):
		_stack.active_session_changed.connect(_on_active_session_changed)
	_sync_layers()
	return true


## 为一个常驻显示页面建立预览层，不出现在会话栈也不获得焦点。
## [param p_registration] 是已登记并拥有来源的常驻登记。
## 已存在实例时直接返回 true。创建失败返回 false，调用方决定回滚或保持原状。
func _create_persistent_layer(p_registration: MenuSceneRegistration) -> bool:
	if (
		p_registration == null
		or p_registration.display_mode != MenuSceneRegistration.DisplayMode.PERSISTENT
	):
		return false
	for existing: MenuSceneLayer in _all_layers:
		if existing.page_id == p_registration.page_id:
			return true
	var session: MenuSession = _create_submenu_session(_context, null, p_registration.page_id)
	if session == null:
		return false
	var layer: MenuSceneLayer = _layers_by_session.get(session) as MenuSceneLayer
	if layer == null:
		return false
	_put_layer_idle(layer)
	return true


## 判断记录是否属于始终显示的页面。
## [param p_layer] 是要查询的层记录。登记已不存在时返回 false。
func _is_persistent_layer(p_layer: MenuSceneLayer) -> bool:
	var registration: MenuSceneRegistration = (
		_registrations.get(p_layer.page_id) as MenuSceneRegistration
	)
	return (
		registration != null
		and registration.display_mode == MenuSceneRegistration.DisplayMode.PERSISTENT
	)


## 断开控制器并清理全部场景层，恢复基础层、根展示器和上下文登记。[br]
## 只在没有非空闲层时执行。空闲复用层也会被释放，有效根会发出 [signal layer_released]。
## 清理时先撤销本宿主的接入标记并断开栈信号，再释放各层，最后用原路由器把根展示器绑定回原栈。
## 返回 true 表示未连接或清理完成。仍有非空闲层时推错误并返回 false，状态保持不变。
## 此方法保留 [member submenus] 列表。未连接时返回 true 但不修改任何字段。
func detach() -> bool:
	if not _is_attached:
		return true
	if _has_active_hosted_layer():
		push_error("MenuSceneHost 仍有活动的场景式子菜单，不能 detach。")
		return false
	_teardown(true)
	return true


## 判断宿主当前是否已连接控制器。
## 返回 true 表示已有有效连接。清理一旦开始就为 false。
## 该值不表示共享栈中仍有活动层，空闲池也不影响此结果。
func is_attached() -> bool:
	return _is_attached


## 在运行时追加一个场景式子菜单登记。[br]
## [param p_page_id] 非空的页面标识。打开时必须与场景内 [MenuPage.page_id] 一致。
## [param p_scene] 非空的 [PackedScene]。根须为 [Control] 且只含一个菜单页面，打开时才校验。
## [param p_parent_mode] 下层的暂停策略，默认 [constant MenuSceneRegistration.ParentMode.FROZEN]。
## 仅在该页成为场景顶层时生效，不改变已存在的层或已有登记。
## 未接入时只检查标识和场景非空及列表内标识重复，成功后追加到 [member submenus]，
## 由下一次 [method attach] 注册。此时不检查上下文冲突，也不登记工厂。
## 已接入时还须标识未被宿主登记且未被上下文占用，成功后立即登记页面工厂并追加列表。
## 任一检查失败返回 false 且不追加、不覆盖已有登记。运行中注册的页面同样受清理流程管理。
## [param p_display_mode] 选择弹出式或常驻预览式，默认弹出式。
func register_submenu(
	p_page_id: StringName,
	p_scene: PackedScene,
	p_parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN,
	p_display_mode: MenuSceneRegistration.DisplayMode = MenuSceneRegistration.DisplayMode.POPUP,
) -> bool:
	if p_page_id.is_empty() or p_scene == null:
		return false
	var registration: MenuSceneRegistration = MenuSceneRegistration.create(
		p_page_id, p_scene, p_parent_mode, p_display_mode,
	)
	return _append_registration(registration)


## 登记一棵已经实例化的固定节点树作为子菜单。
## [param p_page_id] 是页面标识，须与节点内唯一 [MenuPage.page_id] 相同。
## [param p_instance] 是预放在宿主下或场景树其他位置的 Control 根节点，宿主借用而不释放。
## [param p_parent_mode] 是下方菜单的暂停方式。[param p_display_mode] 默认弹出式。
## 节点在每次打开时会先归还旧会话，再以原节点重新建立会话。返回是否登记成功。
func register_submenu_node(
	p_page_id: StringName,
	p_instance: Control,
	p_parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN,
	p_display_mode: MenuSceneRegistration.DisplayMode = MenuSceneRegistration.DisplayMode.POPUP,
) -> bool:
	if p_page_id.is_empty() or p_instance == null or not is_instance_valid(p_instance):
		return false
	for existing: MenuSceneRegistration in _registrations.values():
		if existing != null and existing.instance == p_instance:
			return false
	for existing: MenuSceneRegistration in submenus:
		if existing != null and existing.instance == p_instance:
			return false
	var registration: MenuSceneRegistration = MenuSceneRegistration.create_from_node(
		p_page_id, p_instance, p_parent_mode, p_display_mode,
	)
	return _append_registration(registration)


## 登记一个按需创建子菜单节点树的工厂。
## [param p_page_id] 是页面标识。[param p_factory] 是无参 Callable，每次调用返回新的 Control。
## [param p_parent_mode] 是下方菜单的暂停方式。[param p_display_mode] 默认弹出式。
## 页面 reuse_session 为 false 时每次打开都会调用工厂并释放旧节点。返回是否登记成功。
func register_submenu_factory(
	p_page_id: StringName,
	p_factory: Callable,
	p_parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN,
	p_display_mode: MenuSceneRegistration.DisplayMode = MenuSceneRegistration.DisplayMode.POPUP,
) -> bool:
	if p_page_id.is_empty() or not p_factory.is_valid():
		return false
	var registration: MenuSceneRegistration = MenuSceneRegistration.create_from_factory(
		p_page_id, p_factory, p_parent_mode, p_display_mode,
	)
	return _append_registration(registration)


## 把一份已创建的登记加入宿主，接入后立即登记页面工厂并建立常驻预览。
## [param p_registration] 是待追加的登记资源，调用方已校验来源和标识。
## 返回是否成功。失败不留下页面注册、映射或列表项。
func _append_registration(p_registration: MenuSceneRegistration) -> bool:
	if _registrations.has(p_registration.page_id) or _has_authored_page_id(p_registration.page_id):
		return false
	if _is_attached:
		if _context.has_page(p_registration.page_id):
			return false
		if not _register_page(p_registration):
			return false
		submenus.append(p_registration)
		if p_registration.display_mode == MenuSceneRegistration.DisplayMode.PERSISTENT:
			if not _create_persistent_layer(p_registration):
				submenus.erase(p_registration)
				_unregister_registered_page(p_registration.page_id)
				return false
			_sync_layers()
		return true
	submenus.append(p_registration)
	return true


## 注销一个场景式子菜单，并释放该页的空闲实例。[br]
## [param p_page_id] 要移除的页面标识。
## 未接入时只从 [member submenus] 删除一个匹配项，找到返回 true。没有上下文副作用。
## 已接入时未登记返回 false。仍有该页的非空闲层时推错误并返回 false，保留一切状态。
## 只有空闲层时逐个发出 [signal layer_released] 并释放，然后注销上下文页面、内部映射和列表项，
## 返回 true。回调中的重入不会把已开始注销的层重新视为可用实例。
func unregister_submenu(p_page_id: StringName) -> bool:
	if not _is_attached:
		return _remove_authored_registration(p_page_id)
	var registration: MenuSceneRegistration = _registrations.get(p_page_id) as MenuSceneRegistration
	if registration == null:
		return false
	if _has_active_layer_for_page(p_page_id):
		push_error("MenuSceneHost 无法注销仍有活动场景层的页面 '%s'。" % p_page_id)
		return false
	var layers_to_release: Array[MenuSceneLayer] = []
	for layer: MenuSceneLayer in _all_layers:
		if layer.page_id == p_page_id:
			layers_to_release.append(layer)
	for layer: MenuSceneLayer in layers_to_release:
		_release_layer(layer)
	_context.unregister_page(p_page_id)
	_registrations.erase(p_page_id)
	_registered_page_ids.erase(p_page_id)
	_remove_authored_registration(p_page_id)
	return true


## 查询一个会话对应的场景根节点。[br]
## [param p_session] 要查询的会话，可以属于活动层或仍在空闲池的复用层。
## 有归属且根仍有效时返回原 [Control]，不改变可见性、处理模式或选中状态。会话为 null、不属于宿主、
## 已释放或根已被外部销毁时返回 null。释放流程在发出 [signal layer_released] 前已移除映射，
## 因而在释放回调中查询会得到 null。
func get_layer_root(p_session: MenuSession) -> Control:
	var layer: MenuSceneLayer = _layers_by_session.get(p_session) as MenuSceneLayer
	if layer == null or layer.scene_root == null or not is_instance_valid(layer.scene_root):
		return null
	return layer.scene_root


## 返回一个页面当前保留的会话，包括正在栈中或仅作常驻预览的会话。
## [param p_page_id] 是要查询的页面标识。配对到未空闲层时优先返回它，否则返回最近保留的层。[br]
## 尚未创建、已释放或没有该页面时返回 null。此方法不创建实例，也不改变焦点。
func get_layer_session(p_page_id: StringName) -> MenuSession:
	var fallback: MenuSession = null
	for index: int in range(_all_layers.size() - 1, -1, -1):
		var layer: MenuSceneLayer = _all_layers[index]
		if layer.page_id != p_page_id or layer.session == null:
			continue
		if not layer.is_idle:
			return layer.session
		if fallback == null:
			fallback = layer.session
	return fallback


## 返回指定页面当前仍保留的实例数量，包含活动层与空闲复用层。
## [param p_page_id] 要统计的页面标识。
## 返回 [member _all_layers] 中标识匹配的记录数，0 表示没有该页面的记录。
## 此值不等于当前活动层数：空闲复用层也计入，也不检查根是否有效或会话是否仍在栈中。
func get_layer_count(p_page_id: StringName) -> int:
	var count: int = 0
	for layer: MenuSceneLayer in _all_layers:
		if layer.page_id == p_page_id:
			count += 1
	return count


## 返回宿主内部用于隔离下层鼠标输入的拦截控件。
## 未接入时为 null。接入后由宿主创建并铺满自身，不获取焦点，只在有活动场景顶层时可见。
## 返回的是宿主拥有的实例，调用方不应手动释放或修改其属性。同步会重新设置其可见性并重排有效控件，
## 但不会重建已释放的拦截层或修复被改动的事件过滤等属性。
## 此方法不执行同步。可见性反映最近一次同步，而非调用瞬间的会话栈。
func get_input_blocker() -> Control:
	return _input_blocker


## 登记一份已通过字段校验的子菜单信息并创建上下文工厂。
## [param p_registration] 待登记的记录。调用方保证非 null，其 scene 非空且 page_id 非空。
## 成功时向 [member _context] 注册延迟实例化工厂，并写入 [member _registrations] 与归属集合，
## 返回 true。登记或上下文注册期间不改动场景实例与会话栈。
## 标识缺失、场景为空、内部标识重复或与上下文已有页面冲突时返回 false 并推错误。
## 上下文自身拒绝注册也返回 false，失败时不写入任何宿主映射，并保留上下文原有页面。
func _register_page(p_registration: MenuSceneRegistration) -> bool:
	var page_id: StringName = p_registration.page_id
	if page_id.is_empty() or not _has_registration_source(p_registration):
		push_error("MenuSceneHost 发现缺少页面标识、场景或节点来源的登记。")
		return false
	if _registrations.has(page_id):
		push_error("MenuSceneHost 发现重复登记页面 '%s'。" % page_id)
		return false
	if _context.has_page(page_id):
		push_error("MenuSceneHost 的页面 '%s' 与控制器已有页面冲突。" % page_id)
		return false
	var factory: Callable = Callable(self, &"_create_submenu_session").bind(page_id)
	if not _context.register_page(page_id, factory):
		return false
	_registrations[page_id] = p_registration
	_registered_page_ids[page_id] = true
	return true


## 判断登记是否提供可用的子菜单来源。
## [param p_registration] 是待检查的登记，三种来源按工厂、固定节点、打包场景优先。
## 返回是否有有效的工厂、节点引用或打包场景，不校验节点内部结构。
func _has_registration_source(p_registration: MenuSceneRegistration) -> bool:
	if p_registration.factory.is_valid():
		return true
	if p_registration.instance != null and is_instance_valid(p_registration.instance):
		return true
	return p_registration.scene != null


## 注销单个已登记页面并清理宿主映射。
## [param p_page_id] 是已注册的页面标识。无返回值，不释放调用方节点或发出信号。
func _unregister_registered_page(p_page_id: StringName) -> void:
	if _context != null and _registered_page_ids.has(p_page_id):
		_context.unregister_page(p_page_id)
	_registered_page_ids.erase(p_page_id)
	_registrations.erase(p_page_id)


## 回滚本次 [method attach] 已创建的页面登记与临时引用。
## 只注销 [member _registered_page_ids] 中的页面，不碰控制器原有页面。随后清空登记映射与归属集合，
## 并清空 controller、context、stack、根展示器和基础层相关引用。[br]
## 不释放场景层或拦截层（回滚发生时尚未创建），不改 [member submenus] 或控制器页面，也不发信号。
func _rollback_attach() -> void:
	for registered_id: StringName in _registered_page_ids.keys():
		_context.unregister_page(registered_id)
	_registered_page_ids.clear()
	_registrations.clear()
	controller = null
	_context = null
	_stack = null
	_root_presenter = null
	_root_original_router = null
	_base_control = null
	_has_saved_base_mode = false


## 解析基础层候选并保存其原始处理模式，不立即改变节点状态。
## 显式 [member base_layer] 优先。只有它为 null 时才回退到根展示器的 view_container。
## 候选为空、已失效，或是宿主自身、其祖先或后代时不保存且不改节点。两种重叠情况分别推警告，
## 空候选不警告。成功时写入 [member _base_control] 并把当前 process_mode 存为恢复快照。
## 后续由 [method _update_base_control] 应用策略，恢复时写回此次保存的模式。
func _resolve_base_control() -> void:
	var candidate: Control = base_layer
	var is_fallback: bool = candidate == null
	if is_fallback and _root_presenter != null:
		candidate = _root_presenter.view_container
	if candidate == null or not is_instance_valid(candidate):
		_base_control = null
		_has_saved_base_mode = false
		return
	if candidate == self or candidate.is_ancestor_of(self) or self.is_ancestor_of(candidate):
		if not is_fallback:
			push_warning("MenuSceneHost.base_layer 不能是宿主自身、其祖先或后代，已跳过冻结。")
		else:
			push_warning("MenuSceneHost 的根展示器容器与宿主重叠，已跳过冻结。")
		_base_control = null
		_has_saved_base_mode = false
		return
	_base_control = candidate
	_saved_base_mode = candidate.process_mode
	_has_saved_base_mode = true


## 断开所有信号、释放场景层、恢复展示器与处理模式并注销宿主页面。
## [param p_restore_presenter] 为 true 且根展示器仍有效时，有旧栈就以保存的原路由器重新
## bind_session，无旧栈则 unbind。为 false 时跳过根展示器重绑，仍解除其余连接与宿主状态。
## [param p_exiting_tree] 为 true 时不归还借用节点，由宿主所在子树一并释放。
## 先把 _is_attached 设为 false，再断开旧栈的活动会话信号，释放记录中的全部活动层与空闲层。
## 有效根发出 [signal layer_released]，不补发停用信号。之后恢复基础层模式、注销本宿主登记的页面、
## 释放拦截层，并清空同步与连接字段。不改共享栈会话，也不清 [member submenus]。
## 重入的回调会看到已断开的宿主，释放回调中不得假设栈还会再同步本宿主。
func _teardown(p_restore_presenter: bool, p_exiting_tree: bool = false) -> void:
	var old_stack: MenuStack = _stack
	var old_context: MenuContext = _context
	_is_attached = false
	if old_stack != null:
		if old_stack.active_session_changed.is_connected(_on_active_session_changed):
			old_stack.active_session_changed.disconnect(_on_active_session_changed)
	var layers: Array[MenuSceneLayer] = _all_layers.duplicate()
	for entry: Variant in layers:
		var layer: MenuSceneLayer = entry as MenuSceneLayer
		_release_layer(layer, p_exiting_tree)
	_layers_by_session.clear()
	_idle_layers.clear()
	_all_layers.clear()
	_restore_base_control()
	if p_restore_presenter and _root_presenter != null and is_instance_valid(_root_presenter):
		if old_stack != null:
			_root_presenter.bind(old_stack, _root_original_router, _root_presenter.view_container)
		else:
			_root_presenter.unbind()
	if old_context != null:
		for registered_id: StringName in _registered_page_ids.keys():
			old_context.unregister_page(registered_id)
	_registered_page_ids.clear()
	_registrations.clear()
	if _input_blocker != null and is_instance_valid(_input_blocker):
		_input_blocker.queue_free()
	_input_blocker = null
	if _parent_dim_overlay != null and is_instance_valid(_parent_dim_overlay):
		_parent_dim_overlay.queue_free()
	_parent_dim_overlay = null
	_is_syncing = false
	_sync_requested = false
	controller = null
	_context = null
	_stack = null
	_root_presenter = null
	_root_original_router = null
	_root_last_target = null
	_root_has_pinned = false
	_base_control = null
	_has_saved_base_mode = false


## 恢复基础层冻结前的处理模式并清空保存状态。
## 仅当已保存快照且基础层引用仍有效时写回 [member _saved_base_mode]。无论节点是否还能写入，
## 都清除 [member _has_saved_base_mode]，因此重复调用不会再次覆盖模式。不修改基础层可见性或归属。
func _restore_base_control() -> void:
	if (
		_has_saved_base_mode
		and _base_control != null
		and is_instance_valid(_base_control)
	):
		_base_control.process_mode = _saved_base_mode
	_has_saved_base_mode = false


## 确保宿主拥有全尺寸、可拦截鼠标的输入层。
## 已有有效拦截层时立即返回。否则创建隐藏的 MenuSceneInputBlocker 作为宿主子节点，
## 铺满宿主、停止鼠标事件且不获取焦点，再保存到 [member _input_blocker]。
## 不检查接入状态，不改变其显示，也不执行同步。显示、层级与释放由宿主其余流程负责。
func _ensure_input_blocker() -> void:
	if _input_blocker != null and is_instance_valid(_input_blocker):
		return
	var blocker: Control = Control.new()
	blocker.name = "MenuSceneInputBlocker"
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.focus_mode = Control.FOCUS_NONE
	blocker.visible = false
	add_child(blocker)
	blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_input_blocker = blocker


## 设置遮罩浓度并限制到合法范围，已接入时立即刷新遮罩。
## [param p_value] 新的遮罩浓度，越小越透明。
func _set_parent_dim_opacity(p_value: float) -> void:
	var clamped_value: float = clampf(p_value, 0.0, 1.0)
	if is_equal_approx(parent_dim_opacity, clamped_value):
		return
	parent_dim_opacity = clamped_value
	if _is_attached and _stack != null:
		_sync_layers()


## 确保宿主拥有铺满自身的黑色遮罩，初始隐藏且不接收输入。
## 已有有效遮罩时立即返回，新建后保存到 [member _parent_dim_overlay]。
func _ensure_parent_dim_overlay() -> void:
	if _parent_dim_overlay != null and is_instance_valid(_parent_dim_overlay):
		return
	var overlay: ColorRect = ColorRect.new()
	overlay.name = "MenuSceneParentDimOverlay"
	overlay.color = Color(0.0, 0.0, 0.0, parent_dim_opacity)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.focus_mode = Control.FOCUS_NONE
	overlay.visible = false
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_parent_dim_overlay = overlay


## 返回页面标识是否已经存在于检查器或运行时登记列表中。
## [param p_page_id] 要查找的页面标识。
## 只线性扫描 [member submenus]，跳过 null 项。找到同一标识返回 true，否则返回 false。
## 不查询上下文、内部映射或空闲池，也不修改任何状态。
func _has_authored_page_id(p_page_id: StringName) -> bool:
	for registration: MenuSceneRegistration in submenus:
		if registration != null and registration.page_id == p_page_id:
			return true
	return false


## 从检查器登记列表移除一个匹配项。
## [param p_page_id] 要移除的页面标识。
## 从列表末尾向前找最后一个匹配的非 null 项，删除一项并返回 true。没有匹配返回 false。
## 只改 [member submenus]，不注销上下文、不释放层。列表若含重复项，其余项保留。
func _remove_authored_registration(p_page_id: StringName) -> bool:
	for index: int in range(submenus.size() - 1, -1, -1):
		var registration: MenuSceneRegistration = submenus[index]
		if registration != null and registration.page_id == p_page_id:
			submenus.remove_at(index)
			return true
	return false


## 判断指定页面是否还有未标记空闲的场景层记录。
## [param p_page_id] 要检查的页面标识。
## 在 [member _all_layers] 中找到任一未标记空闲的匹配层时返回 true，否则返回 false。
## 这是记录标志检查：不核对会话是否真的仍在栈中，也不校验根引用。空闲层不计为活动。
func _has_active_layer_for_page(p_page_id: StringName) -> bool:
	for layer: MenuSceneLayer in _all_layers:
		if layer.page_id == p_page_id and not layer.is_idle:
			return true
	return false


## 判断宿主是否还有尚未回到空闲池的场景层。
## 存在任一非空闲记录时返回 true，包括新创建但尚未同步、或栈已变化但尚未回收的层。
## 只有空闲层或没有记录时返回 false，不检查根的有效性或共享栈实际归属。
func _has_active_hosted_layer() -> bool:
	for layer: MenuSceneLayer in _all_layers:
		if not layer.is_idle:
			return true
	return false


## 获取指定会话对应的非空闲场景层。
## [param p_session] 要查询的会话。
## 会话非空、在映射中且记录未标记空闲时返回该记录，否则返回 null。
## 只按宿主记录与空闲标志判断，不向会话栈核实成员资格，也不检查场景根是否有效。
func _get_active_layer(p_session: MenuSession) -> MenuSceneLayer:
	if p_session == null:
		return null
	var layer: MenuSceneLayer = _layers_by_session.get(p_session) as MenuSceneLayer
	if layer == null or layer.is_idle:
		return null
	return layer


## 菜单栈请求创建场景子菜单会话时调用的页面工厂。[br]
## 优先复用该页面的空闲实例，否则实例化并校验登记的场景，创建会话并绑定场景内展示器。
## 新根会先隐藏并加入宿主，再查找页面和创建会话，因此校验期间可能触发现场的入树回调。
## 失败后立即摘除该临时根。
## [param _p_context] 上下文传入的创建上下文。仅为匹配工厂签名，本方法不使用也不核对它，
## 新建会话始终使用宿主已保存的 [member _context]。
## [param p_payload] 新建会话的创建载荷，原样传给 [method MenuPage.create_session]。
## 复用空闲层时不会再次传递或重新创建会话，因此原有条目状态保持不变。
## [param p_page_id] 要打开的已登记场景标识。
## 复用成功时返回原会话并只恢复其活动记录。最终显示由随后的栈同步处理。
## 新会话成功时返回它，同时建立层记录并绑定全部展示器。未接入、上下文或栈缺失、标识未登记、
## 场景实例化为 null、根不是 [Control]、页面数量不为 1、页面标识不匹配或创建会话返回 null 时，
## 返回 null。校验失败的新根会被立即释放，不建层、不发 [signal layer_released]，也不改共享栈。
## 不过复用查找可能先清理并发出失效空闲层的释放信号，之后再创建新实例。
func _create_submenu_session(
	_p_context: MenuContext,
	p_payload: Variant,
	p_page_id: StringName,
) -> MenuSession:
	if not _is_attached or _context == null or _stack == null:
		return null
	var registration: MenuSceneRegistration = _registrations.get(p_page_id) as MenuSceneRegistration
	if registration == null or not _has_registration_source(registration):
		return null
	var reused: MenuSceneLayer = _take_idle_layer(p_page_id)
	if reused != null:
		return reused.session
	var root: Control = null
	var is_borrowed: bool = false
	if registration.factory.is_valid():
		var created: Variant = registration.factory.call()
		if not (created is Control):
			if created is Node:
				var created_node: Node = created as Node
				if created_node.get_parent() == null:
					created_node.free()
			push_error("MenuSceneHost 的子菜单工厂 '%s' 未返回 Control。" % p_page_id)
			return null
		root = created as Control
		if root.get_parent() != null:
			push_error("MenuSceneHost 的子菜单工厂 '%s' 返回了已在树中的节点。" % p_page_id)
			return null
	elif registration.instance != null and is_instance_valid(registration.instance):
		root = registration.instance
		is_borrowed = true
	else:
		var instance: Node = registration.scene.instantiate()
		if instance == null:
			push_error("MenuSceneHost 无法实例化子菜单场景 '%s'。" % p_page_id)
			return null
		if not (instance is Control):
			push_error("MenuSceneHost 的子菜单 '%s' 根节点不是 Control。" % p_page_id)
			instance.free()
			return null
		root = instance as Control
	var original_parent: Node = root.get_parent()
	var original_index: int = root.get_index() if original_parent != null else -1
	var original_mode: Node.ProcessMode = root.process_mode
	var original_visible: bool = root.visible
	if is_borrowed:
		if original_parent != self:
			if original_parent != null:
				original_parent.remove_child(root)
			add_child(root)
		root.visible = false
	else:
		add_child(root)
		root.visible = false
	var page: MenuPage = _find_single_page(root)
	if page == null:
		push_error("MenuSceneHost 的子菜单 '%s' 必须恰好包含一个 MenuPage。" % p_page_id)
		_discard_candidate(
			root, is_borrowed, original_parent, original_index, original_visible, original_mode
		)
		return null
	if page.page_id != p_page_id:
		push_error(
			"MenuSceneHost 的子菜单 '%s' 中 MenuPage.page_id 为 '%s'，两者必须一致。"
			% [p_page_id, page.page_id],
		)
		_discard_candidate(
			root, is_borrowed, original_parent, original_index, original_visible, original_mode
		)
		return null
	var presenters: Array[MenuPresenter] = []
	_collect_presenters(root, presenters)
	var session: MenuSession = page.create_session(_context, p_payload)
	if session == null:
		_discard_candidate(
			root, is_borrowed, original_parent, original_index, original_visible, original_mode
		)
		return null
	var layer: MenuSceneLayer = MenuSceneLayer.new()
	layer.page_id = p_page_id
	layer.scene_root = root
	layer.page = page
	layer.session = session
	layer.presenters = presenters
	layer.reuse_session = page.reuse_session
	layer.original_process_mode = original_mode
	layer.is_borrowed = is_borrowed
	layer.original_parent = original_parent
	layer.original_index = original_index
	layer.original_visible = original_visible
	layer.is_idle = false
	layer.is_top_active = false
	_all_layers.append(layer)
	_layers_by_session[session] = layer
	for presenter: MenuPresenter in presenters:
		presenter.bind_session(
			_stack,
			session,
			controller.router,
			presenter.view_container,
		)
	return session


## 从指定页面的空闲池弹出最近归还的有效层，并清除其空闲标记。
## [param p_page_id] 要取回复用实例的页面标识。
## 从池尾向下查找，跳过并释放根已失效的旧层，再返回第一个根仍有效的层，将其 is_idle 置 false。
## 空池时清除该页面的字典项。没有可用层时返回 null，不创建新实例，也不改变其他有效层的状态。
## 清理失效层时会调用 [method _release_layer]，因此可能同步发出 [signal layer_released]。
## 取回的层要在后续同步中才会显示并设置处理模式。
func _take_idle_layer(p_page_id: StringName) -> MenuSceneLayer:
	var index: int = _idle_layers.size() - 1
	while index >= 0:
		var layer: MenuSceneLayer = _idle_layers[index]
		if layer.page_id != p_page_id:
			index -= 1
			continue
		_idle_layers.remove_at(index)
		if layer.scene_root == null or not is_instance_valid(layer.scene_root):
			_release_layer(layer)
			index -= 1
			continue
		layer.is_idle = false
		return layer
	return null


## 把一个保留复用的层隐藏、停用并放入该页面的后进先出空闲池。
## [param p_layer] 要归还的非空层记录。调用方负责确认其允许复用。
## 无条件标记为空闲和已停用，根仍有效时设为不可见并禁用处理，然后追加到池尾（已在池中则不重复）。
## 不检查根有效性，不发出信号，不改变会话、共享栈或其展示器绑定。失效根仍可暂存，
## 等取回或清理时再释放。重复归还不重复入池，但再次标记为空闲并重复设置根状态。
func _put_layer_idle(p_layer: MenuSceneLayer) -> void:
	p_layer.is_idle = true
	p_layer.is_top_active = false
	if p_layer.scene_root != null and is_instance_valid(p_layer.scene_root):
		var is_preview: bool = _is_persistent_layer(p_layer)
		p_layer.scene_root.visible = is_preview
		p_layer.scene_root.process_mode = Node.PROCESS_MODE_DISABLED
	if not _idle_layers.has(p_layer):
		_idle_layers.append(p_layer)


## 从全部索引摘除一个场景层，并隐藏、停用和延迟释放其有效根节点。
## [param p_layer] 要释放的层记录。null 时直接返回，不做任何事。
## [param p_exiting_tree] 为 true 时不归还借用节点，随宿主所在子树释放。
## 根据记录所在映射、列表和空闲池移除索引，标记为空闲且不再顶层。不会清空场景根引用或会话。
## 根仍有效时先隐藏并禁用处理，再发出 [signal layer_released]。回调返回后从当前父节点摘除并
## queue_free，因此回调中根仍有效，但查询映射已返回 null。根本来为空或已失效时不发信号也不释放节点。
## 本方法不防止对同一记录重复调用，调用方应按记录所属索引保证每层只释放一次。
func _release_layer(p_layer: MenuSceneLayer, p_exiting_tree: bool = false) -> void:
	if p_layer == null:
		return
	var mapped: MenuSceneLayer = _layers_by_session.get(p_layer.session) as MenuSceneLayer
	if mapped == p_layer:
		_layers_by_session.erase(p_layer.session)
	var layer_index: int = _all_layers.find(p_layer)
	if layer_index >= 0:
		_all_layers.remove_at(layer_index)
	if _idle_layers.has(p_layer):
		_idle_layers.erase(p_layer)
	p_layer.is_top_active = false
	p_layer.is_idle = true
	for presenter: MenuPresenter in p_layer.presenters:
		presenter.unbind()
	if p_layer.page != null and is_instance_valid(p_layer.page):
		p_layer.page.invalidate()
	var root: Control = p_layer.scene_root
	if root != null and is_instance_valid(root):
		root.visible = false
		root.process_mode = Node.PROCESS_MODE_DISABLED
		layer_released.emit(p_layer.page_id, root)
		if p_layer.is_borrowed:
			if is_instance_valid(root) and not p_exiting_tree:
				_restore_borrowed_root(
					root, p_layer.original_parent, p_layer.original_index,
					p_layer.original_visible, p_layer.original_process_mode,
				)
		else:
			var parent: Node = root.get_parent()
			if parent != null:
				parent.remove_child(root)
			root.queue_free()


## 在结构校验失败时归还候选根节点。
## [param p_root] 是未建层的根。[param p_is_borrowed] 表示调用方提供的固定节点。
## [param p_parent]、[param p_index]、[param p_visible]、[param p_mode] 是借用前的状态。[br]
## 临时打包或工厂节点直接释放，借用节点恢复原状态，无返回值。
func _discard_candidate(
	p_root: Control,
	p_is_borrowed: bool,
	p_parent: Node,
	p_index: int,
	p_visible: bool,
	p_mode: Node.ProcessMode,
) -> void:
	if not p_is_borrowed:
		_discard_root(p_root)
		return
	_restore_borrowed_root(p_root, p_parent, p_index, p_visible, p_mode)


## 将借用的固定节点恢复到宿主接管前的父节点、顺序、可见性与处理模式。
## [param p_root] 是借用的根。[param p_parent]、[param p_index]、[param p_visible]、
## [param p_mode] 是接管前状态。[br]
## 节点已被外部释放时直接返回。只恢复树位置和状态，不释放、不清空其脚本数据，无返回值。
func _restore_borrowed_root(
	p_root: Control,
	p_parent: Node,
	p_index: int,
	p_visible: bool,
	p_mode: Node.ProcessMode,
) -> void:
	if p_root == null or not is_instance_valid(p_root):
		return
	if p_parent == null or not is_instance_valid(p_parent):
		var detached_parent: Node = p_root.get_parent()
		if detached_parent != null:
			detached_parent.remove_child(p_root)
		p_root.visible = p_visible
		p_root.process_mode = p_mode
		return
	if p_root.get_parent() != p_parent:
		var current_parent: Node = p_root.get_parent()
		if current_parent != null:
			current_parent.remove_child(p_root)
		p_parent.add_child(p_root)
	p_parent.move_child(p_root, clampi(p_index, 0, maxi(p_parent.get_child_count() - 1, 0)))
	p_root.visible = p_visible
	p_root.process_mode = p_mode


## 立即摘除并 free 一个尚未成为层的临时根节点。
## [param p_root] 校验失败的新场景根。为 null 或已失效时直接返回。
## 先脱离当前父节点再同步 free，不经过 queue_free，
## 也不发出 [signal layer_released] 或改动任何层索引。
## 用于校验阶段，调用方持有的引用在返回后不应再使用。
func _discard_root(p_root: Control) -> void:
	if p_root == null or not is_instance_valid(p_root):
		return
	var parent: Node = p_root.get_parent()
	if parent != null:
		parent.remove_child(p_root)
	p_root.free()


## 在子菜单根节点及后代中查找唯一的 MenuPage。
## [param p_root] 场景根节点。调用方保证非 null，查找包含根自身。
## 恰好找到一个 [MenuPage] 时返回它，零个或多个都返回 null。不按可见性、所属分支或启用状态筛选，
## 也不排除已在运行中动态挂入的子节点，且不修改树。
func _find_single_page(p_root: Node) -> MenuPage:
	var found: Array[MenuPage] = []
	_collect_pages(p_root, found)
	if found.size() != 1:
		return null
	return found[0]


## 递归收集节点自身与后代中的 MenuPage。
## [param p_node] 遍历起点，调用方保证非 null。先检查自身，再按子节点顺序递归。
## [param p_found] 接收结果的数组，由调用方提供，不会被清空或替换，可已有其他元素。
## 收集包括隐藏节点在内的全部匹配项，无返回值，不修改场景树或找到的节点。
func _collect_pages(p_node: Node, p_found: Array[MenuPage]) -> void:
	if p_node is MenuPage:
		p_found.append(p_node as MenuPage)
	for child: Node in p_node.get_children():
		_collect_pages(child, p_found)


## 递归收集节点自身与后代中的 MenuPresenter。
## [param p_node] 遍历起点，调用方保证非 null。先检查自身，再按子节点顺序递归。
## [param p_found] 接收结果的数组，由调用方提供，不会被清空或替换，可已有其他元素。
## 只按类型收集，不限数量，包括隐藏或嵌套的展示器。无返回值，不绑定会话或修改节点。
func _collect_presenters(p_node: Node, p_found: Array[MenuPresenter]) -> void:
	if p_node is MenuPresenter:
		p_found.append(p_node as MenuPresenter)
	for child: Node in p_node.get_children():
		_collect_presenters(child, p_found)


## 会话栈活动会话变化时重新同步全部场景层。
## [param _p_previous_session] 信号给出的旧活动会话。本回调不读取或比较它。
## [param _p_current_session] 信号给出的新活动会话。本回调不读取它，实际状态统一从共享栈重新取得。
## 仅转调 [method _sync_layers]，不在此处发出层级信号或直接修改节点。若正同步则合并为后续一轮。
func _on_active_session_changed(
	_p_previous_session: MenuSession,
	_p_current_session: MenuSession,
) -> void:
	_sync_layers()


## 同步场景层显示、处理模式、输入拦截、空闲回收与根展示器。[br]
## 回调中再次触发的同步会排队到当前同步结束后执行。
## 未接入或共享栈不可用时立即返回。同步过程中再次调用只置位请求并返回，由外层循环在同一调用内
## 补跑完整一轮，多轮请求会合并。正常退出后复位同步标志。清理也可在回调中提前复位状态并结束循环。
## 无返回值，不检查或修复会话栈。同步和由此发出的信号是宿主更新节点状态的主要入口。
func _sync_layers() -> void:
	if not _is_attached or _stack == null:
		return
	if _is_syncing:
		_sync_requested = true
		return
	_is_syncing = true
	while _is_attached and _stack != null:
		_sync_requested = false
		_sync_layers_once()
		if not _sync_requested:
			break
	_is_syncing = false


## 执行一轮完整的场景层状态同步。
## 调用前提是已接入且共享栈有效（可为空栈）。先按栈中会话筛出活动层，
## 再按顶层会话的登记项决定策略，
## 更新各活动层的可见性、处理模式与顶层标记。同时回收已离栈的非空闲层、恢复或冻结基础层、
## 重新固定根展示器并安排场景根与拦截层顺序。[br]
## 回收先于通知：复用层隐藏停用后进入空闲池。非复用层同样先隐藏停用，加入稍后释放的列表。
## 更新完所有状态后，按收集顺序先向有效根发出 [signal layer_deactivated]，
## 再发 [signal layer_activated]，
## 最后才逐层调用 [method _release_layer]（其中发出 [signal layer_released]）。回调内请求的再次同步
## 只会在本轮返回、外层包装器继续循环时执行。被释放或隐藏的层不能假定仍会收到后续激活。
## 无返回值。不弹出、替换或修改共享栈会话，也不主动创建实例，实例仅由页面工厂按需创建。
func _sync_layers_once() -> void:
	var sessions: Array[MenuSession] = _stack.get_sessions()
	var current_set: Dictionary[MenuSession, bool] = {}
	var active_layers: Array[MenuSceneLayer] = []
	for session: MenuSession in sessions:
		current_set[session] = true
		var active_layer: MenuSceneLayer = _get_active_layer(session)
		if active_layer != null:
			active_layers.append(active_layer)
	var top_hosted: MenuSceneLayer = _get_active_layer(_stack.get_active_session())
	var parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN
	if top_hosted != null:
		var top_registration: MenuSceneRegistration = (
			_registrations.get(top_hosted.page_id) as MenuSceneRegistration
		)
		if top_registration != null:
			parent_mode = top_registration.parent_mode
	var to_deactivate: Array[MenuSceneLayer] = []
	var to_activate: Array[MenuSceneLayer] = []
	for layer: MenuSceneLayer in active_layers:
		var is_top: bool = layer == top_hosted
		if layer.is_top_active and not is_top:
			to_deactivate.append(layer)
		elif not layer.is_top_active and is_top:
			to_activate.append(layer)
		layer.is_top_active = is_top
		if top_hosted == null:
			layer.scene_root.visible = _is_persistent_layer(layer)
			layer.scene_root.process_mode = Node.PROCESS_MODE_DISABLED
		elif is_top:
			layer.scene_root.visible = true
			layer.scene_root.process_mode = layer.original_process_mode
		else:
			layer.scene_root.visible = true
			if (
				_is_persistent_layer(layer)
				or parent_mode == MenuSceneRegistration.ParentMode.FROZEN
			):
				layer.scene_root.process_mode = Node.PROCESS_MODE_DISABLED
			else:
				layer.scene_root.process_mode = layer.original_process_mode
	var to_release: Array[MenuSceneLayer] = []
	var layers: Array[MenuSceneLayer] = _all_layers.duplicate()
	for entry: Variant in layers:
		var layer: MenuSceneLayer = entry as MenuSceneLayer
		if layer.is_idle or current_set.has(layer.session):
			continue
		if layer.is_top_active:
			layer.is_top_active = false
			to_deactivate.append(layer)
		if _is_persistent_layer(layer) or layer.reuse_session:
			_put_layer_idle(layer)
		else:
			layer.scene_root.visible = false
			layer.scene_root.process_mode = Node.PROCESS_MODE_DISABLED
			to_release.append(layer)
	_update_base_control(top_hosted, parent_mode)
	_bind_root_presenter()
	_arrange_overlays(top_hosted, active_layers)
	for layer: MenuSceneLayer in to_deactivate:
		if is_instance_valid(layer.scene_root):
			layer_deactivated.emit(layer.page_id, layer.scene_root, layer.session)
	for layer: MenuSceneLayer in to_activate:
		if is_instance_valid(layer.scene_root):
			layer_activated.emit(layer.page_id, layer.scene_root, layer.session)
	for layer: MenuSceneLayer in to_release:
		_release_layer(layer)


## 按当前上方场景层的策略冻结或恢复基础菜单整层。
## [param p_top_hosted] 当前最上方活动场景层。为 null 表示没有场景顶层。
## [param p_parent_mode] 当前顶层登记项的策略。只有顶层非空且为 FROZEN 时才禁用基础层。
## 未曾保存有效基础层快照或基础层已失效时不做任何修改。其他情况把基础层恢复为接入时保存的模式，
## 包括 null 顶层和 INPUT_ONLY。不改变其可见性、层级、焦点或归属，也不发出信号。
func _update_base_control(
	p_top_hosted: MenuSceneLayer,
	p_parent_mode: MenuSceneRegistration.ParentMode,
) -> void:
	if (
		not _has_saved_base_mode
		or _base_control == null
		or not is_instance_valid(_base_control)
	):
		return
	if (
		p_top_hosted != null
		and p_parent_mode == MenuSceneRegistration.ParentMode.FROZEN
	):
		_base_control.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		_base_control.process_mode = _saved_base_mode


## 让根展示器只展示最上方非场景页面，场景子菜单则由各层自己的展示器呈现。
## 根展示器为 null 或已失效时直接返回。解析目标与上次固定目标相同且已经固定过时不重复绑定。
## 目标改变（包括变为 null）时调用根展示器的 bind_session，始终使用原路由器和其 view_container，
## 然后记录目标和已固定标记。无返回值，不移除场景页会话或条目，也不自行隐藏、禁用基础层。
func _bind_root_presenter() -> void:
	if _root_presenter == null or not is_instance_valid(_root_presenter):
		return
	var target: MenuSession = _resolve_root_session()
	if _root_has_pinned and _root_last_target == target:
		return
	_root_presenter.bind_session(
		_stack,
		target,
		_root_original_router,
		_root_presenter.view_container,
	)
	_root_last_target = target
	_root_has_pinned = true


## 自上而下返回栈中第一个不属于场景宿主的会话。全是场景页或空栈时返回 null。
## 只读取当前栈的会话列表，从顶部向底部遍历，以会话是否存在于 [member _layers_by_session] 判定归属。
## 返回的是栈中的原 [MenuSession]。没有普通会话（包括栈中没有会话）时返回 null，不改变任何状态。
## 该查询不要求目标是最顶层，因此上层全是场景页时仍会找到下方最近的普通页。
func _resolve_root_session() -> MenuSession:
	var sessions: Array[MenuSession] = _stack.get_sessions()
	for index: int in range(sessions.size() - 1, -1, -1):
		var session: MenuSession = sessions[index]
		if not _layers_by_session.has(session):
			return session
	return null


## 安排活动场景根、父层遮罩和输入拦截层的显示与顺序。
## [param p_top_hosted] 当前最上方活动场景层。为 null 时隐藏遮罩与拦截层。
## [param p_active_layers] 按会话栈自底向上排列的活动层列表。只有其根直接属于宿主的层会移到末尾。
## 有顶层时按需显示遮罩，再把遮罩和拦截层排在顶层根之前，保证顶层始终位于最上方。
func _arrange_overlays(
	p_top_hosted: MenuSceneLayer,
	p_active_layers: Array[MenuSceneLayer],
) -> void:
	var has_blocker: bool = _input_blocker != null and is_instance_valid(_input_blocker)
	var has_overlay: bool = (
		_parent_dim_overlay != null and is_instance_valid(_parent_dim_overlay)
	)
	var has_top_root: bool = p_top_hosted != null and p_top_hosted.scene_root != null
	if has_overlay:
		_parent_dim_overlay.color = Color(0.0, 0.0, 0.0, parent_dim_opacity)
		_parent_dim_overlay.visible = has_top_root and parent_dim_opacity > 0.0
	if not has_blocker or not has_top_root:
		if has_blocker:
			_input_blocker.visible = false
		return
	for layer: MenuSceneLayer in p_active_layers:
		if layer.scene_root.get_parent() == self:
			move_child(layer.scene_root, get_child_count() - 1)
	if p_top_hosted.scene_root.get_parent() == self:
		if (
			has_overlay
			and _parent_dim_overlay.visible
			and _parent_dim_overlay.get_parent() == self
		):
			_move_child_before(_parent_dim_overlay, p_top_hosted.scene_root)
		_move_child_before(_input_blocker, p_top_hosted.scene_root)
	_input_blocker.visible = true


## 把宿主的一个直接子节点移到另一个直接子节点之前。
## [param p_child] 要移动的子节点。
## [param p_anchor] 作为插入位置的参照子节点，移动后 p_child 紧邻其前。
func _move_child_before(p_child: Node, p_anchor: Node) -> void:
	if p_child == null or p_anchor == null or p_child == p_anchor:
		return
	if p_child.get_parent() != self or p_anchor.get_parent() != self:
		return
	var target_index: int = p_anchor.get_index()
	if p_child.get_index() < target_index:
		target_index -= 1
	move_child(p_child, target_index)
