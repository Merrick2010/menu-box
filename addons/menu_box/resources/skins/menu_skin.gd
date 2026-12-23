@tool
@icon("res://addons/menu_box/icons/menu_skin.svg")
class_name MenuSkin
extends Resource


##
## 菜单外观配置资源。
##
## 由 [MenuPresenter] 按条目标识、业务类型和默认样式的顺序匹配 [MenuEntryStyle]。[br]
## 默认样式为空时使用 [MenuEntryViewDefault] 的中性默认外观。
##


## 没有更具体匹配时使用的样式，默认 null 表示保留内置默认外观。
@export var default_style: MenuEntryStyle = null

## 按 [member MenuEntryState.kind] 索引的样式覆盖，默认空字典。
@export var kind_styles: Dictionary[StringName, MenuEntryStyle] = {}

## 按 [member MenuEntryState.id] 索引的样式覆盖，默认空字典。[br]
## 同一标识同时命中本字典和 [member kind_styles] 时本字典优先。
@export var id_styles: Dictionary[StringName, MenuEntryStyle] = {}


## 返回 [param p_entry] 最终应使用的样式。[br]
## 查找顺序是 [member id_styles]、[member kind_styles]、[member default_style]。
## [param p_entry] 为 null 时直接返回默认样式。[br]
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
