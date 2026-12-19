@tool
@icon("res://addons/menu_box/icons/menu_entry.svg")
class_name MenuEntry
extends Node


##
## 场景中的菜单条目声明节点。
##
## 保存可供编辑器配置的初始状态，由 [MenuPage] 转换为运行时 [MenuEntryState]。[br]
## 节点只描述初始模板，确认后的动态值与启禁用状态由活动 [MenuSession] 持有。
##


## 条目的稳定标识，在所属页面内必须唯一。
@export var entry_id: StringName = &""

## 条目的业务类型，展示器按它保留或替换对应视图。
@export var kind: StringName = &"button"

## 条目初始携带的值。
@export var value: Variant = null

## 条目标题文本。[br]
## 留空时视图回退为条目 id。
@export var label: String = ""

## 条目值的显示文本。[br]
## 留空时视图回退为字符串化的 value。
@export var value_text: String = ""

## 条目初始是否允许确认。
@export var is_enabled: bool = true

## 条目初始是否可见。
@export var is_visible: bool = true

## 条目初始是否允许获得焦点。
@export var can_focus: bool = true

## 条目在页面中的逻辑位置，供空间导航策略读取。
@export var position: Vector2 = Vector2.ZERO

## 附加到元数据的自定义键值。[br]
## 空键或空值会被忽略。
@export var extra: Dictionary[Variant, Variant] = {}


## 把节点声明转换为独立的条目运行时状态。
func to_state() -> MenuEntryState:
	var state: MenuEntryState = MenuEntryState.new(entry_id, kind, value)
	state.is_enabled = is_enabled
	state.is_visible = is_visible
	state.can_focus = can_focus
	state.position = position
	if not label.is_empty():
		state.metadata[&"label"] = label
	if not value_text.is_empty():
		state.metadata[&"value_text"] = value_text
	for key: Variant in extra:
		var metadata_key: StringName = StringName(str(key))
		if not metadata_key.is_empty() and extra[key] != null:
			state.metadata[metadata_key] = extra[key]
	return state
