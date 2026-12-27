@tool
@icon("res://addons/menu_box/icons/menu_skin.svg")
class_name MenuSkin
extends Resource


##
## 菜单外观配置资源。
##
## 由 [MenuPresenter] 按条目标识、业务类型和通用样式的顺序匹配 [MenuEntryStyle]。[br]
## 通用样式为空时使用 [MenuEntryViewDefault] 的中性内置外观。
##


@export_group("Styles")
## 没有更具体匹配时使用的样式。
@export var default_style: MenuEntryStyle = null

## 按 [member MenuEntryState.kind] 索引的样式覆盖。
@export var kind_styles: Dictionary[StringName, MenuEntryStyle] = {}

## 按 [member MenuEntryState.id] 索引的样式覆盖。[br]
## 同一标识同时命中本字典和 [member kind_styles] 时本字典优先。
@export var id_styles: Dictionary[StringName, MenuEntryStyle] = {}

@export_group("Size Limits")
## 整个皮肤默认使用的控件最小宽高，零分量表示不额外设置下限。[br]
## 条目的样式或 [MenuPlacementItem] 可以按轴覆盖它。[br]
## 设为零可取消该轴限制。
@export var control_min_size: Vector2 = Vector2.ZERO

## 整个皮肤默认使用的控件最大宽高，零分量表示该轴没有上限。
@export var control_max_size: Vector2 = Vector2.ZERO


## 返回 [param p_entry] 最终应使用的样式。[br]
## 查找顺序是 [member id_styles]、[member kind_styles]、[member default_style]。
## [param p_entry] 为 null 时直接返回通用样式。[br]
## 所有匹配都为空时返回 null。
func get_style_for(p_entry: MenuEntryState) -> MenuEntryStyle:
	if p_entry == null:
		return default_style
	var by_id: MenuEntryStyle = id_styles.get(p_entry.id, null) as MenuEntryStyle
	if by_id != null:
		return by_id
	var by_kind: MenuEntryStyle = kind_styles.get(p_entry.kind, null) as MenuEntryStyle
	if by_kind != null:
		return by_kind
	return default_style
