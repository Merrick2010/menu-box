@tool
@icon("res://addons/menu_box/icons/menu_entry_style.svg")
class_name MenuEntryStyle
extends Resource


##
## 内置 [MenuEntryView] 的一组外观参数。
##
## 字段覆盖尺寸、间距、字体、文字颜色、面板样式与焦点标记。两种用法：[br]
## 1. 直接作为 [MenuSkin] 的默认或分类样式，由 [MenuPresenter] 应用到默认条目视图。[br]
## 2. 在自定义 [MenuEntryViewBase] 中通过 [method MenuEntryViewBase.get_skin_style]
##    读取，挑选需要的字段绘制自己的类。[br]
## 所有字段只影响显示，不改变条目值、焦点、可用性或动作结果。
##


## 条目视图的最小尺寸，默认 [code](420, 56)[/code]。
@export var minimum_size: Vector2 = Vector2(420.0, 56.0)

## 面板内容与左边框的内边距，默认 18。
@export var padding_left: int = 18

## 面板内容与右边框的内边距，默认 18。
@export var padding_right: int = 18

## 面板内容与上边框的内边距，默认 10。
@export var padding_top: int = 10

## 面板内容与下边框的内边距，默认 10。
@export var padding_bottom: int = 10

## 焦点标记、标题和值之间的间距，默认 12。
@export var content_separation: int = 12

## 是否绘制条目面板，默认 [code]true[/code]。[br]
## 为 [code]false[/code] 时三种状态都使用透明空样式，只显示文字和焦点标记。
@export var show_panel: bool = true

## 是否显示右侧值文本，默认 [code]true[/code]。[br]
## 为 [code]false[/code] 时即使条目带有值文本也保留标题布局，不显示值标签。
@export var show_value: bool = true

## 聚焦时显示的左侧标记，默认 [code]">"[/code]。[br]
## 设为空字符串时不创建标记占位，标题从内容区左侧开始。
@export var focus_marker: String = ">"

## 聚焦标记的最小宽度，默认 24 像素。[br]
## 未聚焦时用空白占位，避免焦点变化引起标题横向跳动。
@export var marker_min_width: float = 24.0

## 标题的水平对齐方式，默认左对齐。
@export var name_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT

## 值文本的水平对齐方式，默认右对齐。
@export var value_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT

## 标题字体；为 null 时使用 Control 继承的主题字体。
@export var name_font: Font = null

## 值文本字体；为 null 时使用 Control 继承的主题字体。
@export var value_font: Font = null

## 焦点标记字体；为 null 时使用 Control 继承的主题字体。
@export var marker_font: Font = null

## 标题字号，默认 28。
@export var name_font_size: int = 28

## 值文本字号，默认 24。
@export var value_font_size: int = 24

## 焦点标记字号，默认 26。
@export var marker_font_size: int = 26

## 普通可用条目的标题颜色。
@export var name_color: Color = Color(0.93, 0.95, 1.0)

## 聚焦可用条目的标题颜色。
@export var name_focused_color: Color = Color(1.0, 0.96, 0.8)

## 禁用条目的标题颜色。
@export var name_disabled_color: Color = Color(0.45, 0.48, 0.57)

## 普通可用条目的值文本颜色。
@export var value_color: Color = Color(0.72, 0.8, 1.0)

## 聚焦可用条目的值文本颜色。
@export var value_focused_color: Color = Color(1.0, 0.9, 0.62)

## 禁用条目的值文本颜色。
@export var value_disabled_color: Color = Color(0.4, 0.44, 0.55)

## 启用条目的焦点标记颜色。
@export var marker_color: Color = Color(1.0, 0.85, 0.35)

## 禁用条目的焦点标记颜色。
@export var marker_disabled_color: Color = Color(0.45, 0.48, 0.57)

## 普通可用条目使用的面板样式；为 null 时使用内置深色面板。
@export var normal_panel: StyleBox = null

## 聚焦条目使用的面板样式；为 null 时使用内置金色描边焦点面板。
@export var focused_panel: StyleBox = null

## 未聚焦且禁用条目使用的面板样式；为 null 时使用内置暗色禁用面板。
@export var disabled_panel: StyleBox = null
