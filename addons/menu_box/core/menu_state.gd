@tool
@icon("res://addons/menu_box/icons/menu_state.svg")
class_name MenuState
extends RefCounted


##
## 一个菜单页面的纯数据状态。
##
## 维护条目集合与当前焦点，不读取输入、不修改视图、不等待动画，也不发出通知。[br]
## 通常由 [MenuSession] 持有并通过其方法修改，由 [NavigationPolicy] 读取 [member entries]
## 与各条目的 [member MenuEntryState.position] 解析候选，[MenuStack] 通过它按标识查找条目。[br]
## 所有变更方法都会在校验通过后同步修复焦点，使 [member focus_id] 指向可聚焦条目，
## 或指向空标识表示当前没有任何可聚焦条目。可聚焦由 [method can_focus_entry] 决定：
## 条目须可见、[member MenuEntryState.can_focus] 为 [code]true[/code]，
## 且未禁用或调用方允许聚焦禁用条目。[br]
## 本类不负责通知。通过 [MenuSession] 的方法修改会发出 [signal MenuSession.changed] 等信号，
## 直接调用这里的修改方法或直接改写 [member entries] 不会通知视图、栈或业务监听者。[br]
## 条目列表的标识约束只在 [method replace_entries] 中完整校验（非空且不重复）。
## 直接修改 [member entries] 可以绕过校验，也可能让 [member focus_id] 悬空。
##


## 页面标识，默认 [code]&""[/code]。[br]
## 由构造参数设置，本类不校验它是否为空。[br]
## [method MenuContext.create_session] 会用它校验工厂返回的会话，[MenuStack] 也用它解析页面内动作。
var page_id: StringName = &""

## 按顺序保存的页面条目列表，默认空 [code]Array[MenuEntryState][/code]。[br]
## 顺序决定线性导航的遍历次序，也影响网格与空间导航在等距候选间的取舍。[br]
## 每个元素应为非空、[member MenuEntryState.id] 非空且不重复的条目对象。[br]
## 直接增加、删除或替换元素会绕过标识校验与焦点修复，应优先使用 [method replace_entries]、
## [method upsert_entry] 与 [method remove_entry]。
var entries: Array[MenuEntryState] = []

## 当前获得焦点的条目标识，默认 [code]&""[/code]。[br]
## 非空时应等于 [member entries] 中某个可聚焦条目的 [member MenuEntryState.id]，
## 空标识表示当前没有焦点，页面没有可聚焦条目时它保持为空。[br]
## 变更方法会尽量维持该约束，但直接改写 [member entries] 或条目标志后它可能失效，
## 可用 [method has_valid_focus] 检查。它只是标识，不是条目对象。
var focus_id: StringName = &""


## 创建页面状态并自动选择初始焦点。
##
## 先写入 [member page_id]，再以 [param p_entries] 调用 [method replace_entries]，
## [code]allow_disabled_focus[/code] 取默认的 [code]false[/code]。[br]
## 列表合法时会从第一个可聚焦条目开始选中焦点，列表为空或没有可聚焦条目时
## [member focus_id] 保持空标识。[br]
## 列表校验失败（含空条目、空标识或重复标识）时不会报错，而是清空 [member entries]
## 与 [member focus_id]，结果是一个空页面。[br]
## [param p_page_id] 页面标识，默认 [code]&""[/code]，不校验是否为空。[br]
## [param p_entries] 初始条目列表，默认空数组。数组内容会被复制到 [member entries]，
## 元素对象本身不复制，调用方之后改动传入数组不会影响本状态。
func _init(p_page_id: StringName = &"", p_entries: Array[MenuEntryState] = []) -> void:
	page_id = p_page_id
	if not replace_entries(p_entries):
		entries.clear()
		focus_id = &""


## 按标识查找条目对象，未找到时返回 [code]null[/code]。[br]
## 返回的是 [member entries] 中保存的原对象，不是副本。[br]
## [param entry_id] 要查找的条目标识，按 [member MenuEntryState.id] 精确匹配。
func find_entry(entry_id: StringName) -> MenuEntryState:
	for entry: MenuEntryState in entries:
		if entry.id == entry_id:
			return entry
	return null


## 判断条目按当前标志是否可以获得焦点。[br]
## 只检查条目自身，不要求它属于本状态的 [member entries]，也不检查其标识。[br]
## 当条目可见、[member MenuEntryState.can_focus] 为 [code]true[/code]，并且已启用或
## [param allow_disabled_focus] 为 [code]true[/code] 时返回 [code]true[/code]，
## 否则返回 [code]false[/code]。[br]
## [param entry] 要判断的条目对象，传 [code]null[/code] 返回 [code]false[/code]。[br]
## [param allow_disabled_focus] 是否允许禁用条目通过检查，默认 [code]false[/code]。
func can_focus_entry(entry: MenuEntryState, allow_disabled_focus: bool = false) -> bool:
	if entry == null:
		return false
	if not entry.is_visible or not entry.can_focus:
		return false
	return entry.is_enabled or allow_disabled_focus


## 判断当前焦点是否指向本状态中一个可以获得焦点的条目。[br]
## 只读，不修改 [member focus_id]。没有焦点或焦点指向不存在、不可聚焦的条目时返回
## [code]false[/code]。[br]
## [param allow_disabled_focus] 是否把禁用条目视为可聚焦，默认 [code]false[/code]。
## 通常传入 [member NavigationPolicy.can_focus_disabled] 保持与会话策略一致。
func has_valid_focus(allow_disabled_focus: bool = false) -> bool:
	return can_focus_entry(find_entry(focus_id), allow_disabled_focus)


## 将焦点直接设置到指定条目。[br]
## 只修改 [member focus_id]，不改变条目标志，也不发出通知。[br]
## 非空目标不存在或不可聚焦时返回 [code]false[/code] 且不修改焦点。[br]
## 成功时写入目标标识并返回 [code]true[/code]，设置相同标识也返回 [code]true[/code]。[br]
## [param entry_id] 目标条目标识。空标识表示清除焦点，直接返回 [code]true[/code]。[br]
## [param allow_disabled_focus] 非空目标为禁用条目时是否仍允许聚焦，默认 [code]false[/code]。
func set_focus(entry_id: StringName, allow_disabled_focus: bool = false) -> bool:
	if entry_id.is_empty():
		focus_id = &""
		return true
	var entry: MenuEntryState = find_entry(entry_id)
	if not can_focus_entry(entry, allow_disabled_focus):
		return false
	focus_id = entry_id
	return true


## 在当前焦点无效时，从锚点附近重新选择一个可聚焦条目。[br]
## 焦点已有效时直接返回，不做任何修改，也不发通知。[br]
## 否则先向列表末尾查找可聚焦条目，再从锚点前一个位置向列表开头回退查找，
## 全部找不到时把 [member focus_id] 设为空标识。[br]
## [param anchor_index] 起始下标，默认 [code]-1[/code]。为负数时改用当前焦点在
## [member entries] 中的下标，找不到时从列表开头正向查找。
## 大于等于列表长度时按最后一个下标处理。[br]
## [param allow_disabled_focus] 是否允许禁用条目成为焦点，默认 [code]false[/code]。
func ensure_valid_focus(anchor_index: int = -1, allow_disabled_focus: bool = false) -> void:
	if has_valid_focus(allow_disabled_focus):
		return
	var start_index: int = anchor_index
	if start_index < 0:
		start_index = _find_index(focus_id)
	if start_index >= entries.size():
		start_index = entries.size() - 1
	if start_index >= 0:
		for index: int in range(start_index, entries.size()):
			if can_focus_entry(entries[index], allow_disabled_focus):
				focus_id = entries[index].id
				return
		for index: int in range(start_index - 1, -1, -1):
			if can_focus_entry(entries[index], allow_disabled_focus):
				focus_id = entries[index].id
				return
	else:
		for entry: MenuEntryState in entries:
			if can_focus_entry(entry, allow_disabled_focus):
				focus_id = entry.id
				return
	focus_id = &""


## 整体替换条目列表，并在校验通过后修复焦点。[br]
## 先校验新列表：[param new_entries] 中不能有 [code]null[/code]、标识为空或标识重复的条目。
## 任一不合法时返回 [code]false[/code] 且不修改 [member entries] 与 [member focus_id]。[br]
## 校验通过后把数组内容复制到 [member entries]（条目对象本身不复制），并保留原焦点标识。
## 原焦点仍有效则不变，否则以原焦点在旧列表中的位置为锚点调用 [method ensure_valid_focus]
## 重选焦点，没有合格条目时焦点为空。[br]
## [param new_entries] 新条目列表，可为空数组。替换成功不代表其中一定有可聚焦条目。[br]
## [param allow_disabled_focus] 是否允许禁用条目成为焦点，默认 [code]false[/code]。[br]
## 成功返回 [code]true[/code]。本方法不发出通知。
func replace_entries(
	new_entries: Array[MenuEntryState],
	allow_disabled_focus: bool = false,
) -> bool:
	var seen: Dictionary[StringName, bool] = {}
	for entry: MenuEntryState in new_entries:
		if entry == null or entry.id.is_empty() or seen.has(entry.id):
			return false
		seen[entry.id] = true
	var previous_focus_id: StringName = focus_id
	var previous_index: int = _find_index(previous_focus_id)
	entries.assign(new_entries)
	focus_id = previous_focus_id
	ensure_valid_focus(previous_index, allow_disabled_focus)
	return true


## 新增条目，或按标识原位替换已有条目。[br]
## 已存在的标识保留原位置和原有顺序，新标识追加到列表末尾。[br]
## 条目为 [code]null[/code] 或标识为空时返回 [code]false[/code] 且不修改状态。
## 写入后以原焦点位置为锚点调用 [method ensure_valid_focus] 修复焦点。[br]
## 本方法不发出通知，也不复制条目对象。[br]
## [param entry] 要写入的条目对象，按 [member MenuEntryState.id] 匹配已有条目。[br]
## [param allow_disabled_focus] 是否允许禁用条目成为焦点，默认 [code]false[/code]。[br]
## 成功写入并修复焦点后返回 [code]true[/code]。
func upsert_entry(entry: MenuEntryState, allow_disabled_focus: bool = false) -> bool:
	if entry == null or entry.id.is_empty():
		return false
	var previous_index: int = _find_index(focus_id)
	var existing_index: int = _find_index(entry.id)
	if existing_index >= 0:
		entries[existing_index] = entry
	else:
		entries.append(entry)
	ensure_valid_focus(previous_index, allow_disabled_focus)
	return true


## 按标识移除条目，并在需要时重新选择焦点。[br]
## 条目不存在时返回 [code]false[/code] 且不修改状态。[br]
## 存在时移除该条目，并以原焦点位置为锚点调用 [method ensure_valid_focus] 修复焦点，
## 返回 [code]true[/code]。移除后列表为空时焦点会变为空标识。本方法不发出通知。[br]
## [param entry_id] 要移除的条目标识，按 [member MenuEntryState.id] 精确匹配。[br]
## [param allow_disabled_focus] 是否允许禁用条目成为焦点，默认 [code]false[/code]。
func remove_entry(entry_id: StringName, allow_disabled_focus: bool = false) -> bool:
	var target_index: int = _find_index(entry_id)
	if target_index < 0:
		return false
	var previous_index: int = _find_index(focus_id)
	entries.remove_at(target_index)
	ensure_valid_focus(previous_index, allow_disabled_focus)
	return true


## 返回全部条目标识的副本。[br]
## 数组按 [member entries] 的当前顺序排列，长度与条目数一致。[br]
## 修改返回的数组不会影响本状态，条目对象本身也不被复制。
func get_entry_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry: MenuEntryState in entries:
		ids.append(entry.id)
	return ids


## 返回当前焦点对应的条目对象，没有焦点时返回 [code]null[/code]。[br]
## 焦点为空或 [member focus_id] 找不到对应条目时也返回 [code]null[/code]。[br]
## 返回值是 [member entries] 中保存的原对象，不是副本，本方法不校验它当前是否可聚焦。
func get_focused_entry() -> MenuEntryState:
	return find_entry(focus_id)


## 按标识查找条目在本状态中的下标。[br]
## 只读线性扫描，存在重复标识时返回第一个匹配项。[br]
## [param entry_id] 要查找的条目标识，与 [member MenuEntryState.id] 精确比较。[br]
## 找到时返回从 [code]0[/code] 开始的下标，找不到时返回 [code]-1[/code]。
func _find_index(entry_id: StringName) -> int:
	for index: int in range(entries.size()):
		if entries[index].id == entry_id:
			return index
	return -1
