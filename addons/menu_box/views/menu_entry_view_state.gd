@tool
@icon("res://addons/menu_box/icons/menu_entry_view_state.svg")
class_name MenuEntryViewState
extends RefCounted


##
## 条目视图的只读显示快照。
##
## 每次绘制时准备，收集本次显示所需的字段与解析后的文本。
##


## 条目在页面内的稳定标识。
var entry_id: StringName = &""

## 条目的业务类型。
var kind: StringName = &""

## 已经解析好的标题文本。
var label: String = ""

## 已经解析好的值文本，空字符串表示不显示值。
var value_text: String = ""

## 条目当前的业务值。
var value: Variant = null

## 条目位置，供需要自绘图标或布局的视图读取。
var position: Vector2 = Vector2.ZERO

## 条目是否允许获得焦点。
var can_focus: bool = true

## 条目声明是否可见，与视图节点的 [member Control.visible] 一致。
var visible: bool = true

## 条目元数据的浅拷贝，包含 label、value_text 和自定义字段。
var metadata: Dictionary[StringName, Variant] = {}

## 本次绘制是否应显示焦点外观。
var focused: bool = false

## 本次绘制是否应显示为可用状态。
var enabled: bool = true

## 是否是展示器或编辑器使用的模拟数据，而不是活动会话中的真实条目。
var using_preview: bool = false


## 从真实条目状态创建快照，或创建一个供编辑器预览填写的空快照。[br]
## [param p_entry] 为真实条目状态时复制并解析显示字段。[br]
## 为 null 时各字段保持初始值。
## [param p_focused] 是创建快照时视图的本地焦点外观，不代表会话焦点。
func _init(p_entry: MenuEntryState = null, p_focused: bool = false) -> void:
	if p_entry == null:
		return
	entry_id = p_entry.id
	kind = p_entry.kind
	value = p_entry.value
	position = p_entry.position
	can_focus = p_entry.can_focus
	visible = p_entry.is_visible
	focused = p_focused
	enabled = p_entry.is_enabled
	if p_entry.metadata.has(&"label"):
		label = str(p_entry.metadata[&"label"])
	else:
		label = String(p_entry.id)
	if p_entry.metadata.has(&"value_text"):
		value_text = str(p_entry.metadata[&"value_text"])
	elif p_entry.value != null:
		value_text = str(p_entry.value)
	for key: StringName in p_entry.metadata:
		metadata[key] = p_entry.metadata[key]
