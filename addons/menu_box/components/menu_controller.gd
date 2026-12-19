@tool
@icon("res://addons/menu_box/icons/menu_controller.svg")
class_name MenuController
extends Node


##
## 把场景中的 [MenuPage]、[MenuInputRouter] 和 [MenuPresenter] 接成完整菜单。
##
## 控制器创建菜单上下文与会话栈，注册全部页面后压入 [member initial_page_id]。[br]
## 默认随节点入树自动 setup。[br]
## 需要在 setup 前连接 signal 或修改业务节点时，可在场景中关闭 [member auto_setup]，
## 再于父节点 _ready 中显式调用 setup。[br]
## setup 幂等，重复调用不会新建栈、重复连接或重复压页。
##


## 首次 setup 完成、初始页面已尝试压栈后发出。
signal setup_completed


## 首次创建后压入的页面标识。[br]
## 留空时只装配上下文、路由与展示器。
@export var initial_page_id: StringName = &""

## 是否在控制器自身 _ready 时自动 setup。[br]
## 测试手动调用根 _ready 的演示场景可关闭它。
@export var auto_setup: bool = true

## 与控制器相连的路由器。[br]
## 留空时查找后代中的第一个 MenuInputRouter。
@export var router: MenuInputRouter = null

## 与控制器相连的展示器。[br]
## 留空时查找后代中的第一个 MenuPresenter。
@export var presenter: MenuPresenter = null

## 是否在编辑器中实时驱动页面与展示器的预览。[br]
## 不会调用 setup 或创建运行时栈。
@export var preview_in_editor: bool = true

## 可选的场景式子菜单宿主。[br]
## 留空时查找后代中的第一个 MenuSceneHost；找到后由宿主接管展示与分层。
@export var scene_host: MenuSceneHost = null


## 页面标识到已注册 MenuPage 的映射。
var pages: Dictionary[StringName, MenuPage] = {}

## 集中注册页面、动作与服务并提供给栈的上下文。
var context: MenuContext = null

## 管理活动会话的唯一栈。
var stack: MenuStack = null

## 是否已完成 setup。
var _is_setup: bool = false

## 上一次交给预览展示器的编辑器预览展示器。
var _editor_preview_presenter: MenuPresenter = null

## 上一次编辑器预览扫描到的场景字段签名，用来避免重复刷新。
var _editor_preview_signature: String = ""

## 上一次交给预览的展示器配置签名。[br]
## 容器、视图场景或工厂变化时需要重建视图。
var _editor_preview_presenter_signature: String = ""


func _enter_tree() -> void:
	set_process(Engine.is_editor_hint())


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		_clear_editor_preview()
		set_process(false)


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(true)
		refresh_editor_preview()
		return
	if auto_setup:
		setup()


func _process(_p_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	refresh_editor_preview()


## 重新扫描场景声明并刷新编辑器预览。[br]
## 编辑器中由 _process 持续调用。[br]
## 工具脚本也可主动调用。不会修改 setup 的运行时会话。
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
## 重复调用直接返回 true。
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


## 是否已完成 setup。
func is_setup() -> bool:
	return _is_setup


## 返回已注册的页面节点。[br]
## 不存在时返回 null。
func get_page(p_entry_id: StringName) -> MenuPage:
	return pages.get(p_entry_id) as MenuPage


## 解析编辑器预览使用的展示器。[br]
## 优先显式引用，否则查找子树，不写回导出属性。
func _resolve_preview_presenter() -> MenuPresenter:
	if presenter != null and is_instance_valid(presenter):
		return presenter
	return _find_presenter(self)


## 解析编辑器预览的页面。[br]
## initial_page_id 为空时取深度优先的第一个 MenuPage。
func _resolve_preview_page() -> MenuPage:
	if initial_page_id.is_empty():
		return _find_first_preview_page(self)
	return _find_preview_page(self, initial_page_id)


## 清空编辑器预览通道和签名，不触碰运行时 stack、pages 与 context。
func _clear_editor_preview() -> void:
	if _editor_preview_presenter != null and is_instance_valid(_editor_preview_presenter):
		_editor_preview_presenter.clear_editor_preview()
	_editor_preview_presenter = null
	_editor_preview_signature = ""
	_editor_preview_presenter_signature = ""


## 构造展示器预览配置的签名，用于识别容器、视图场景和工厂的变化。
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
		parts.append("factory=%s" % str(p_presenter.entry_view_factory))
	return "||".join(parts)


## 构造全部页面、条目和展示器设置的签名。[br]
## 签名变化时才重新创建预览状态。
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


## 按场景树顺序追加全部页面的预览相关字段。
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


## 按深度优先顺序追加页面名下 MenuEntry 的全部初始声明字段。
func _append_entries_signature(p_root: Node, p_parts: PackedStringArray) -> void:
	for child: Node in p_root.get_children():
		if child is MenuPage:
			continue
		if child is MenuEntry:
			var entry: MenuEntry = child as MenuEntry
			p_parts.append(
				"entry=%d|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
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
				],
			)
		_append_entries_signature(child, p_parts)


## 构造导航策略的脚本与全部脚本变量签名，让检查器里的策略参数同样实时生效。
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


## 深度优先查找指定 page_id 的页面节点。[br]
## 不修改运行时 pages 映射。
func _find_preview_page(p_root: Node, p_page_id: StringName) -> MenuPage:
	for child: Node in p_root.get_children():
		if child is MenuPage and (child as MenuPage).page_id == p_page_id:
			return child as MenuPage
		var found: MenuPage = _find_preview_page(child, p_page_id)
		if found != null:
			return found
	return null


## 深度优先查找第一个 MenuPage，用于 initial_page_id 留空时的编辑器预览。
func _find_first_preview_page(p_root: Node) -> MenuPage:
	for child: Node in p_root.get_children():
		if child is MenuPage:
			return child as MenuPage
		var found: MenuPage = _find_first_preview_page(child)
		if found != null:
			return found
	return null


## 递归登记当前子树中的页面。[br]
## 空或重复的 page_id 会跳过并报告错误。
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


## 在子树中查找第一个菜单展示器。
func _find_presenter(p_root: Node) -> MenuPresenter:
	for child: Node in p_root.get_children():
		if child is MenuPresenter:
			return child as MenuPresenter
		var found: MenuPresenter = _find_presenter(child)
		if found != null:
			return found
	return null


## 在子树中查找第一个菜单路由器。
func _find_router(p_root: Node) -> MenuInputRouter:
	for child: Node in p_root.get_children():
		if child is MenuInputRouter:
			return child as MenuInputRouter
		var found: MenuInputRouter = _find_router(child)
		if found != null:
			return found
	return null


## 在子树中查找第一个场景式子菜单宿主。
func _find_scene_host(p_root: Node) -> MenuSceneHost:
	for child: Node in p_root.get_children():
		if child is MenuSceneHost:
			return child as MenuSceneHost
		var found: MenuSceneHost = _find_scene_host(child)
		if found != null:
			return found
	return null
