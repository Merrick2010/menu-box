@tool
@icon("res://addons/menu_box/icons/menu_controller.svg")
class_name MenuController
extends Node


##
## 菜单装配与运行时入口：发现页面、创建上下文和会话栈，并连接输入路由与展示器。
##
## 通常作为菜单场景中的一个 [Node] 使用，一个场景配置一个控制器即可。首次 [method setup]
## 会递归收集控制器子树中的 [MenuPage]，按 [member page_id] 写入 [member pages]，向新建的
## [MenuContext] 注册各页面的 [method MenuPage.create_session] 工厂，再创建唯一的 [MenuStack]。[br]
## 空或重复的 page_id 在收集时报告错误并跳过，不阻止其余页面继续注册。[br]
## 运行时在自身 [method Node._ready] 中按 [member auto_setup] 调用 [method setup]。[br]
## 需要先注册动作、服务或调整节点时，可关闭自动初始化并在父节点 _ready 中显式调用。[br]
## [method setup] 幂等：成功后重复调用立即返回 [code]true[/code]，不重建栈、不重连或重压页面。[br]
## 若解析到 [member scene_host]，宿主会连接同一控制器并接管场景子页面的上下文注册、
## 根展示器的固定展示与会话分层。此时控制器不直接绑定展示器。[br]
## 否则 [method setup] 直接调用 [method MenuPresenter.bind] 绑定根展示器。[br]
## 编辑器内只有预览通道：按 [member preview_in_editor] 驱动展示器，不调用 [method setup]，
## 不创建运行时 [member stack] 或修改 [member pages]。
##


## 首次 setup 完成、非空初始页面已尝试压栈后发出。[br]
## 若初始页面压栈失败，setup 仍会推送错误、结束并发出本信号。页面注册或宿主连接失败时不发出。[br]
## 重复 setup 直接返回，不会再次发出。
signal setup_completed


## 首次创建后压入的页面标识。[br]
## 默认 [code]&""[/code]。非空时在首次 setup 末尾调用 [method MenuStack.push_page]，
## 页面必须已注册。[br]
## 压栈失败只推送错误，[method setup] 仍返回 [code]true[/code] 并发出 [signal setup_completed]。[br]
## 此时栈可能仍为空。留空时不压页，运行时不会自动选择第一页，编辑器预览则回退到首个 [MenuPage]。[br]
## 只在首次 setup 读取，之后修改不会自动切页或重新压栈。
@export var initial_page_id: StringName = &""

## 是否在控制器自身 _ready 时自动 setup。[br]
## 默认 [code]true[/code]，仅运行时生效，编辑器 _ready 只刷新预览。自动调用早于父节点 _ready。[br]
## 设为 [code]false[/code] 后需自行调用 [method setup]。在 _ready 之后修改不会补调用或撤销初始化。
@export var auto_setup: bool = true

## 与控制器相连的路由器。[br]
## 默认 null。首次 setup 遇到 null 时在控制器子树中深度优先查找首个 [MenuInputRouter] 并写回。[br]
## 页面注册成功后把 [member MenuInputRouter.stack] 设为共享栈，不改动其开关和动作名。[br]
## 已在 setup 后替换本引用不会自动重新绑定或设置 stack。
@export var router: MenuInputRouter = null

## 与控制器相连的展示器。[br]
## 默认 null。首次 setup 遇到 null 时在控制器子树中深度优先查找首个 [MenuPresenter] 并写回。[br]
## 未解析到 [member scene_host] 时调用 presenter.bind(stack, router, view_container)。[br]
## 有场景宿主时由 [method MenuSceneHost.attach] 接管根展示器的固定展示和子层绑定。[br]
## 已在 setup 后替换本引用不会自动重新绑定。编辑器预览解析展示器时不写回本属性。
@export var presenter: MenuPresenter = null

## 是否在编辑器中实时驱动页面与展示器的预览。[br]
## 默认 [code]true[/code]。为 [code]false[/code] 时 [method refresh_editor_preview]
## 会清除已有预览。[br]
## 在编辑器轮询生效时重新开启，下一次刷新会重建预览视图。[br]
## 只影响编辑器显示，不调用 setup，也不创建或修改运行时栈、pages 与 context。
@export var preview_in_editor: bool = true

## 可选的场景式子菜单宿主。[br]
## 默认 null。首次 setup 遇到 null 时在控制器子树中深度优先查找首个 [MenuSceneHost] 并写回。[br]
## 非 null 时，页面注册与路由器接线完成后调用 scene_host.attach(self)。连接成功后由宿主[br]
## 登记场景页面、固定根展示器并管理分层。控制器不直接调用 presenter.bind。[br]
## attach 失败会恢复 [member _is_setup] 为 [code]false[/code]、解绑非 null 的 presenter，
## 并返回 false。[br]
## 宿主会回滚自身尚未完成的页面登记。仅首次 setup 解析此引用，之后替换不会自动重连。
@export var scene_host: MenuSceneHost = null


## 页面标识到已注册 [MenuPage] 的映射，默认空字典。[br]
## 仅在 setup 时重建：先清空，再按控制器子树的深度优先顺序填入收集到的页面。[br]
## 空标识或重复标识的页面会被报告并跳过，重复时保留先遇到的页面。[br]
## 注册到 [member context] 的工厂以该次收集结果为准。直接修改本字典不会同步工厂或栈。
var pages: Dictionary[StringName, MenuPage] = {}

## 菜单共享上下文，默认 null。[br]
## 首次 setup 时新建 [MenuContext]，用于注册页面工厂，并向控制器、宿主和所有会话
## 提供业务动作与服务。[br]
## setup 成功后项目可通过它注册动作与服务。不要在 setup 前解引用。[br]
## 页面注册或宿主连接失败时它可能已部分填充，但 setup 返回 false。
var context: MenuContext = null

## 管理活动会话的唯一运行时栈，默认 null。[br]
## 首次 setup 时以 [member context] 创建。路由器通过 [member MenuInputRouter.stack] 指向它，[br]
## 展示器或场景宿主也绑定它。业务动作执行期间栈会拒绝重入派发和直接修改，[br]
## 动作处理器应返回 [MenuResult]。菜单外部可直接管理栈，重复 setup 不会替换该实例。
var stack: MenuStack = null

## 是否已完成首次 setup，默认 [code]false[/code]。[br]
## 成功后为 [code]true[/code]，重复 setup 据此直接返回。场景宿主 attach 失败时
## 恢复为 [code]false[/code]。[br]
## 页面工厂注册失败时保持 [code]false[/code]。该标志不反映初始页面是否实际压栈成功。
var _is_setup: bool = false

## 上一次交给编辑器预览的展示器，默认 null。[br]
## 刷新时用于在展示器或其配置变化时清理旧预览。不拥有、不释放节点，使用前检查有效性。[br]
## 仅属于编辑器预览通道，不表示运行时 presenter 的绑定目标。
var _editor_preview_presenter: MenuPresenter = null

## 上一次编辑器预览扫描到的完整场景字段签名，默认空字符串。[br]
## 与最新签名相同则跳过刷新，避免每帧重建会话与视图。清空预览时会重置。[br]
## 签名涵盖初始页面、展示器配置、选中页面，以及页面、条目和导航策略脚本变量。
var _editor_preview_signature: String = ""

## 上一次交给预览的展示器配置签名。[br]
## 默认空字符串。包含展示器实例、视图容器、条目视图场景及资源路径、条目视图工厂。[br]
## 同一展示器的这些配置变化时用于清理旧视图并重新创建。清空预览时重置。
var _editor_preview_presenter_signature: String = ""


## 节点进入场景树时调用。[br]
## 仅根据 [method Engine.is_editor_hint] 开启或关闭本节点处理：编辑器内开启轮询以刷新预览，[br]
## 运行时不自动 setup，也不修改展示器或路由连接。
func _enter_tree() -> void:
	set_process(Engine.is_editor_hint())


## 节点离开场景树时调用。[br]
## 编辑器内清除预览展示器状态与签名并关闭处理。运行时不清理已创建的上下文、栈或路由连接，[br]
## 也不调用宿主 detach。
func _exit_tree() -> void:
	if Engine.is_editor_hint():
		_clear_editor_preview()
		set_process(false)


## 节点就绪时调用。[br]
## 编辑器内开启处理并立即刷新预览后返回，不调用 setup。[br]
## 运行时仅在 [member auto_setup] 为 [code]true[/code] 时调用 setup，并忽略其返回值。
func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(true)
		refresh_editor_preview()
		return
	if auto_setup:
		setup()


## 编辑器预览的逐帧刷新入口。[br]
## [param _p_delta] 引擎传入的帧间隔。实现不按时间步长计算，只重新扫描声明，故未使用该值。[br]
## 非编辑器环境直接返回。编辑器内调用 [method refresh_editor_preview]，签名未变时内部跳过。[br]
## 不返回结果，也不直接修改运行时会话。
func _process(_p_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	refresh_editor_preview()


## 重新扫描场景声明并刷新编辑器预览。[br]
## [member preview_in_editor] 为 false 时清除预览并返回。否则解析展示器和目标页面并计算签名。[br]
## 签名未变时直接返回。变化时按需先清理旧展示器的预览，再在依赖齐全时创建并展示预览会话。[br]
## 目标页面由非空 initial_page_id 匹配，留空时取深度优先找到的首个 [MenuPage]。[br]
## 缺少展示器、其 [member MenuPresenter.view_container] 或目标页面，或预览会话创建失败时，[br]
## 清除当前展示器的预览。[br]
## 不调用 setup，也不修改运行时 stack、pages、context 或 _is_setup。工具脚本可主动调用。
func refresh_editor_preview() -> void:
	if not preview_in_editor:
		_clear_editor_preview()
		return
	var preview_presenter: MenuPresenter = _resolve_preview_presenter()
	var preview_page: MenuPage = _resolve_preview_page()
	var preview_presenter_signature: String = _build_editor_preview_presenter_signature(
		preview_presenter,
	)
	var signature: String = _build_editor_preview_signature(preview_presenter, preview_page)
	if signature == _editor_preview_signature:
		return
	_editor_preview_signature = signature
	if (
		_editor_preview_presenter != null
		and is_instance_valid(_editor_preview_presenter)
		and (
			_editor_preview_presenter != preview_presenter
			or _editor_preview_presenter_signature != preview_presenter_signature
		)
	):
		_editor_preview_presenter.clear_editor_preview()
	_editor_preview_presenter = preview_presenter
	_editor_preview_presenter_signature = preview_presenter_signature
	if preview_presenter == null or preview_presenter.view_container == null or preview_page == null:
		if preview_presenter != null:
			preview_presenter.clear_editor_preview()
		return
	var preview_session: MenuSession = preview_page.create_preview_session()
	if preview_session == null:
		preview_presenter.clear_editor_preview()
		return
	preview_presenter.preview_session(preview_session)


## 查找依赖、注册场景页面并绑定路由和展示器。[br]
## [member _is_setup] 已为 true 时直接返回 [code]true[/code]，不重建、不重连、不发信号。[br]
## 首次调用先解析为 null 的 presenter、router 与 scene_host，再新建 context 与 stack，[br]
## 清空并收集 pages，并把每个页面工厂注册到 context。注册失败会推送错误并返回 false。[br]
## 注册成功后设置 router.stack。存在 scene_host 时调用 attach 由宿主接管展示与分层，[br]
## attach 失败会回滚 _is_setup、解绑 presenter 并返回 false。否则在 presenter 非 null 时 bind。[br]
## 最后在 initial_page_id 非空时尝试 push_page。失败只 push_error，不回滚也不改返回值。[br]
## 成功路径发出 [signal setup_completed] 并返回 [code]true[/code]，包括初始页未打开的情况。[br]
## 未配置 initial_page_id 时不压入页面。失败时已创建的局部对象不会被完整回滚。
func setup() -> bool:
	if _is_setup:
		return true
	if presenter == null:
		presenter = _find_presenter(self)
	if router == null:
		router = _find_router(self)
	if scene_host == null:
		scene_host = _find_scene_host(self)
	context = MenuContext.new()
	stack = MenuStack.new(context)
	pages.clear()
	_collect_pages(self)
	for registered_page: MenuPage in pages.values():
		if not context.register_page(
			registered_page.page_id,
			Callable(registered_page, &"create_session"),
		):
			push_error("MenuController 无法注册页面 '%s'。" % registered_page.page_id)
			return false
	if router != null:
		router.stack = stack
	_is_setup = true
	if scene_host != null and not scene_host.attach(self):
		push_error("MenuController 无法连接场景式子菜单宿主。")
		_is_setup = false
		if presenter != null:
			presenter.unbind()
		return false
	if scene_host == null and presenter != null:
		presenter.bind(stack, router, presenter.view_container)
	if not initial_page_id.is_empty() and not stack.push_page(initial_page_id):
		push_error("MenuController 无法打开初始页面 '%s'。" % initial_page_id)
	setup_completed.emit()
	return true


## 返回 [member _is_setup]，表示首次装配是否已成功完成。[br]
## 不触发 setup，也不检查初始页面是否实际压栈。宿主 attach 失败后为 [code]false[/code]。
func is_setup() -> bool:
	return _is_setup


## 按页面标识返回 [member pages] 中已收集的 [MenuPage]。[br]
## [param p_entry_id] 要查询的页面标识。仅在本次 setup 已收集的页面中精确匹配。[br]
## 找到时返回对应节点，不存在或尚未 setup 时返回 null。不会向 [member context] 请求创建会话。
func get_page(p_entry_id: StringName) -> MenuPage:
	return pages.get(p_entry_id) as MenuPage


## 解析编辑器预览使用的展示器。[br]
## 若 [member presenter] 非 null 且实例有效则直接返回。访问已释放对象时视为未配置。[br]
## 否则返回在控制器子树中深度优先找到的第一个 [MenuPresenter]，都没有时返回 null。[br]
## 不写回 [member presenter]，也不改变运行时绑定。
func _resolve_preview_presenter() -> MenuPresenter:
	if presenter != null and is_instance_valid(presenter):
		return presenter
	return _find_presenter(self)


## 解析编辑器预览要展示的页面，返回节点或 null。[br]
## [member initial_page_id] 非空时按 page_id 深度优先精确匹配，不匹配时不回退其他页面。[br]
## 留空时直接取控制器子树中深度优先找到的首个 [MenuPage]。[br]
## 只扫描当前场景子树，不查询 [member pages]，也不创建会话。
func _resolve_preview_page() -> MenuPage:
	if initial_page_id.is_empty():
		return _find_first_preview_page(self)
	return _find_preview_page(self, initial_page_id)


## 通知仍有效的已跟踪展示器清除预览，并重置跟踪引用和两个签名。[br]
## 展示器引用已释放时只重置字段。不触碰运行时 [member stack]、[member pages]
## 或 [member context]。[br]
## 不改变绑定、焦点和菜单条目，也不调用 setup。
func _clear_editor_preview() -> void:
	if _editor_preview_presenter != null and is_instance_valid(_editor_preview_presenter):
		_editor_preview_presenter.clear_editor_preview()
	_editor_preview_presenter = null
	_editor_preview_signature = ""
	_editor_preview_presenter_signature = ""


## 构造展示器预览配置签名，用于识别实例、容器、视图场景和工厂的变化。[br]
## [param p_presenter] 待描述的展示器，可为 null。null 时返回标记为 none 的字符串。[br]
## 非 null 时包含展示器实例 id、view_container 实例 id 或 none、entry_view_scene 实例 id 与[br]
## resource_path 或 none、skin 实例 id 与 resource_path 或 none，
## 以及 entry_view_factory 的字符串形式。[br]
## 返回由 [code]||[/code] 连接的非空字符串。只读取配置，不创建视图或修改展示器。
func _build_editor_preview_presenter_signature(
	p_presenter: MenuPresenter,
) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if p_presenter == null:
		parts.append("presenter=none")
	else:
		parts.append("presenter=%d" % p_presenter.get_instance_id())
		if p_presenter.view_container != null and is_instance_valid(p_presenter.view_container):
			parts.append("container=%d" % p_presenter.view_container.get_instance_id())
		else:
			parts.append("container=none")
		if p_presenter.entry_view_scene != null:
			parts.append(
				"scene=%d:%s" % [
					p_presenter.entry_view_scene.get_instance_id(),
					p_presenter.entry_view_scene.resource_path,
				],
			)
		else:
			parts.append("scene=none")
		if p_presenter.skin != null:
			parts.append(
				"skin=%d:%s" % [
					p_presenter.skin.get_instance_id(),
					p_presenter.skin.resource_path,
				],
			)
		else:
			parts.append("skin=none")
		parts.append("factory=%s" % str(p_presenter.entry_view_factory))
	return "||".join(parts)


## 构造编辑器预览完整签名，决定是否重建预览会话与视图。[br]
## [param p_presenter] 当前预览展示器，可为 null，转发给展示器配置签名构造。[br]
## [param p_page] 当前选中的预览页面，可为 null。null 时以实例 id 0 进入签名。[br]
## 结果包含 initial_page_id、展示器配置、选中页面 id，以及按场景树深度优先追加的[br]
## 全部页面字段、条目字段和导航策略脚本变量。[br]
## 返回由 [code]||[/code] 连接的快照字符串。无副作用，只用于与上次签名比较。
func _build_editor_preview_signature(
	p_presenter: MenuPresenter,
	p_page: MenuPage,
) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("initial=%s" % str(initial_page_id))
	parts.append(_build_editor_preview_presenter_signature(p_presenter))
	parts.append("selected=%d" % (p_page.get_instance_id() if p_page != null else 0))
	_append_pages_signature(self, parts)
	return "||".join(parts)


## 按场景树深度优先顺序，把 [param p_root] 后代中所有页面的预览字段追加到签名片段。[br]
## [param p_root] 遍历起点。不追加 p_root 自身，只遍历其子节点及后代。[br]
## [param p_parts] 接收字符串片段的数组。原地追加，不清空或返回新数组。[br]
## 每个 [MenuPage] 追加实例 id、名称、page_id、initial_focus_id、reuse_session 及策略签名，[br]
## 随后追加归属于该页面的条目字段。遍历仍继续进入嵌套页面。无返回值，只读声明。
func _append_pages_signature(p_root: Node, p_parts: PackedStringArray) -> void:
	for child: Node in p_root.get_children():
		if child is MenuPage:
			var page: MenuPage = child as MenuPage
			p_parts.append(
				"page=%d|%s|%s|%s|%s|%s" % [
					page.get_instance_id(),
					str(page.name),
					str(page.page_id),
					str(page.initial_focus_id),
					str(page.reuse_session),
					_get_policy_signature(page.navigation_policy),
				],
			)
			_append_entries_signature(page, p_parts)
		_append_pages_signature(child, p_parts)


## 按深度优先顺序，把 [param p_root] 后代中 [MenuEntry] 的声明字段追加到签名片段。[br]
## [param p_root] 页面或任意节点。不追加自身，只遍历后代。[br]
## [param p_parts] 接收字符串片段的数组。原地追加，不清空或返回新数组。[br]
## 遇到子节点 [MenuPage] 时跳过整个分支，避免把嵌套页面的条目算给当前页面。[br]
## 每个 [MenuEntry] 追加实例 id、节点名、entry_id、kind、value、label、value_text、[br]
## is_enabled、is_visible、can_focus、position、extra 与 view_scene 实例 id 和
## resource_path 或 none。无返回值，不创建状态或会话。
func _append_entries_signature(p_root: Node, p_parts: PackedStringArray) -> void:
	for child: Node in p_root.get_children():
		if child is MenuPage:
			continue
		if child is MenuEntry:
			var entry: MenuEntry = child as MenuEntry
			var view_scene_signature: String = "none"
			if entry.view_scene != null:
				view_scene_signature = "%d:%s" % [
					entry.view_scene.get_instance_id(),
					entry.view_scene.resource_path,
				]
			p_parts.append(
				"entry=%d|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
					entry.get_instance_id(),
					str(entry.name),
					str(entry.entry_id),
					str(entry.kind),
					var_to_str(entry.value),
					entry.label,
					entry.value_text,
					str(entry.is_enabled),
					str(entry.is_visible),
					str(entry.can_focus),
					var_to_str(entry.position),
					var_to_str(entry.extra),
					view_scene_signature,
				],
			)
		_append_entries_signature(child, p_parts)


## 构造导航策略的预览签名，使检查器里的脚本参数变化也能刷新预览。[br]
## [param p_policy] 页面使用的策略，可为 null。null 时返回 [code]default-policy[/code]。[br]
## 非 null 时以 [code]native[/code] 或策略脚本的 resource_path 开头，[br]
## 再按属性列表追加带 PROPERTY_USAGE_SCRIPT_VARIABLE 标记且名称非空的脚本变量及其值。[br]
## 返回由 [code]|[/code] 连接的字符串。不修改策略，也不遍历资源内置的非脚本属性。
func _get_policy_signature(p_policy: NavigationPolicy) -> String:
	if p_policy == null:
		return "default-policy"
	var script_resource: Script = p_policy.get_script() as Script
	var signature: String = "native"
	if script_resource != null:
		signature = script_resource.resource_path
	for property: Dictionary[String, Variant] in p_policy.get_property_list():
		var usage: int = int(property.get("usage", 0))
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var property_name: String = str(property.get("name", ""))
		if property_name.is_empty():
			continue
		signature += "|%s=%s" % [property_name, var_to_str(p_policy.get(property_name))]
	return signature


## 在 [param p_root] 的后代中深度优先查找指定 page_id 的页面。[br]
## [param p_root] 遍历起点，不检查该节点自身。[br]
## [param p_page_id] 要匹配的 [member MenuPage.page_id]。空值也按精确相等比较，不做特殊处理。[br]
## 找到第一个匹配节点时返回它，否则返回 null。不读取或修改运行时 [member pages]。
func _find_preview_page(p_root: Node, p_page_id: StringName) -> MenuPage:
	for child: Node in p_root.get_children():
		if child is MenuPage and (child as MenuPage).page_id == p_page_id:
			return child as MenuPage
		var found: MenuPage = _find_preview_page(child, p_page_id)
		if found != null:
			return found
	return null


## 深度优先查找 [param p_root] 后代中的第一个 [MenuPage]。[br]
## [param p_root] 遍历起点，不检查自身。按子节点顺序先访问节点再递归其子树。[br]
## 返回首个页面节点，未找到时为 null。用于 initial_page_id 留空时的编辑器预览。
func _find_first_preview_page(p_root: Node) -> MenuPage:
	for child: Node in p_root.get_children():
		if child is MenuPage:
			return child as MenuPage
		var found: MenuPage = _find_first_preview_page(child)
		if found != null:
			return found
	return null


## 递归收集 [param p_root] 后代中的 [MenuPage]，写入运行时 [member pages] 映射。[br]
## [param p_root] 遍历起点，不检查自身。遇到页面后仍继续遍历后代以发现嵌套页面。[br]
## 页面 page_id 为空时推送错误并跳过。与已收集标识重复时也推送错误并跳过，保留先遇到的页面。[br]
## 有效页面按 page_id 到节点写入。不返回值，错误不会使 setup 直接失败，也不创建会话。
func _collect_pages(p_root: Node) -> void:
	for child: Node in p_root.get_children():
		if child is MenuPage:
			var page: MenuPage = child as MenuPage
			if page.page_id.is_empty():
				push_error("MenuController 发现缺少 page_id 的 MenuPage '%s'。" % page.name)
			elif pages.has(page.page_id):
				push_error("MenuController 发现重复页面 '%s'。" % page.page_id)
			else:
				pages[page.page_id] = page
		_collect_pages(child)


## 深度优先查找 [param p_root] 后代中的第一个 [MenuPresenter]。[br]
## [param p_root] 遍历起点，不检查自身。先检查子节点，再递归其子树。[br]
## 返回找到的展示器，没有时返回 null。只读场景树，不写回 [member presenter] 或修改绑定。
func _find_presenter(p_root: Node) -> MenuPresenter:
	for child: Node in p_root.get_children():
		if child is MenuPresenter:
			return child as MenuPresenter
		var found: MenuPresenter = _find_presenter(child)
		if found != null:
			return found
	return null


## 深度优先查找 [param p_root] 后代中的第一个 [MenuInputRouter]。[br]
## [param p_root] 遍历起点，不检查自身。先检查子节点，再递归其子树。[br]
## 返回找到的路由器，没有时返回 null。只读场景树，不写回 [member router] 或修改 router.stack。
func _find_router(p_root: Node) -> MenuInputRouter:
	for child: Node in p_root.get_children():
		if child is MenuInputRouter:
			return child as MenuInputRouter
		var found: MenuInputRouter = _find_router(child)
		if found != null:
			return found
	return null


## 深度优先查找 [param p_root] 后代中的第一个 [MenuSceneHost]。[br]
## [param p_root] 遍历起点，不检查自身。先检查子节点，再递归其子树。[br]
## 返回找到的宿主，没有时返回 null。只读场景树，不写回 [member scene_host]，也不调用 attach。
func _find_scene_host(p_root: Node) -> MenuSceneHost:
	for child: Node in p_root.get_children():
		if child is MenuSceneHost:
			return child as MenuSceneHost
		var found: MenuSceneHost = _find_scene_host(child)
		if found != null:
			return found
	return null
