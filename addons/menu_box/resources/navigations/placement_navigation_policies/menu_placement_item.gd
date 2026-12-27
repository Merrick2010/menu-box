@tool
@icon("res://addons/menu_box/icons/menu_entry_state.svg")
class_name MenuPlacementItem
extends Resource


##
## 自由布局中的一个具名摆放项。
##
## [member entry_id] 对应菜单条目，也就是控件的 [code]get_entry_id()[/code] 返回值。[br]
## 摆放坐标只决定控件在哪里，不改变条目在页面中的声明顺序。[br]
## 大小上限与标记覆盖可以单独设置，也可以留空沿用 [MenuSkin] 的全局配置。
##


@export_group("Placement")
## 要摆放的条目标识，必须与页面中的 [member MenuEntryState.id] 相同。
@export var entry_id: StringName = &""

## 自由像素模式下的左上角，相对 [MenuPlacementLayout] 的内容原点。
@export var position: Vector2 = Vector2.ZERO

## 稀疏整数网格模式下的格坐标，右为横轴正方向，下为纵轴正方向。[br]
## 允许跳到任意空位。[br]
## 负坐标会整体平移到非负的内容区域。
@export var grid_position: Vector2i = Vector2i.ZERO

## 可选的首选尺寸，两个分量都为零时自动决定。[br]
## 自由像素模式按轴使用设置值，未设置的轴取控件自然尺寸。[br]
## 网格模式未设置的轴取 [member MenuPlacementLayout.cell_size]。
@export var size: Vector2 = Vector2.ZERO

@export_group("Size Limits")
## 为 true 时本项使用自己的最小、最大尺寸，不再读取皮肤的限制。
@export var override_size_limits: bool = false

## 本项的最小尺寸，为零的分量表示不额外限制下限。
@export var minimum_size: Vector2 = Vector2.ZERO

## 本项的最大尺寸，为零的分量表示没有上限。
@export var maximum_size: Vector2 = Vector2.ZERO

@export_group("Focus Marker")
## 为 true 时本项使用自己的固定焦点标记矩形，覆盖皮肤设置。
@export var override_focus_marker: bool = false

## 固定焦点标记矩形，左上角相对所在控件左上角。[br]
## 宽高都大于零时启用，零尺寸表示不固定标记区域。
@export var focus_marker_rect: Rect2 = Rect2()
