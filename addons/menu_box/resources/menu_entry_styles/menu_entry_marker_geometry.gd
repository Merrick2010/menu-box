@tool
extends RefCounted


##
## 自定义焦点标记的只读几何工具。
##
## 从节点树收集 [CanvasItem] 的实际视觉范围，不创建或销毁节点，不修改动画、[br]
## 字体或材质。结果以指定的参照 [CanvasItem] 为坐标系，供默认视图和普通控件[br]
## 适配器共用。普通 [Node2D] 的任意自绘内容没有统一边界。请使用 [Sprite2D]、[br]
## [AnimatedSprite2D]、[Control] 或由这些节点组成的子树。
##


## 返回 [param p_root] 及其可见内容在 [param p_relative_to] 局部坐标中的边界。[br]
## [param p_root] 可为普通 [Node]、[CanvasItem] 或整棵子树根。[br]
## 无法测量的内容或无面积结果返回空 [Rect2]。不修改任何节点。
static func visual_bounds(p_root: Node, p_relative_to: CanvasItem) -> Rect2:
	if p_root == null or not is_instance_valid(p_root) or p_relative_to == null:
		return Rect2()
	if not p_root.is_inside_tree() or not p_relative_to.is_inside_tree():
		return Rect2()
	return _collect_bounds(p_root, p_relative_to)


## 依据标题与标记的实际矩形计算钳制位移。[br]
## [param p_max_left_distance] 与 [param p_max_right_distance] 小于等于零表示该侧不限。[br]
## 只推近超限间距，不重叠或远离。标记与标题重叠时不移动。返回水平位移，单位为像素。
static func clamp_offset(
	p_marker_rect: Rect2,
	p_title_rect: Rect2,
	p_max_left_distance: float,
	p_max_right_distance: float,
) -> float:
	if p_marker_rect.size.x <= 0.0 or p_title_rect.size.x <= 0.0:
		return 0.0
	if p_marker_rect.end.x <= p_title_rect.position.x:
		if p_max_left_distance <= 0.0:
			return 0.0
		var left_gap: float = p_title_rect.position.x - p_marker_rect.end.x
		return maxf(left_gap - p_max_left_distance, 0.0)
	if p_marker_rect.position.x >= p_title_rect.end.x:
		if p_max_right_distance <= 0.0:
			return 0.0
		var right_gap: float = p_marker_rect.position.x - p_title_rect.end.x
		return -maxf(right_gap - p_max_right_distance, 0.0)
	return 0.0


## 返回变换后的矩形外接框，支持平移、旋转与非等比缩放。
static func transform_rect(p_transform: Transform2D, p_rect: Rect2) -> Rect2:
	var corners: Array[Vector2] = [
		p_transform * p_rect.position,
		p_transform * Vector2(p_rect.end.x, p_rect.position.y),
		p_transform * p_rect.end,
		p_transform * Vector2(p_rect.position.x, p_rect.end.y),
	]
	var bounds: Rect2 = Rect2(corners[0], Vector2.ZERO)
	for index: int in range(1, corners.size()):
		bounds = bounds.expand(corners[index])
	return bounds


## 返回普通文本控件实际绘字区域在其父视图局部矩形中的范围。[br]
## Label 与 Button 按字号、内容边距和对齐方式扣除填充。其他控件无法通用量字，[br]
## 保留其布局矩形，避免把自定义绘制误当成已知文本形状。
static func control_text_visual_rect(p_control: Control, p_control_rect: Rect2) -> Rect2:
	if p_control == null or p_control_rect.size.x <= 0.0 or p_control_rect.size.y <= 0.0:
		return Rect2()
	var text: String = ""
	var alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
	var horizontal_padding: Vector2 = Vector2.ZERO
	if p_control is Label:
		var label: Label = p_control as Label
		if label.text.is_empty() or label.clip_text:
			return p_control_rect
		text = label.text
		alignment = label.horizontal_alignment
	elif p_control is Button:
		var button: Button = p_control as Button
		if button.text.is_empty() or button.clip_text:
			return p_control_rect
		text = button.text
		alignment = button.alignment
		var box: StyleBox = button.get_theme_stylebox(&"normal")
		if box != null:
				horizontal_padding.x = box.get_content_margin(SIDE_LEFT)
				horizontal_padding.y = box.get_content_margin(SIDE_RIGHT)
	else:
		return p_control_rect
	var font: Font = p_control.get_theme_font(&"font")
	var font_size: int = p_control.get_theme_font_size(&"font_size")
	if font == null or font_size <= 0:
		return p_control_rect
	var text_width: float = font.get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x
	var available: float = maxf(
		p_control_rect.size.x - horizontal_padding.x - horizontal_padding.y, 0.0
	)
	text_width = minf(text_width, available)
	if text_width <= 0.0:
		return Rect2()
	var left: float = p_control_rect.position.x + horizontal_padding.x
	if alignment == HORIZONTAL_ALIGNMENT_CENTER:
		left += (available - text_width) * 0.5
	elif alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		left += available - text_width
	return Rect2(left, p_control_rect.position.y, text_width, p_control_rect.size.y)


## 递归收集一个节点及其 [CanvasItem] 后代的坐标轴对齐边界。
static func _collect_bounds(p_node: Node, p_relative_to: CanvasItem) -> Rect2:
	var bounds: Rect2 = Rect2()
	var has_bounds: bool = false
	if p_node is CanvasItem:
		var item: CanvasItem = p_node as CanvasItem
		if not item.is_visible_in_tree():
			return Rect2()
		var local_rect: Rect2 = _own_local_rect(item)
		if local_rect.size.x > 0.0 and local_rect.size.y > 0.0:
			var in_view: Transform2D = (
				p_relative_to.get_global_transform().affine_inverse()
				* item.get_global_transform()
			)
			bounds = transform_rect(in_view, local_rect)
			has_bounds = true
	for child: Node in p_node.get_children():
		var child_bounds: Rect2 = _collect_bounds(child, p_relative_to)
		if child_bounds.size.x <= 0.0 or child_bounds.size.y <= 0.0:
			continue
		if has_bounds:
			bounds = bounds.merge(child_bounds)
		else:
			bounds = child_bounds
			has_bounds = true
	return bounds


## 返回节点自身在本地的可视矩形，不含后代。
static func _own_local_rect(p_item: CanvasItem) -> Rect2:
	if p_item is Control:
		return (p_item as Control).get_rect()
	if p_item is Sprite2D:
		var sprite: Sprite2D = p_item as Sprite2D
		var sprite_rect: Rect2 = sprite.get_rect()
		if sprite.texture == null:
			return sprite_rect
		var sprite_pixels: Rect2i = _sprite_frame_pixels(sprite)
		return _trim_texture_rect(
			sprite_rect, sprite.texture, sprite_pixels, sprite.flip_h, sprite.flip_v
		)
	if p_item is AnimatedSprite2D:
		var animated: AnimatedSprite2D = p_item as AnimatedSprite2D
		var frame_texture: Texture2D = _animated_frame_texture(animated)
		var frame_size: Vector2 = frame_texture.get_size() if frame_texture != null else Vector2.ZERO
		var animated_rect: Rect2 = Rect2(animated.offset, frame_size)
		if animated.centered:
			animated_rect.position -= frame_size * 0.5
		if frame_texture == null:
			return animated_rect
		return _trim_texture_rect(
			animated_rect, frame_texture, Rect2i(), animated.flip_h, animated.flip_v
		)
	return Rect2()


## 返回 Sprite2D 当前帧在原纹理像素中的采样区域。[br]
## 普通整图、图集帧、AtlasTexture 和独立 region_rect 均换算到同一原始图像。
static func _sprite_frame_pixels(p_sprite: Sprite2D) -> Rect2i:
	var image_size: Vector2i = _texture_raw_pixel_size(p_sprite.texture)
	if image_size.x <= 0 or image_size.y <= 0:
		return Rect2i()
	var source_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(image_size))
	if p_sprite.region_enabled:
		source_rect = p_sprite.region_rect
	var columns: int = maxi(p_sprite.hframes, 1)
	var rows: int = maxi(p_sprite.vframes, 1)
	var cell_size: Vector2 = source_rect.size / Vector2(float(columns), float(rows))
	var column: int = p_sprite.frame % columns
	var row: int = (p_sprite.frame / columns) % rows
	var cell: Rect2 = Rect2(
		source_rect.position + Vector2(float(column), float(row)) * cell_size, cell_size
	)
	return Rect2i(cell).intersection(Rect2i(Vector2i.ZERO, image_size))


## 取得 AnimatedSprite2D 正在显示的当前帧纹理，不主动切帧或播放。
static func _animated_frame_texture(p_animated: AnimatedSprite2D) -> Texture2D:
	if p_animated.sprite_frames == null:
		return null
	var animation: StringName = p_animated.animation
	if animation.is_empty() or not p_animated.sprite_frames.has_animation(animation):
		return null
	var frame_index: int = p_animated.frame
	if frame_index < 0 or frame_index >= p_animated.sprite_frames.get_frame_count(animation):
		return null
	if p_animated.sprite_frames.get_frame_texture(animation, frame_index) == null:
		return null
	return p_animated.sprite_frames.get_frame_texture(animation, frame_index)


## 取得纹理对应的原始图像尺寸，AtlasTexture 返回图集本体而不是裁剪后大小。
static func _texture_raw_pixel_size(p_texture: Texture2D) -> Vector2i:
	if p_texture == null:
		return Vector2i.ZERO
	if p_texture is AtlasTexture and (p_texture as AtlasTexture).atlas != null:
		return _texture_raw_pixel_size((p_texture as AtlasTexture).atlas)
	var image: Image = p_texture.get_image()
	if image == null:
		return Vector2i.ZERO
	return image.get_size()


## 按透明像素裁剪当前帧，并把采样区域映射回已经居中、翻转的显示矩形。[br]
## 无法读取图像时回退完整矩形。完全透明的帧返回空矩形。
static func _trim_texture_rect(
	p_rect: Rect2,
	p_texture: Texture2D,
	p_frame_pixels: Rect2i,
	p_flip_h: bool,
	p_flip_v: bool,
) -> Rect2:
	if p_texture == null or p_rect.size.x <= 0.0 or p_rect.size.y <= 0.0:
		return p_rect
	var image: Image = null
	var clip: Rect2i = p_frame_pixels
	if p_texture is AtlasTexture:
		var atlas: AtlasTexture = p_texture as AtlasTexture
		if atlas.atlas == null:
			return p_rect
		image = atlas.atlas.get_image()
		if clip.size.x <= 0 or clip.size.y <= 0:
			clip = Rect2i(atlas.region)
		else:
			# 独立 region_rect 也是 AtlasTexture 内的一块区域。
			clip = clip.intersection(Rect2i(atlas.region))
	else:
		image = p_texture.get_image()
		if clip.size.x <= 0 or clip.size.y <= 0:
			clip = Rect2i(Vector2i.ZERO, _texture_raw_pixel_size(p_texture))
	if image == null:
		return p_rect
	var image_rect: Rect2i = Rect2i(Vector2i.ZERO, image.get_size())
	clip = clip.intersection(image_rect)
	if clip.size.x <= 0 or clip.size.y <= 0:
		return p_rect
	var used: Rect2i = image.get_used_rect().intersection(clip)
	if used.size.x <= 0 or used.size.y <= 0:
		return Rect2()
	var left: float = float(used.position.x - clip.position.x) / float(clip.size.x)
	var top: float = float(used.position.y - clip.position.y) / float(clip.size.y)
	var right: float = float(used.end.x - clip.position.x) / float(clip.size.x)
	var bottom: float = float(used.end.y - clip.position.y) / float(clip.size.y)
	if p_flip_h:
		var mirrored_left: float = 1.0 - right
		right = 1.0 - left
		left = mirrored_left
	if p_flip_v:
		var mirrored_top: float = 1.0 - bottom
		bottom = 1.0 - top
		top = mirrored_top
	return Rect2(
		p_rect.position + Vector2(left, top) * p_rect.size,
		Vector2(right - left, bottom - top) * p_rect.size,
	)
