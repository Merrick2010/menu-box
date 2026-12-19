@tool
@icon("res://addons/menu_box/icons/menu_state.svg")
class_name MenuState
extends RefCounted


##
## 一个菜单页面的纯数据状态。
##
## 维护条目集合与当前焦点，不读取输入、不修改视图、不等待动画。[br]
## 所有变更方法都会在校验通过后同步修复焦点，
## 使其指向可聚焦条目，或指向空标识表示当前没有任何可聚焦条目。
##


## 页面标识。
var page_id: StringName = &""

## 页面中的条目列表。
var entries: Array[MenuEntryState] = []

## 当前获得焦点的条目标识。
var focus_id: StringName = &""


func _init(p_page_id: StringName = &"", p_entries: Array[MenuEntryState] = []) -> void:
	page_id = p_page_id
	if not replace_entries(p_entries):
		entries.clear()
		focus_id = &""


## 按标识查找条目，未找到时返回 null。
func find_entry(entry_id: StringName) -> MenuEntryState:
	for entry: MenuEntryState in entries:
		if entry.id == entry_id:
			return entry
	return null


## 判断指定条目在当前状态下是否可以获得焦点。[br]
## 隐藏、标记为不可聚焦或禁用的条目能否获得焦点由状态决定。[br]
## 当 [param allow_disabled_focus] 为 true 时，禁用的条目仍可获得焦点。
func can_focus_entry(entry: MenuEntryState, allow_disabled_focus: bool = false) -> bool:
	if entry == null:
		return false
	if not entry.is_visible or not entry.can_focus:
		return false
	return entry.is_enabled or allow_disabled_focus


## 判断当前焦点是否指向一个可以获得焦点的条目。
func has_valid_focus(allow_disabled_focus: bool = false) -> bool:
	return can_focus_entry(find_entry(focus_id), allow_disabled_focus)


## 将焦点设置到指定条目。[br]
## 传入空标识会清除焦点，否则目标必须存在且可以获得焦点。
func set_focus(entry_id: StringName, allow_disabled_focus: bool = false) -> bool:
	if entry_id.is_empty():
		focus_id = &""
		return true
	var entry: MenuEntryState = find_entry(entry_id)
	if not can_focus_entry(entry, allow_disabled_focus):
		return false
	focus_id = entry_id
	return true


## 当前焦点无效时，从指定锚点开始寻找最近的可聚焦条目。[br]
## 先向列表末尾查找，再向列表开头查找。[br]
## 锚点为负数时会使用原焦点所在位置，找不到时使用第一个可聚焦条目。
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


## 整体替换条目列表。[br]
## 遇到空条目、空标识或重复标识时不做修改并返回 false。[br]
## 替换后按标识保留有效焦点，否则从原焦点附近重新选择焦点。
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


## 新增条目或按标识替换已有条目。[br]
## 已有条目保持原顺序，新条目追加到末尾。[br]
## 条目无效时返回 false。[br]
## 替换后焦点无效时会自动修复。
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


## 按标识移除条目，条目不存在时返回 false。[br]
## 移除后焦点无效时会以原位置为起点重新选择焦点。
func remove_entry(entry_id: StringName, allow_disabled_focus: bool = false) -> bool:
	var target_index: int = _find_index(entry_id)
	if target_index < 0:
		return false
	var previous_index: int = _find_index(focus_id)
	entries.remove_at(target_index)
	ensure_valid_focus(previous_index, allow_disabled_focus)
	return true


## 返回全部条目标识的副本。
func get_entry_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry: MenuEntryState in entries:
		ids.append(entry.id)
	return ids


## 返回指向当前焦点条目的对象，没有焦点时返回 null。
func get_focused_entry() -> MenuEntryState:
	return find_entry(focus_id)


## 返回条目所在索引，不存在时返回 -1。
func _find_index(entry_id: StringName) -> int:
	for index: int in range(entries.size()):
		if entries[index].id == entry_id:
			return index
	return -1
