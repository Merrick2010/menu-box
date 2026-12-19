@tool
@icon("res://addons/menu_box/icons/menu_skin.svg")
class_name MenuSkin
extends Resource


##
## 一份可复用的菜单外观配置，由 [MenuPresenter] 按条目选择样式。
##
## 外观分为默认、按业务类型和按条目标识三层，解析时依次采用条目标识样式、
## 同 kind 样式、默认样式。某个位置留空时继续向下一层查找。[br]
## [member default_style] 也为空时保留 [MenuEntryView] 原来的深色面板外观。
## 要制作“纯文本即选项”，可直接使用内置的
## [code]res://addons/menu_box/skins/plain_text.tres[/code]。[br]
## 皮肤只负责内置视图的数据化外观；需要完全不同布局或动画时，为条目指定
## [MenuEntry.view_scene] 并继承 [MenuEntryViewBase]。自定义类仍可读取
## [method MenuEntryViewBase.get_skin_style] 来决定使用哪些皮肤字段。
##


## 没有更具体匹配时使用的样式，默认 null 表示保留内置默认外观。
@export var default_style: MenuEntryStyle = null

## 按 [member MenuEntryState.kind] 索引的样式覆盖，默认空字典。
@export var kind_styles: Dictionary[StringName, MenuEntryStyle] = {}

## 按 [member MenuEntryState.id] 索引的样式覆盖，默认空字典。[br]
## 同一标识同时命中本字典和 [member kind_styles] 时本字典优先。
@export var id_styles: Dictionary[StringName, MenuEntryStyle] = {}


## 返回 [param p_entry] 最终应使用的样式。
##
## 查找顺序是 [member id_styles]、[member kind_styles]、[member default_style]。
## [param p_entry] 为 null 时直接返回默认样式；所有匹配都为空时返回 null。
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
