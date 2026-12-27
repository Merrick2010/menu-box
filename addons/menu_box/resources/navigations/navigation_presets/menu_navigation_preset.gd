@tool
@icon("res://addons/menu_box/icons/navigation_policy.svg")
class_name MenuNavigationPreset
extends Resource


##
## 可直接赋给 [MenuPage] 的菜单导航预设。
##
## 用可读的模式和少量常用选项生成内置导航策略，无需在脚本中选择具体策略类。[br]
## [method create_policy] 每次返回独立实例，修改会话的策略不会回写资源。[br]
## 需要调校锥角、对齐容差等高级参数时，仍可直接创建对应策略或使用
## [member MenuPage.navigation_policy]。
##


## 可直接选择的导航方式。
enum Mode {
	AUTO, ## 自动跟随控件的实际布局，支持横排、竖排、网格和任意位置。
	LINEAR, ## 只沿一个方向逐项移动，适合单行或单列列表。
	GRID, ## 按控件的真实布局或逻辑坐标寻找同行、同列的邻居，不自动摆放控件。
	SPATIAL, ## 按方向夹角自由寻找最近控件，适合任意位置摆放。
	PAGED, ## 到达页边界才整页切换，页内逐项移动。
	SCROLLING, ## 焦点到中间位置后逐行或逐列滚动，首尾贴边。
	COORDINATE, ## 按实际显示矩形中心的方向锥选择最近控件，适合任意坐标摆放。
}


@export_group("Mode")
## 导航方式。默认自动适配已有控件布局。[br]
## 修改后仅影响之后由 [method create_policy] 新建的策略。
@export var mode: Mode = Mode.AUTO

@export_group("Paging")
## 分页或滚动窗口一屏显示的条目总数。[br]
## 仅用于 [constant Mode.PAGED] 和 [constant Mode.SCROLLING] 的一维模式，至少为 1。[br]
## 启用二维显示区后，窗口大小由 [member viewport_rows] 与
## [member viewport_columns] 决定，本属性不再决定可见条目数。
@export_range(1, 99, 1, "or_greater") var page_size: int = 5

## 二维显示区的行数，从 1 数。0 表示使用一维窗口。[br]
## 必须与 [member viewport_columns] 同时大于 0 才启用二维分区或摄像机。[br]
## 任一项不为正时两项都按 0 处理，仅显示 [member page_size] 项的一维窗口。[br]
## 焦点越过分区边界时，PAGED 会整块切换，SCROLLING 会逐行或逐列滚动。
@export_range(0, 20, 1, "or_greater") var viewport_rows: int = 0

## 二维显示区的列数，从 1 数。0 表示使用一维窗口。[br]
## 与 [member viewport_rows] 的取值规则相同。例如两行三列填
## [code]viewport_rows = 2[/code]、[code]viewport_columns = 3[/code]。
@export_range(0, 20, 1, "or_greater") var viewport_columns: int = 0

@export_group("Edge Behavior")
## 单行或单列列表的方向，仅用于 [constant Mode.LINEAR]。[br]
## [constant LinearNavigationPolicy.LayoutAxis.HORIZONTAL] 使用左右键，
## [constant LinearNavigationPolicy.LayoutAxis.VERTICAL] 使用上下键。
@export var list_direction: LinearNavigationPolicy.LayoutAxis = (
	LinearNavigationPolicy.LayoutAxis.VERTICAL
)

## 到达列表或网格边缘后是否从另一端继续寻找。[br]
## 用于 [constant Mode.AUTO]、[constant Mode.LINEAR] 和 [constant Mode.GRID]。[br]
## 关闭后到边缘不再移动。PAGED、SCROLLING 使用自身的贴边规则，SPATIAL 不使用本项。
@export var wrap_navigation: bool = false

## 是否允许将禁用但可见、可聚焦的控件作为移动目标。[br]
## 禁用控件获得焦点后仍不能确认。本项对所有模式生效，默认关闭。
@export var can_focus_disabled: bool = false


## 按当前选项创建一份独立的导航策略。[br]
## 每次调用都返回新对象，可安全地交给各自的 [MenuSession] 使用。不修改状态或场景。[br]
## [b]返回：[/b]对应的内置 [NavigationPolicy] 实例。异常枚举值回退为自动布局。
func create_policy() -> NavigationPolicy:
	if mode == Mode.LINEAR:
		return _create_linear_policy()
	if mode == Mode.GRID:
		return _create_grid_policy()
	if mode == Mode.SPATIAL:
		return _create_spatial_policy()
	if mode == Mode.COORDINATE:
		return _create_coordinate_policy()
	if mode == Mode.PAGED:
		return _create_paged_policy()
	if mode == Mode.SCROLLING:
		return _create_scrolling_policy()
	return _create_layout_policy()


## 创建跟随实际布局的策略，同时应用回绕与禁用聚焦选项。[br]
## 返回新的 [LayoutNavigationPolicy]，不修改本资源。
func _create_layout_policy() -> LayoutNavigationPolicy:
	var policy: LayoutNavigationPolicy = LayoutNavigationPolicy.new()
	policy.wrap_navigation = wrap_navigation
	policy.can_focus_disabled = can_focus_disabled
	return policy


## 创建单行或单列列表策略，同时应用方向、回绕与禁用聚焦选项。[br]
## 返回新的 [LinearNavigationPolicy]，不修改本资源。
func _create_linear_policy() -> LinearNavigationPolicy:
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.layout_axis = list_direction
	policy.wrap_navigation = wrap_navigation
	policy.can_focus_disabled = can_focus_disabled
	return policy


## 创建按条目顺序排列的网格策略，同时应用回绕与禁用聚焦选项。[br]
## 返回新的 [GridNavigationPolicy]，不修改本资源。
func _create_grid_policy() -> GridNavigationPolicy:
	var policy: GridNavigationPolicy = GridNavigationPolicy.new()
	policy.wrap_navigation = wrap_navigation
	policy.can_focus_disabled = can_focus_disabled
	return policy


## 创建按位置自由寻找邻居的策略，同时应用禁用聚焦选项。[br]
## 返回新的 [SpatialNavigationPolicy]，不修改本资源。
func _create_spatial_policy() -> SpatialNavigationPolicy:
	var policy: SpatialNavigationPolicy = SpatialNavigationPolicy.new()
	policy.can_focus_disabled = can_focus_disabled
	return policy


## 创建按实际显示坐标寻找邻居的策略，同时应用禁用聚焦选项。[br]
## 返回新的 [CoordinateNavigationPolicy]，不修改本资源。
func _create_coordinate_policy() -> CoordinateNavigationPolicy:
	var policy: CoordinateNavigationPolicy = CoordinateNavigationPolicy.new()
	policy.can_focus_disabled = can_focus_disabled
	return policy


## 创建分页策略，复制分页大小、二维显示区与禁用聚焦选项。[br]
## 返回值已规范为非负显示区与至少 1 的页容量，不修改本资源。
func _create_paged_policy() -> PagedNavigationPolicy:
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	_apply_window_options(policy)
	return policy


## 创建居中滚动策略，复制分页大小、二维显示区与禁用聚焦选项。[br]
## 返回值已规范为非负显示区与至少 1 的页容量，不修改本资源。
func _create_scrolling_policy() -> ScrollingNavigationPolicy:
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	_apply_window_options(policy)
	return policy


## 把本资源的分页与显示区选项复制到现成策略。[br]
## 一维窗口只复制页容量。二维窗口只在行列同时为正时启用，不修改本资源。
func _apply_window_options(p_policy: WindowNavigationPolicy) -> void:
	p_policy.can_focus_disabled = can_focus_disabled
	p_policy.page_size = maxi(1, page_size)
	if viewport_rows <= 0 or viewport_columns <= 0:
		p_policy.viewport_rows = 0
		p_policy.viewport_columns = 0
		return
	p_policy.viewport_rows = viewport_rows
	p_policy.viewport_columns = viewport_columns
