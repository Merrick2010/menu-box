@tool
@icon("res://addons/menu_box/icons/menu_box.svg")
class_name MenuPlacementLayout
extends Container


##
## 按条目标识摆放控件的自由布局容器。
##
## 每个具名 [MenuPlacementItem] 独立描述位置与可选的尺寸覆盖，节点顺序与显示顺序分离。[br]
## 支持像素坐标和带格宽高、间距的稀疏整数网格。[br]
## 未登记的装饰子节点保持原有布局。[br]
## 可承载普通 [Button]、[TextureRect]、自定义 [Control] 或菜单视图，不要求控件实现菜单脚本。[br]
## 本容器只摆放并约束尺寸，焦点、确认和键盘方向解析仍由菜单运行时负责。[br]
##


## 坐标的解释方式。
enum PlacementMode {
	FREE_PIXELS, ## 每项按 [member MenuPlacementItem.position] 自由摆放。
	SPARSE_GRID, ## 每项按 [member MenuPlacementItem.grid_position] 占用任意整数格。
}


@export_group("Placement")
## 当前坐标模式，切换后立即重新摆放全部已登记项。
@export var placement_mode: PlacementMode = PlacementMode.FREE_PIXELS:
	set(p_value):
		if placement_mode == p_value:
			return
		placement_mode = p_value
		_notify_layout_changed()

## 容器左上角预留的像素内边距，两个分量都不得为负。
@export var content_padding: Vector2 = Vector2.ZERO:
	set(p_value):
		content_padding = Vector2(maxf(p_value.x, 0.0), maxf(p_value.y, 0.0))
		_notify_layout_changed()

@export_group("Grid")
## 网格模式的格宽高。[br]
## 非正分量在计算时按 0 处理。
@export var cell_size: Vector2 = Vector2(220.0, 64.0):
	set(p_value):
		cell_size = p_value
		_notify_layout_changed()

## 相邻网格之间的间距，非正分量在计算时按 0 处理。
@export var cell_gap: Vector2 = Vector2(16.0, 16.0):
	set(p_value):
		cell_gap = p_value
		_notify_layout_changed()

@export_group("Items")
## 全部具名摆放项。[br]
## 相同标识重复时只有第一项生效。[br]
## 可以附加子资源，也可以在运行时用 [method configure_item] 创建或修改。
@export var items: Array[MenuPlacementItem] = []:
	set(p_value):
		items = p_value
		_notify_layout_changed()


## 尺寸限制生效后将重新排序，令自然高度或宽度也能跟随新的下限。
func _ready() -> void:
	set_process(false)


## 返回 [param p_entry_id] 的第一个具名摆放项。[br]
## 没有登记时返回 null，不修改任何状态。
func get_placement_for(p_entry_id: StringName) -> MenuPlacementItem:
	if p_entry_id.is_empty():
		return null
	for item: MenuPlacementItem in items:
		if item != null and item.entry_id == p_entry_id:
			return item
	return null


## 创建或更新一个自由像素摆放项并重新布局。[br]
## [param p_size] 两个分量都为零时保留该轴自动决定，[param p_position] 是相对内容原点的位置。[br]
## 已存在时只改位置和首选尺寸，不清除尺寸与标记覆盖。
func configure_item(
	p_entry_id: StringName,
	p_position: Vector2,
	p_size: Vector2 = Vector2.ZERO,
) -> MenuPlacementItem:
	var item: MenuPlacementItem = get_placement_for(p_entry_id)
	if item == null:
		item = MenuPlacementItem.new()
		item.entry_id = p_entry_id
		items.append(item)
	item.position = p_position
	item.size = p_size
	_notify_layout_changed()
	return item


## 在稀疏整数网格中放置或移动一个条目的格子，[param p_size] 为零时沿用格大小。[br]
## 返回被更新的摆放项，不创建菜单条目。
func place_in_grid(
	p_entry_id: StringName,
	p_grid_position: Vector2i,
	p_size: Vector2 = Vector2.ZERO,
) -> MenuPlacementItem:
	var item: MenuPlacementItem = get_placement_for(p_entry_id)
	if item == null:
		item = MenuPlacementItem.new()
		item.entry_id = p_entry_id
		items.append(item)
	item.grid_position = p_grid_position
	item.size = p_size
	_notify_layout_changed()
	return item


## 立即把已登记位置和刚改过的外观覆盖应用到控件，再等待容器正常排序。[br]
## 键控或鼠标改动坐标后调用即可。[br]
## 不修改焦点或会话数据。
func refresh_placement() -> void:
	_notify_layout_changed()


## 返回 [param p_entry_id] 当前所在控件的本地矩形。[br]
## 尚未布置、不可见或找不到标识时返回空矩形。[br]
## 不参与导航或状态写入。
func get_item_rect(p_entry_id: StringName) -> Rect2:
	var control: Control = _find_control(p_entry_id)
	if control == null or not is_instance_valid(control):
		return Rect2()
	return control.get_rect()


## 返回全部实际参与摆放的控件，顺序为场景树子节点顺序。[br]
## 没有标识的装饰节点和已隐藏但已登记的控件也在结果中。
func get_placed_controls() -> Array[Control]:
	var result: Array[Control] = []
	for item: MenuPlacementItem in items:
		if item == null:
			continue
		var control: Control = _find_control(item.entry_id)
		if control != null and not result.has(control):
			result.append(control)
	return result


## 写入全部有效项、应用本地覆盖并返回整个摆放内容的包围尺寸。
## 无有效摆放时返回零，不创建或删除任何子节点。
func _get_minimum_size() -> Vector2:
	var bounds: Rect2 = _compute_bounds()
	if bounds.size == Vector2.ZERO:
		return Vector2.ZERO
	return Vector2(ceilf(bounds.position.x + bounds.size.x), ceilf(bounds.position.y + bounds.size.y))


## 引擎请求排序时只摆放在 [member items] 登记过的控件。[br]
## 每项先应用局部覆盖，再按自然尺寸、最小值和最大值解析矩形，最后写入位置和尺寸。[br]
## 不修改菜单条目、当前焦点或子节点顺序。
func _notification(p_what: int) -> void:
	if p_what != NOTIFICATION_SORT_CHILDREN:
		return
	var grid_anchor: Vector2i = _grid_anchor()
	for item: MenuPlacementItem in items:
		if item == null or item.entry_id.is_empty():
			continue
		var control: Control = _find_control(item.entry_id)
		if control == null or not is_instance_valid(control):
			continue
		_apply_focus_marker_override(item, control)
		var resolved_rect: Rect2 = _resolve_item_rect(item, control, grid_anchor)
		fit_child_in_rect(control, resolved_rect)


## 取得摆放原点：网格模式会把最小负格坐标平移到内边距。
func _grid_anchor() -> Vector2i:
	var minimum_cell: Vector2i = Vector2i.ZERO
	var found: bool = false
	for item: MenuPlacementItem in items:
		if item == null or item.entry_id.is_empty() or _find_control(item.entry_id) == null:
			continue
		if not found:
			minimum_cell = item.grid_position
			found = true
		else:
			minimum_cell = Vector2i(
				mini(minimum_cell.x, item.grid_position.x),
				mini(minimum_cell.y, item.grid_position.y),
			)
	return minimum_cell


## 计算一个条目的最终本地矩形，所有值都取整到整像素避免累积亚像素。
func _resolve_item_rect(
	item: MenuPlacementItem, control: Control, p_grid_anchor: Vector2i
) -> Rect2:
	var origin: Vector2 = Vector2(
		roundf(content_padding.x),
		roundf(content_padding.y),
	)
	var preferred: Vector2 = Vector2.ZERO
	if placement_mode == PlacementMode.SPARSE_GRID:
		var cell_step: Vector2 = Vector2(
			maxf(cell_size.x, 0.0) + maxf(cell_gap.x, 0.0),
			maxf(cell_size.y, 0.0) + maxf(cell_gap.y, 0.0),
		)
		origin += Vector2(item.grid_position - p_grid_anchor) * cell_step
		var cell: Vector2 = Vector2(maxf(cell_size.x, 0.0), maxf(cell_size.y, 0.0))
		preferred = Vector2(
			item.size.x if item.size.x > 0.0 else cell.x,
			item.size.y if item.size.y > 0.0 else cell.y,
		)
	else:
		origin += item.position
		var natural: Vector2 = _natural_size(control)
		preferred = Vector2(
			item.size.x if item.size.x > 0.0 else natural.x,
			item.size.y if item.size.y > 0.0 else natural.y,
		)
	var limits: Vector4 = _size_limits(item, control)
	var resolved: Vector2 = _clamp_size(preferred, limits)
	return Rect2(Vector2(roundf(origin.x), roundf(origin.y)), resolved)


## 返回最小、最大四个分量，零表示该侧不限制。
func _size_limits(item: MenuPlacementItem, control: Control) -> Vector4:
	if item.override_size_limits:
		return Vector4(item.minimum_size.x, item.minimum_size.y, item.maximum_size.x, item.maximum_size.y)
	if control.has_method(&"get_control_size_minimum") \
			and control.has_method(&"get_control_size_maximum"):
		var minimum: Vector2 = control.call(&"get_control_size_minimum")
		var maximum: Vector2 = control.call(&"get_control_size_maximum")
		return Vector4(minimum.x, minimum.y, maximum.x, maximum.y)
	return Vector4.ZERO


## 按轴夹取到正的最小值和正值最大值。[br]
## 相冲突时上限优先。
func _clamp_size(p_size: Vector2, p_limits: Vector4) -> Vector2:
	var result: Vector2 = p_size
	var lower: Vector2 = Vector2(maxf(p_limits.x, 0.0), maxf(p_limits.y, 0.0))
	var upper: Vector2 = Vector2(maxf(p_limits.z, 0.0), maxf(p_limits.w, 0.0))
	for axis: int in range(2):
		if upper[axis] > 0.0:
			var effective_lower: float = minf(lower[axis], upper[axis]) if lower[axis] > 0.0 else 0.0
			result[axis] = clampf(result[axis], effective_lower, upper[axis])
		elif lower[axis] > 0.0:
			result[axis] = maxf(result[axis], lower[axis])
		result[axis] = maxf(result[axis], 0.0)
	return result


## 返回控件在不设置位置时的自然尺寸。[br]
## 适配器可提供专用自然尺寸。
func _natural_size(p_control: Control) -> Vector2:
	if p_control.has_method(&"get_natural_size"):
		var supplied: Variant = p_control.call(&"get_natural_size")
		if supplied is Vector2:
			return supplied
	return p_control.get_combined_minimum_size()


## 根据全部有效项和当前尺寸计算包围盒，不写入子节点。
func _compute_bounds() -> Rect2:
	var anchor: Vector2i = _grid_anchor()
	var found: bool = false
	var result: Rect2 = Rect2()
	for item: MenuPlacementItem in items:
		if item == null or item.entry_id.is_empty():
			continue
		var control: Control = _find_control(item.entry_id)
		if control == null or not is_instance_valid(control):
			continue
		_apply_focus_marker_override(item, control)
		var rect: Rect2 = _resolve_item_rect(item, control, anchor)
		if not found:
			result = rect
			found = true
		else:
			result = result.merge(rect)
	if not found:
		return Rect2()
	return Rect2(Vector2.ZERO, result.end)


## 从直接子节点按条目的 get_entry_id 查找受管控件。
func _find_control(p_entry_id: StringName) -> Control:
	if p_entry_id.is_empty():
		return null
	for child: Node in get_children():
		if not (child is Control):
			continue
		var control: Control = child as Control
		if control.has_method(&"get_entry_id") \
				and StringName(str(control.call(&"get_entry_id"))) == p_entry_id:
			return control
	return null


## 把摆放项的固定标记覆盖交给支持该协议的控件。[br]
## 未覆盖时使用控件自己的皮肤设置。
func _apply_focus_marker_override(item: MenuPlacementItem, control: Control) -> void:
	if item.override_focus_marker and control.has_method(&"apply_focus_marker_override"):
		control.call(&"apply_focus_marker_override", true, item.focus_marker_rect)
	elif control.has_method(&"clear_focus_marker_override"):
		control.call(&"clear_focus_marker_override")


## 属性或摆放项变化后请求重新排序。[br]
## 工具模式下也重绘检查器视图。
func _notify_layout_changed() -> void:
	if is_inside_tree():
		queue_sort()
	update_minimum_size()
	queue_redraw()
