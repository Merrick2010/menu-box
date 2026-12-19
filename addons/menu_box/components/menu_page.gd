@tool
@icon("res://addons/menu_box/icons/menu_page.svg")
class_name MenuPage
extends Node


##
## 可在场景中组合的菜单页面。
##
## 递归收集子节点中的 [MenuEntry] 声明并创建 [MenuSession]。[br]
## 默认缓存首个会话，让压入的子页面返回时仍保留原焦点与值。[br]
## 将 [member reuse_session] 设为 false 时，每次创建新会话，
## 并通过 [signal session_created] 把载荷交给场景配置动态内容。
##


## 新会话创建完成、尚未交给菜单栈时发出。
signal session_created(session: MenuSession, payload: Variant)


## 页面标识，由所属控制器注册为菜单上下文中的页面键。
@export var page_id: StringName = &""

## 首次创建会话时尝试设置的焦点。[br]
## 无效时保留首个可聚焦条目。
@export var initial_focus_id: StringName = &""

## 页面导航策略。[br]
## 留空时使用 MenuSession 的默认纵向线性策略。
@export var navigation_policy: NavigationPolicy = null

## 是否缓存并复用会话。[br]
## 为 true 时再次进入会恢复到上次离开时的状态。
@export var reuse_session: bool = true


## 最近创建的会话。[br]
## 不缓存时仅用于观察最近一次创建结果。
var _session: MenuSession = null

## 最近一次收集条目时是否未遇到缺失或重复的 id。
var _is_collection_valid: bool = true


## 作为 MenuContext 的页面工厂调用，返回新建或缓存的会话。[br]
## 页面声明无效时返回 null，并保留上下文与栈的原有行为。
func create_session(_p_context: MenuContext, p_payload: Variant = null) -> MenuSession:
	if reuse_session and _session != null:
		return _session
	if page_id.is_empty():
		push_error("MenuPage '%s' 缺少 page_id。" % name)
		return null
	var entries: Array[MenuEntryState] = []
	var seen: Dictionary[StringName, bool] = {}
	_is_collection_valid = true
	_collect_entries(self, entries, seen)
	if not _is_collection_valid:
		return null
	var state: MenuState = MenuState.new(page_id, entries)
	if state.entries.size() != entries.size() or state.page_id != page_id:
		push_error("MenuPage '%s' 的条目声明无效。" % name)
		return null
	if not initial_focus_id.is_empty():
		state.set_focus(initial_focus_id)
	var session: MenuSession = MenuSession.new(state, navigation_policy)
	if reuse_session:
		_session = session
	session_created.emit(session, p_payload)
	return session


## 根据当前场景声明创建只供编辑器预览的独立会话。[br]
## 不读取或写入缓存，也不发出 [signal session_created]。[br]
## 页面缺少 page_id 时仍可预览。
func create_preview_session() -> MenuSession:
	var entries: Array[MenuEntryState] = []
	var seen: Dictionary[StringName, bool] = {}
	_is_collection_valid = true
	_collect_entries(self, entries, seen)
	if not _is_collection_valid:
		return null
	var preview_id: StringName = page_id if not page_id.is_empty() else &"__preview__"
	var state: MenuState = MenuState.new(preview_id, entries)
	if state.entries.size() != entries.size():
		return null
	if not initial_focus_id.is_empty():
		state.set_focus(initial_focus_id)
	return MenuSession.new(state, navigation_policy)


## 丢弃已缓存会话，下次进入页面时重新读取场景中的初始声明。
func invalidate() -> void:
	_session = null


## 返回已缓存的会话。[br]
## 尚未创建或配置为不复用时返回 null。
func get_cached_session() -> MenuSession:
	return _session


## 深度优先收集子节点里的 MenuEntry，并校验缺失或重复的条目 id。
func _collect_entries(
	p_root: Node,
	p_entries: Array[MenuEntryState],
	p_seen: Dictionary[StringName, bool],
) -> void:
	for child: Node in p_root.get_children():
		if child is MenuPage:
			continue
		if child is MenuEntry:
			var entry_node: MenuEntry = child as MenuEntry
			if entry_node.entry_id.is_empty():
				push_error("MenuPage '%s' 中的 MenuEntry '%s' 缺少 entry_id。" % [name, entry_node.name])
				_is_collection_valid = false
				continue
			if p_seen.has(entry_node.entry_id):
				push_error(
					"MenuPage '%s' 包含重复的条目 id '%s'。" % [name, entry_node.entry_id],
				)
				_is_collection_valid = false
				continue
			p_seen[entry_node.entry_id] = true
			p_entries.append(entry_node.to_state())
		_collect_entries(child, p_entries, p_seen)
