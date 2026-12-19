@tool
@icon("res://addons/menu_box/icons/menu_entry_state.svg")
class_name MenuEntryState
extends RefCounted


##
## 菜单条目的运行时状态。
##
## 保存导航、确认与展示所需的条目数据，不持有视图节点。[br]
## 条目标识在页面内必须唯一，由 [MenuState] 校验。
##


## 条目的稳定标识。
var id: StringName = &""

## 条目的业务类型。
var kind: StringName = &"button"

## 条目当前是否允许确认。
var is_enabled: bool = true

## 条目当前是否可见。
var is_visible: bool = true

## 条目当前是否允许获得焦点。
var can_focus: bool = true

## 条目当前携带的值。
var value: Variant = null

## 条目在页面中的逻辑位置。
var position: Vector2 = Vector2.ZERO

## 条目附带的自定义数据。
var metadata: Dictionary[StringName, Variant] = {}


func _init(p_id: StringName = &"", p_kind: StringName = &"button", p_value: Variant = null) -> void:
	id = p_id
	kind = p_kind
	value = p_value
