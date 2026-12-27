@tool
@icon("res://addons/menu_box/icons/menu_page.svg")
class_name MenuPage
extends Node


##
## 场景中的菜单页面声明与会话工厂。
##
## 创建会话时递归收集页面子树中的 [MenuEntry] 并转换为 [MenuEntryState]。[br]
## [member reuse_session] 决定是否复用首次创建的会话，[method invalidate] 可丢弃旧缓存。[br]
## 页面只保存声明，运行时会话状态不会回写场景，也不持有菜单栈或展示器。
##


## 新会话构建完成、尚未交给菜单栈时发出。[br]
## [param session] 新建的 [MenuSession]。启用复用时在发出前已写入缓存。[br]
## [param payload] 触发本次创建的载荷，原样透传且不解释。命中缓存和编辑器预览均不发出。
signal session_created(session: MenuSession, payload: Variant)


@export_group("Identity")
## 页面标识。由控制器注册为上下文中的页面键，
## 并写入新 [MenuState.page_id]。[br]
## 在控制器内必须非空且唯一，重复页面在 setup 收集时被报告并跳过。[br]
## 正式创建会话时为空会推送错误并返回 null。编辑器预览允许为空，
## 改用 [code]&"__preview__"[/code]。[br]
## 修改本属性不会改变已创建会话的 page_id，下次新建或重建才读取新值。
@export var page_id: StringName = &""

## 首次创建会话时尝试设置的焦点。[br]
## 为空字符串 [code]&""[/code] 时不额外设置焦点，沿用状态初始化选出的焦点。[br]
## 非空时调用 [method MenuState.set_focus]。目标不存在、隐藏、禁用或不可聚焦时设置失败，[br]
## 保留首个可聚焦条目。这里不启用禁用聚焦，即使策略允许聚焦禁用条目也不会选中它。[br]
## 只在新状态创建时应用（含预览），命中缓存不会重设焦点。可在 [signal session_created] 中调整。
@export var initial_focus_id: StringName = &""

@export_group("Navigation")
## 页面导航策略。[br]
## 构造新 [MenuSession] 时传入，并由会话回退为按实际控件布局导航的
## [LayoutNavigationPolicy]。[br]
## 赋了 [member navigation_preset] 时本属性不生效，可直接写策略类实现自定义导航。[br]
## 只在新会话构造时读取。之后修改本属性不会替换已缓存会话的 [member MenuSession.policy]，[br]
## 可修改活动会话的 policy，或调用 [method invalidate] 后重建会话。
@export var navigation_policy: NavigationPolicy = null

## 易用的导航预设，优先于 [member navigation_policy]。[br]
## 非空时每次新建会话（含编辑器预览）都会调用 [method MenuNavigationPreset.create_policy]
## 创建独立策略。[br]
## 为空时沿用 [member navigation_policy]，两者都为空时使用自动布局策略。[br]
## 像 [member navigation_policy] 一样只在新会话构造时读取，修改后需
## [method invalidate] 并重建，或直接修改活动会话的策略。
@export var navigation_preset: MenuNavigationPreset = null

@export_group("Session")
## 是否缓存并复用会话。[br]
## [method create_session] 直接返回 [member _session]，
## 保留焦点、值与 metadata，[br]
## 不再读取子节点或发出 [signal session_created]，并忽略新载荷。[br]
## 为 [code]false[/code] 时每次新建会话且不更新 [member _session]。切换本属性本身不清除旧缓存，[br]
## 要丢弃旧引用需调用 [method invalidate]。
@export var reuse_session: bool = true

@export_group("Embedded Scene")
## 本页所有内嵌菜单共用的默认配置。[br]
## 条目的 [member MenuEntry.embedded_config] 中未指定的字段会继承这里的值，
## 仍为空的字段再继承项目全局配置。每次收集条目时写入状态快照。
@export var embedded_config: MenuEmbeddedConfig = null


## 启用复用时使用的缓存会话。[br]
## 仅在 [member reuse_session] 为 [code]true[/code] 且成功新建时写入。命中缓存不改变它，[br]
## [method invalidate] 将其清空，[member reuse_session] 为 [code]false[/code] 时
## 新建会话也不更新它。[br]
## 关闭复用不会清空该引用，因此仍可能通过 [method get_cached_session] 读到先前缓存。
var _session: MenuSession = null

## 最近一次收集条目时是否未遇到缺失或重复的 id。[br]
## [method create_session] 与 [method create_preview_session] 每次收集前先设为
## [code]true[/code]。[br]
## [method _collect_entries] 遇到空 id 或重复 id 时设为 [code]false[/code]，调用方据此返回 null。
var _is_collection_valid: bool = true


## 作为 [MenuContext] 的页面工厂被调用，返回缓存的或新建的会话。[br]
## [param _p_context] 调用方传入的菜单上下文。当前实现不使用也不保存，仅用于匹配工厂签名。[br]
## [param p_payload] 页面载荷。新建成功后原样随 [signal session_created] 发出，[br]
## 页面不解释或写入条目。命中缓存时完全忽略。[br]
## 启用复用且已有 [member _session] 时直接返回该会话，不重新校验页面或条目。[br]
## 否则读取当前节点声明并收集条目。[member page_id] 为空、条目 id 为空或重复、[br]
## 或 [MenuState] 拒绝条目集合时，推送错误并返回 null，不写缓存也不发信号。[br]
## 新建成功时按 [member initial_focus_id] 尝试设置焦点，构造 [MenuSession]。[br]
## 启用复用时更新缓存，随后发出 [signal session_created] 并返回新会话。[br]
## 不修改场景节点，也不直接操作菜单栈。信号处理器可在返回前修改新会话。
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
	for entry: MenuEntryState in entries:
		if embedded_config != null and not entry.metadata.has(&"embedded_page_config"):
			entry.metadata[&"embedded_page_config"] = embedded_config
	var state: MenuState = MenuState.new(page_id, entries)
	if state.entries.size() != entries.size() or state.page_id != page_id:
		push_error("MenuPage '%s' 的条目声明无效。" % name)
		return null
	var policy: NavigationPolicy = _resolve_navigation_policy()
	_apply_initial_focus(state, policy)
	var session: MenuSession = MenuSession.new(state, policy)
	if reuse_session:
		_session = session
	session_created.emit(session, p_payload)
	return session


## 根据当前节点声明创建只供编辑器预览的独立会话。[br]
## 不读取、不写入 [member _session]，不发出 [signal session_created]，也不修改菜单栈或上下文。[br]
## [member page_id] 为空时改用 [code]&"__preview__"[/code] 作为临时页面标识，仍可预览。[br]
## 条目收集失败（空或重复 id）时返回 null。[MenuState] 的条目数量校验失败时也返回 null。[br]
## 成功时返回新建 [MenuSession]，按 [member initial_focus_id] 尝试设置焦点，[br]
## 导航优先取 [member navigation_preset]，其次 [member navigation_policy]。[br]
## 两者均为空时使用内置布局导航策略。结果不进入任何缓存。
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
	for entry: MenuEntryState in entries:
		if embedded_config != null and not entry.metadata.has(&"embedded_page_config"):
			entry.metadata[&"embedded_page_config"] = embedded_config
	var policy: NavigationPolicy = _resolve_navigation_policy()
	_apply_initial_focus(state, policy)
	return MenuSession.new(state, policy)


## 按生效策略应用显式初始焦点，或从首个可聚焦条目开始选择。[br]
## [param p_state] 是刚创建的会话状态，尚未绑定到 [MenuSession]。[br]
## [param p_policy] 是生效策略，可为 null，其 [member NavigationPolicy.can_focus_disabled]
## 为 true 时，初始位置也允许落在可聚焦的禁用条目上。显式初始焦点无效时保留自动选择。[br]
## 只修改 [param p_state] 的焦点标识，不发出通知。
func _apply_initial_focus(p_state: MenuState, p_policy: NavigationPolicy) -> void:
	var allow_disabled: bool = p_policy != null and p_policy.can_focus_disabled
	if not initial_focus_id.is_empty():
		p_state.set_focus(initial_focus_id, allow_disabled)
	elif allow_disabled:
		p_state.set_focus(&"")
		p_state.ensure_valid_focus(-1, true)


## 读取页面声明，选出生效的导航策略。[br]
## 预设优先，每次调用都创建独立实例。没有预设时返回显式策略，仍为空则由会话回退布局。
func _resolve_navigation_policy() -> NavigationPolicy:
	if navigation_preset != null:
		return navigation_preset.create_policy()
	return navigation_policy


## 丢弃缓存引用，使 [member _session] 变为 null。[br]
## 不修改 [member reuse_session]，也不会从已有 [MenuStack] 中移除或重置会话。[br]
## 已压栈会话、展示器和宿主可继续使用原对象。下次新建会重新读取当前节点声明并发出
## [signal session_created]。
func invalidate() -> void:
	_session = null


## 返回当前缓存引用 [member _session]，尚未缓存时为 null。[br]
## 启用复用并成功新建后指向该缓存会话。把 [member reuse_session] 设为 [code]false[/code] 本身
## 不会清空它，且关闭复用时新建的会话不会更新它。可用 [method invalidate] 丢弃旧引用。[br]
## 返回的会话仍可能被菜单栈使用，本方法不复制或重新创建会话。
func get_cached_session() -> MenuSession:
	return _session


## 深度优先遍历 [param p_root] 的后代，把有效 [MenuEntry] 转为状态并追加到列表。[br]
## [param p_root] 遍历起点。只检查其子节点及后代，不检查 p_root 自身。[br]
## [param p_entries] 接收状态的有序数组。按遍历顺序追加，不清空调用方已有内容。[br]
## [param p_seen] 已收集标识的判重集合。跨整个子树生效，发现有效标识后写入，调用方应传空字典。[br]
## 子节点为 [MenuPage] 时跳过其整个分支。遇到空或重复 [member MenuEntry.entry_id] 时推送错误，[br]
## 把 [member _is_collection_valid] 设为 [code]false[/code]，跳过该条目及其分支
## 后继续遍历其他节点。[br]
## 无返回值。条目顺序即遍历顺序，条目 metadata 的生成规则见 [method MenuEntry.to_state]。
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
