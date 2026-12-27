@tool
@icon("res://addons/menu_box/icons/menu_entry_style.svg")
class_name MenuEntryStyle
extends Resource


##
## 条目视图的外观参数资源。
##
## 内置与自定义视图均可使用这些参数。未匹配到皮肤时，内置通用视图保留中性灰后备外观，字段零值不额外限制或绘制。尺寸、间距、字体、颜色、各状态样式与反馈音均可通过资源配置。
##


@export_group("Size Limits")
## 条目视图的最小尺寸，两个分量均为零时不额外限制。
@export var minimum_size: Vector2 = Vector2.ZERO

## 是否由本样式单独决定控件的尺寸上下限。[br]
## 为 [code]false[/code] 时，正数分量覆盖 [MenuSkin] 的全局限制，零分量继承全局。[br]
## 为 [code]true[/code] 时直接使用 [member control_min_size] 与 [member control_max_size]，
## 零分量表示该轴不限制，可以屏蔽全局上限。
@export var override_control_size_limits: bool = false

## 本样式希望的控件最小宽高，零分量表示不额外设置下限。
@export var control_min_size: Vector2 = Vector2.ZERO

## 本样式希望的控件最大宽高，零分量表示该轴没有上限。
@export var control_max_size: Vector2 = Vector2.ZERO

@export_group("Layout")
## 固定的焦点标记矩形，左上角相对控件左上角。[br]
## 宽高都大于零时，文字、[member focus_icon] 或自定义标记只在该矩形内居中显示，超出部分裁剪。[br]
## [br]
## 零尺寸保留原有行内标记布局。字体使用 [member marker_font] 与 [member marker_font_size]。
@export var focus_marker_rect: Rect2 = Rect2()

## 面板内容与左边的间距。
@export var padding_left: int = 0

## 面板内容与右边的间距。
@export var padding_right: int = 0

## 面板内容与上边的间距。
@export var padding_top: int = 0

## 面板内容与下边的间距。
@export var padding_bottom: int = 0

## 焦点标记、标题和值之间的间距。
@export var content_separation: int = 0

## 是否绘制条目面板。[br]
## 为 [code]false[/code] 时三种状态都使用透明空样式，只显示文字和焦点标记。
@export var show_panel: bool = false

## 是否显示右侧值文本。[br]
## 为 [code]false[/code] 时即使条目带有值文本也保留标题布局，不显示值标签。
@export var show_value: bool = false

@export_group("Focus Marker")
## 聚焦时显示的左侧标记。[br]
## 设为空字符串时不创建标记占位，标题从内容区左侧开始。
@export var focus_marker: String = ""

## 聚焦时替代文字标记的图标纹理。[br]
## 可传入单张图片或 [AtlasTexture]。[br]
## 设置后忽略 [member focus_marker] 的文字，
## 未聚焦时仍保留占位，避免标题跳动。
@export var focus_icon: Texture2D = null

## 聚焦时使用的自定义标记场景。[br]
## 优先级从低到高为文字、贴图、单个节点、场景与已有子树。场景在条目首次选中时创建，之后复用。[br]
## 视图销毁时随视图释放。失焦只隐藏，不重置位置或动画。场景根可以是普通节点、控制节点或容器。
@export var focus_marker_scene: PackedScene = null

## 标记位于标题左侧时，与标题可见范围之间允许的最大距离（像素）。[br]
## [code]0[/code] 表示不限制。超限时只向右推近，不改变标记与标题的原始相对位置。
@export var marker_max_distance_left: float = 0.0

## 标记位于标题右侧时，与标题可见范围之间允许的最大距离（像素）。[br]
## [code]0[/code] 表示不限制。超限时只向左推近，不改变标记与标题的原始相对位置。
@export var marker_max_distance_right: float = 0.0

## 聚焦图标在条目中的显示尺寸。[br]
## 图标保持比例居中显示，不改变纹理资源本身。
@export var focus_icon_size: Vector2 = Vector2.ZERO

## 聚焦标记的最小宽度。[br]
## 未聚焦时用空白占位，避免焦点变化引起标题横向跳动。
@export var marker_min_width: float = 0.0

@export_group("Text Alignment")
## 标题的水平对齐方式。
@export var name_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT

## 值文本的水平对齐方式。
@export var value_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT

@export_group("Fonts")
## 标题字体。[br]
## 设为 null 时移除字体覆盖，并使用标签继承的主题字体。
@export var name_font: Font = null

## 值文本字体。[br]
## 设为 null 时移除字体覆盖，并使用标签继承的主题字体。
@export var value_font: Font = null

## 焦点标记字体。[br]
## 设为 null 时移除字体覆盖，并使用标签继承的主题字体。
@export var marker_font: Font = null

## 标题字号。为 [code]0[/code] 时移除字号覆盖，继承外层主题字号。
@export var name_font_size: int = 0

## 值文本字号。为 [code]0[/code] 时移除字号覆盖，继承外层主题字号。
@export var value_font_size: int = 0

## 焦点标记字号。为 [code]0[/code] 时移除字号覆盖，继承外层主题字号。
@export var marker_font_size: int = 0

@export_group("Colors")
## 普通可用条目的标题颜色。
@export var name_color: Color = Color.BLACK

## 聚焦可用条目的标题颜色。
@export var name_focused_color: Color = Color.BLACK

## 禁用条目的标题颜色。
@export var name_disabled_color: Color = Color.BLACK

## 普通可用条目的值文本颜色。
@export var value_color: Color = Color.BLACK

## 聚焦可用条目的值文本颜色。
@export var value_focused_color: Color = Color.BLACK

## 禁用条目的值文本颜色。
@export var value_disabled_color: Color = Color.BLACK

## 启用条目的焦点标记颜色。
@export var marker_color: Color = Color.BLACK

## 禁用条目的焦点标记颜色。
@export var marker_disabled_color: Color = Color.BLACK

@export_group("Surfaces")
## 普通可用条目使用的面板样式。[br]
## 设为 null 时沿用视图内置的普通可用面板。
@export var normal_panel: StyleBox = null

## 聚焦条目使用的面板样式。[br]
## 设为 null 时沿用视图内置的聚焦面板。
@export var focused_panel: StyleBox = null

## 未聚焦且禁用条目使用的面板样式。[br]
## 设为 null 时沿用视图内置的禁用面板。
@export var disabled_panel: StyleBox = null

@export_group("Feedback")
## 条目操作提示音。[br]
## 设为 null 时不播放声音，可分配自建的 [MenuSound] 资源。
@export var sound: MenuSound = null

@export_group("Disabled Appearance")
## 条目禁用时叠加到子场景控件上的乘法颜色。[br]
## 默认纯白表示不变色。可设为低饱和度的灰色并降低透明度，得到通用的禁用外观。
@export var disabled_modulate: Color = Color.WHITE
