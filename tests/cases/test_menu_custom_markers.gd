extends MenuTestCase


##
## 自定义焦点标记的几何测量、距离钳制与按需生命周期测试。
##


## 被测的只读几何工具，与运行时使用同一实现。
const MenuEntryMarkerGeometry = preload(
	"res://addons/menu_box/resources/menu_entry_styles/menu_entry_marker_geometry.gd"
)


## 等待布局、子树重排和延迟释放完成。
func _settle(p_frames: int = 4) -> void:
	for _index: int in range(p_frames):
		await (Engine.get_main_loop() as SceneTree).process_frame


## 断言浮点结果在容差内，失败时输出期望值与实际值。
func _assert_close(
	p_actual: float, p_expected: float, p_tolerance: float, p_message: String
) -> void:
	expect_true(
		absf(p_actual - p_expected) <= p_tolerance,
		"%s（期望：%.3f，实际：%.3f）" % [p_message, p_expected, p_actual],
	)


## 创建指定尺寸的纯色纹理。
func _solid_texture(p_size: Vector2i, p_color: Color = Color("ffb454")) -> ImageTexture:
	var image: Image = Image.create_empty(p_size.x, p_size.y, false, Image.FORMAT_RGBA8)
	image.fill(p_color)
	return ImageTexture.create_from_image(image)


## 创建只有指定内部区域不透明的纹理，模拟带透明留白的切图。
func _padded_texture(
	p_size: Vector2i, p_opaque: Rect2i, p_color: Color = Color("ffb454")
) -> ImageTexture:
	var image: Image = Image.create_empty(p_size.x, p_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	image.fill_rect(p_opaque, p_color)
	return ImageTexture.create_from_image(image)


## 创建一份适合标记测量的普通行样式。
func _row_style() -> MenuEntryStyle:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.minimum_size = Vector2(480.0, 84.0)
	style.padding_left = 24
	style.padding_right = 24
	style.padding_top = 12
	style.padding_bottom = 12
	style.content_separation = 12
	style.marker_min_width = 40.0
	style.marker_font_size = 26
	style.name_font_size = 28
	style.focus_marker = "»"
	return style


## 把默认视图挂到当前场景树并应用状态，让真实字体布局与延迟测量执行。
func _mount_default(
	p_style: MenuEntryStyle, p_text: String = "SAMPLE", p_focus: bool = true
) -> MenuEntryViewDefault:
	var view: MenuEntryViewDefault = MenuEntryViewDefault.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.apply_skin_style(p_style)
	view.apply_state(MenuEntryState.new(&"entry", &"button", p_text))
	if p_focus:
		view.set_focused(true)
	await _settle()
	return view


## 创建真实普通 Button 并交给适配器。文本居中会产生显著的控件内部留白。
func _mount_control(p_style: MenuEntryStyle) -> MenuEntryViewControl:
	var view: MenuEntryViewControl = MenuEntryViewControl.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var button: Button = Button.new()
	button.name = &"PlainButton"
	button.text = "SAMPLE"
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(360.0, 72.0)
	view.set_content_control(button)
	view.apply_skin_style(p_style)
	view.apply_state(MenuEntryState.new(&"entry", &"button", "SAMPLE"))
	view.set_focused(true)
	await _settle()
	return view


## 将无父节点的模板打包成独立场景资源，不把模板留在场景树。
func _pack_and_free(p_template: Node) -> PackedScene:
	var packed: PackedScene = PackedScene.new()
	var result: Error = packed.pack(p_template)
	p_template.free()
	expect_eq(result, OK, "测试标记模板可打包为 PackedScene")
	return packed


## 释放视图并等待其按需创建的子场景完成延迟释放。
func _unmount(p_view: Node) -> void:
	p_view.queue_free()
	await _settle(2)


## 纯几何：标题位于右侧或左侧时分别受左右上限约束，零表示该方向不限。
func test_clamp_offset_respects_direction_and_zero() -> void:
	var title: Rect2 = Rect2(100.0, 10.0, 60.0, 30.0)
	var left_marker: Rect2 = Rect2(0.0, 10.0, 20.0, 30.0)
	var right_marker: Rect2 = Rect2(300.0, 10.0, 20.0, 30.0)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(left_marker, title, 10.0, 0.0), 70.0,
		"左侧标记按左上限向标题移动",
	)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(left_marker, title, 200.0, 0.0), 0.0,
		"左侧零值不限制距离",
	)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(right_marker, title, 0.0, 100.0), -40.0,
		"右侧标记按右上限向左移动",
	)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(right_marker, title, 200.0, 0.0), 0.0,
		"右侧零值不限制距离",
	)
	var near_marker: Rect2 = Rect2(20.0, 10.0, 20.0, 30.0)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(near_marker, title, 90.0, 0.0), 0.0,
		"已在上限内的左侧标记不移动",
	)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(
			Rect2(250.0, 10.0, 20.0, 30.0), title, 0.0, 200.0
		), 0.0, "已在上限内的右侧标记不移动",
	)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(
			Rect2(45.0, 10.0, 20.0, 30.0), title, 90.0, 200.0
		), 0.0, "与标题重叠的标记不因另一侧上限跳走",
	)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(left_marker, Rect2(), 80.0, 80.0), 0.0,
		"标题为空时不钳制",
	)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(Rect2(0.0, 10.0, 0.0, 30.0), title, 80.0, 80.0),
		0.0, "空标记不产生位移",
	)
	expect_eq(
		MenuEntryMarkerGeometry.clamp_offset(left_marker, title, -80.0, -8.0), 0.0,
		"负上限按未设置处理",
	)


## 实际透明留白、不可见子节点、旋转缩放和非等比缩放被正确计入或排除。
func test_visual_bounds_trims_transparency_and_skips_hidden_nodes() -> void:
	var root: Node2D = Node2D.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(root)
	# 40×20 的切图只有中间 10×10 不透明；Sprite2D 居中，完整外框为 (-20,-10,40,20)。
	var sprite_texture: ImageTexture = _padded_texture(Vector2i(40, 20), Rect2i(10, 5, 10, 10))
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = sprite_texture
	sprite.position = Vector2(30.0, 20.0)
	root.add_child(sprite)
	var sprite_bounds: Rect2 = MenuEntryMarkerGeometry.visual_bounds(sprite, root)
	expect_eq(sprite.get_rect(), Rect2(-20.0, -10.0, 40.0, 20.0), "Sprite2D原始外框包含透明边")
	expect_eq(sprite_bounds, Rect2(20.0, 15.0, 10.0, 10.0), "仅测量不透明内容并计入位置")
	sprite.rotation = PI * 0.5
	sprite.position = Vector2(30.0, 20.0)
	sprite.scale = Vector2(2.0, 1.0)
	var rotated_bounds: Rect2 = MenuEntryMarkerGeometry.visual_bounds(sprite, root)
	_aabb_close(rotated_bounds.position, Vector2(25.0, 0.0), "旋转缩放后的边界起点")
	_aabb_close(rotated_bounds.size, Vector2(10.0, 20.0), "旋转缩放后的边界大小")
	sprite.visible = false
	expect_eq(MenuEntryMarkerGeometry.visual_bounds(sprite, root), Rect2(), "隐藏的 Sprite2D 被排除")
	sprite.visible = true
	# 隐藏的普通父节点应连隐藏子树一起排除。
	var hidden: Node2D = Node2D.new()
	hidden.visible = false
	var visible_child: Sprite2D = Sprite2D.new()
	visible_child.texture = _solid_texture(Vector2i(12, 8))
	hidden.add_child(visible_child)
	root.add_child(hidden)
	expect_eq(MenuEntryMarkerGeometry.visual_bounds(hidden, root), Rect2(), "隐藏父节点整棵子树不计入")
	hidden.free()
	# AnimatedSprite2D 当前帧使用同一透明留白裁剪，不改变动画属性和播放状态。
	var animated_texture: ImageTexture = _padded_texture(Vector2i(60, 24), Rect2i(24, 4, 12, 16))
	var frames: SpriteFrames = SpriteFrames.new()
	frames.add_frame(&"default", animated_texture)
	var animated: AnimatedSprite2D = AnimatedSprite2D.new()
	animated.sprite_frames = frames
	animated.position = Vector2(16.0, 8.0)
	animated.scale = Vector2(2.0, 2.0)
	animated.speed_scale = 0.25
	animated.autoplay = &""
	root.add_child(animated)
	animated.stop()
	var animated_bounds: Rect2 = MenuEntryMarkerGeometry.visual_bounds(animated, root)
	expect_eq(
		animated.sprite_frames.get_frame_texture(&"default", 0).get_size(),
		Vector2(60.0, 24.0), "动画帧纹理原始尺寸包括透明边",
	)
	expect_eq(animated_bounds, Rect2(4.0, -8.0, 24.0, 32.0), "动画帧仅按不透明内容和变换计边界")
	expect_false(animated.is_playing(), "只读测量不触发动画播放")
	expect_eq(animated.speed_scale, 0.25, "只读测量不改变动画速度")
	expect_eq(animated.scale, Vector2(2.0, 2.0), "只读测量不改变动画节点缩放")
	expect_eq(MenuEntryMarkerGeometry.visual_bounds(sprite, root).size.x, 10.0, "精灵测量互不影响")
	root.free()


## 比较 Rect2 各分量到容差内。
func _aabb_close(p_actual: Vector2, p_expected: Vector2, p_message: String) -> void:
	_assert_close(p_actual.x, p_expected.x, 0.1, p_message + " X")
	_assert_close(p_actual.y, p_expected.y, 0.1, p_message + " Y")


## 默认视图：居中标题只计算真实字宽。文本与贴图行内标记都受钳制且可复原。
func test_default_inline_text_and_texture_follow_title() -> void:
	var style: MenuEntryStyle = _row_style()
	style.name_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style.show_value = false
	var view: MenuEntryViewDefault = await _mount_default(style, "A")
	var title_rect: Rect2 = view._title_visual_rect()
	var label_rect: Rect2 = view._control_rect_in_self(view._name_label)
	expect_true(title_rect.size.x < label_rect.size.x, "短标题仅测量字宽而非整段标签")
	expect_true(title_rect.position.x > label_rect.position.x, "居中字样从标签中部开始")
	var baseline_marker: Rect2 = view._inline_marker_visual_rect(view._arrow_label, &"text")
	var baseline_y: float = view._arrow_label.position.y
	var baseline_gap: float = title_rect.position.x - baseline_marker.end.x
	expect_true(baseline_gap > 40.0, "居中布局的初始文字标记距真实字样较远")
	var allowed: float = baseline_gap - 20.0
	style.marker_max_distance_left = allowed
	view.apply_skin_style(style)
	await _settle()
	title_rect = view._title_visual_rect()
	var moved_marker: Rect2 = view._inline_marker_visual_rect(view._arrow_label, &"text")
	_assert_close(title_rect.position.x - moved_marker.end.x, allowed, 0.1, "移动后文字标记左侧距离等于上限")
	expect_eq(view._arrow_label.position.y, baseline_y, "文字标记保持纵向位置")
	# 贴图按保留纵横比后的实际可见宽度计算，不把 TextureRect 的空白当成标记。
	var texture: ImageTexture = _solid_texture(Vector2i(20, 20))
	style.focus_icon = texture
	style.focus_icon_size = Vector2(100.0, 40.0)
	style.marker_min_width = 100.0
	style.marker_max_distance_left = 0.0
	view.apply_skin_style(style)
	await _settle()
	var icon: TextureRect = view._focus_icon
	var icon_slot: Rect2 = view._control_rect_in_self(icon)
	var icon_visible: Rect2 = view._inline_marker_visual_rect(icon, &"texture")
	expect_true(icon_visible.size.y <= icon_slot.size.y + 0.1, "贴图等比缩放不超出槽位高度")
	expect_true(icon_visible.size.x < icon_slot.size.x, "正方形贴图在宽槽位中不占满全部宽度")
	var icon_baseline_x: float = icon.position.x
	var icon_baseline_y: float = icon.position.y
	var icon_gap: float = view._title_visual_rect().position.x - icon_visible.end.x
	var icon_limit: float = maxf(icon_gap - 18.0, 1.0)
	style.marker_max_distance_left = icon_limit
	view.apply_skin_style(style)
	await _settle()
	icon_visible = view._inline_marker_visual_rect(icon, &"texture")
	var icon_after_gap: float = view._title_visual_rect().position.x - icon_visible.end.x
	_assert_close(icon_after_gap, icon_limit, 0.1, "贴图可见边界到标题的距离受到钳制")
	expect_true(icon.position.x > icon_baseline_x, "贴图控件整体向标题移动")
	expect_eq(icon.position.y, icon_baseline_y, "贴图保持纵向位置")
	# 解除限制必须恢复原始布局，不能保留上一帧的累计位移。
	style.marker_max_distance_left = 0.0
	view.apply_skin_style(style)
	await _settle()
	expect_eq(icon.position.x, icon_baseline_x, "清空左限制恢复贴图原位")
	await _unmount(view)


## 默认视图：固定文字和贴图的左上限钳制及清零复原。
func test_default_fixed_marker_clamps_and_restores() -> void:
	var style: MenuEntryStyle = _row_style()
	style.name_alignment = HORIZONTAL_ALIGNMENT_LEFT
	style.show_value = false
	style.focus_marker_rect = Rect2(400.0, 28.0, 44.0, 28.0)
	var view: MenuEntryViewDefault = await _mount_default(style)
	var title: Rect2 = view._title_visual_rect()
	var original: Rect2 = view._active_marker_rect
	var baseline_gap: float = title.position.x - original.end.x
	expect_true(baseline_gap > 6.0, "固定矩形位于标题左侧且保持间隔")
	style.marker_max_distance_left = baseline_gap + 5.0
	view.apply_skin_style(style)
	await _settle()
	expect_eq(view._clamped_fixed_marker_rect(), original, "已在上限内的固定标记保持原位")
	var left_limit: float = 4.0
	style.marker_max_distance_left = left_limit
	view.apply_skin_style(style)
	await _settle()
	var clamped: Rect2 = view._clamped_fixed_marker_rect()
	_assert_close(
		title.position.x - clamped.end.x, left_limit, 0.1,
		"固定文字标记向右移动到左上限距离",
	)
	expect_eq(clamped.position.y, original.position.y, "固定标记不改变纵向位置")
	expect_eq(clamped.size, original.size, "固定标记保持声明大小")
	style.marker_max_distance_left = 0.0
	view.apply_skin_style(style)
	await _settle()
	expect_eq(view._clamped_fixed_marker_rect(), original, "左限制清零后固定标记复位")
	var texture: ImageTexture = _padded_texture(Vector2i(48, 12), Rect2i(8, 2, 20, 8))
	style.focus_icon = texture
	style.marker_max_distance_left = left_limit
	view.apply_skin_style(style)
	await _settle()
	expect_eq(view._marker_source_kind(), &"texture", "贴图覆盖固定文字来源")
	var expected_texture_x: float = original.position.x + baseline_gap - left_limit
	_assert_close(
		view._clamped_fixed_marker_rect().position.x, expected_texture_x, 0.1,
		"固定贴图同样按左上限钳制",
	)
	await _unmount(view)


## 默认视图：已有 Sprite2D 单节点只改变显隐与位置。换来源后恢复原样。
func test_default_existing_node_is_preserved_and_restored() -> void:
	var style: MenuEntryStyle = _row_style()
	style.focus_icon = _solid_texture(Vector2i(16, 16))
	style.marker_max_distance_left = 5.0
	var view: MenuEntryViewDefault = await _mount_default(style)
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = &"ExistingBadge"
	sprite.texture = _solid_texture(Vector2i(20, 20))
	sprite.position = Vector2(12.0, 20.0)
	sprite.rotation = 0.35
	sprite.scale = Vector2(1.2, 0.8)
	sprite.visible = true
	view.add_child(sprite)
	# 原有节点由场景拥有，路径相对视图；默认可见，失焦时才隐藏。
	view.focus_marker_node_path = NodePath("ExistingBadge")
	expect_eq(view._marker_source_kind(), &"node", "单节点覆盖贴图与文字")
	await _settle()
	expect_true(sprite.visible, "聚焦显示已有标记")
	expect_true(view._is_focused, "视图保持聚焦")
	expect_same(view._existing_marker, sprite, "路径解析后接管给定节点")
	expect_true(sprite.position.x > 12.0, "已有单节点同样被推近标题")
	expect_eq(sprite.position.y, 20.0, "单节点只改变横向位置")
	view.set_focused(false)
	var clamped_position: Vector2 = sprite.position
	expect_false(sprite.visible, "失焦隐藏但不删除已有标记")
	expect_true(is_instance_valid(sprite), "接管的节点仍有效")
	expect_eq(sprite.position, clamped_position, "失焦隐藏时保留已摆放的位置")
	expect_ne(sprite.position, Vector2(12.0, 20.0), "钳制后的位置不同于原始坐标")
	view.set_focused(true)
	await _settle()
	expect_true(sprite.visible, "重新聚焦再次显示同一节点")
	expect_same(view._existing_marker, sprite, "没有重新创建节点")
	_assert_close(sprite.rotation, 0.35, 0.0001, "不改变原节点旋转")
	expect_eq(sprite.scale, Vector2(1.2, 0.8), "不改变原节点缩放")
	view.focus_marker_node_path = NodePath()
	expect_true(sprite.visible, "移除路径时恢复原始可见状态")
	expect_eq(sprite.position, Vector2(12.0, 20.0), "释放接管时恢复原始位置")
	expect_true(is_instance_valid(sprite), "恢复后仍由原场景持有")
	expect_eq(view._marker_source_kind(), &"texture", "释放已有节点后回退到贴图")
	sprite.visible = false
	view.focus_marker_node_path = NodePath("ExistingBadge")
	expect_true(sprite.visible, "被引用为标记的原始隐藏节点可在聚焦时显示")
	view.set_focused(false)
	expect_false(sprite.visible, "失焦仍遵守遮挡")
	view.focus_marker_node_path = NodePath()
	expect_false(sprite.visible, "释放时恢复原先隐藏状态")
	# 标题右侧的已有节点受独立的右上限约束，只向左推近并保留纵坐标。
	var right_sprite: Sprite2D = Sprite2D.new()
	right_sprite.name = &"RightBadge"
	right_sprite.texture = _solid_texture(Vector2i(20, 20))
	right_sprite.position = Vector2(320.0, 24.0)
	view.add_child(right_sprite)
	style.marker_max_distance_left = 0.0
	style.marker_max_distance_right = 0.0
	view.apply_skin_style(style)
	view.focus_marker_node_path = NodePath("RightBadge")
	view.set_focused(true)
	await _settle()
	var title: Rect2 = view._title_visual_rect()
	var right_gap: float = right_sprite.position.x - 10.0 - title.end.x
	expect_true(right_gap > 24.0, "右侧标记初始距标题超过测试上限")
	style.marker_max_distance_right = 12.0
	style.marker_max_distance_left = 40.0
	view.apply_skin_style(style)
	await _settle()
	_assert_close(right_sprite.position.x - 10.0 - title.end.x, 12.0, 0.1, "右侧标记按右上限向左推近")
	expect_eq(right_sprite.position.y, 24.0, "右上限钳制不改变纵坐标")
	expect_true(right_sprite.position.x < 320.0, "右上限钳制使标记向左移动")
	style.marker_max_distance_right = 0.0
	view.apply_skin_style(style)
	await _settle()
	expect_eq(right_sprite.position, Vector2(320.0, 24.0), "右上限清零恢复原位")
	view.focus_marker_node_path = NodePath()
	view.remove_child(right_sprite)
	(Engine.get_main_loop() as SceneTree).root.add_child(right_sprite)
	right_sprite.queue_free()
	view.remove_child(sprite)
	(Engine.get_main_loop() as SceneTree).root.add_child(sprite)
	view.queue_free()
	await _settle(2)
	expect_true(is_instance_valid(sprite), "视图释放后外部节点仍独立存活")
	sprite.queue_free()
	await _settle()


## 默认视图：PackedScene 只在聚焦时创建，同视图复用，换源或销毁时释放。
func test_default_scene_is_lazy_reused_and_disposed() -> void:
	var texture: ImageTexture = _solid_texture(Vector2i(24, 12))
	var template: Sprite2D = Sprite2D.new()
	template.name = &"MarkerRoot"
	template.texture = texture
	var packed: PackedScene = _pack_and_free(template)
	var style: MenuEntryStyle = _row_style()
	style.focus_marker_scene = packed
	var view: MenuEntryViewDefault = await _mount_default(style)
	expect_eq(view._marker_source_kind(), &"scene", "场景覆盖贴图与文字")
	expect_not_null(view._marker_scene_instance, "首次聚焦才实例化场景")
	var first_instance: Node = view._marker_scene_instance
	expect_eq(first_instance.name, &"MarkerRoot", "实例来自声明的场景根")
	expect_true(view._marker_overlay.visible, "聚焦时显示场景层")
	expect_same(first_instance.get_parent(), view._marker_overlay, "实例挂到视图自建层")
	expect_true(first_instance.is_inside_tree(), "节点确实受视图管理")
	view.set_focused(false)
	expect_false(view._marker_overlay.visible, "失焦隐藏场景层")
	expect_same(view._marker_scene_instance, first_instance, "失焦保留同一实例")
	view.set_focused(true)
	await _settle()
	expect_same(view._marker_scene_instance, first_instance, "再次聚焦复用同一实例")
	expect_true(view._marker_overlay.visible, "再次聚焦恢复显示")
	# 共享同一皮肤的第二个视图独立按需创建，不干扰第一个视图的实例。
	var sibling: MenuEntryViewDefault = await _mount_default(style)
	expect_not_null(sibling._marker_scene_instance, "其他视图创建自己的实例")
	var sibling_instance: Node = sibling._marker_scene_instance
	expect_ne(sibling_instance, first_instance, "不同视图不共享可变节点")
	expect_same(sibling_instance.get_parent(), sibling._marker_overlay, "各自实例挂到各自宿主")
	expect_same(view._marker_scene_instance, first_instance, "另一视图创建不替换本视图实例")
	await _unmount(sibling)
	expect_false(is_instance_valid(sibling_instance), "视图释放回收自己的实例")
	expect_true(is_instance_valid(first_instance), "其他视图的实例不受影响")
	var replacement_template: Sprite2D = Sprite2D.new()
	replacement_template.name = &"OtherMarker"
	var replacement: PackedScene = _pack_and_free(replacement_template)
	style.focus_marker_scene = replacement
	view.apply_skin_style(style)
	await _settle()
	expect_false(is_instance_valid(first_instance), "替换场景时释放旧实例")
	var second_instance: Node = view._marker_scene_instance
	expect_not_null(second_instance, "已聚焦时立即创建新场景")
	expect_eq(second_instance.name, &"OtherMarker", "新实例来自替换后的场景")
	style.focus_marker_scene = null
	view.apply_skin_style(style)
	await _settle()
	expect_null(view._marker_scene_instance, "移除场景来源后不保留实例")
	expect_false(is_instance_valid(second_instance), "移除场景时旧实例被释放")
	# 重新设定后保持聚焦，释放整个视图由视图回收运行时宿主。
	style.focus_marker_scene = packed
	view.apply_skin_style(style)
	await _settle()
	var owned: Node = view._marker_scene_instance
	expect_not_null(owned, "恢复来源后按需创建")
	await _unmount(view)
	expect_false(is_instance_valid(owned), "视图释放时其临时场景实例随之释放")
	expect_true(is_instance_valid(texture), "共享纹理不被销毁")


## 默认视图：已有动画子树优先于 PackedScene。只改显隐，不触发播放或改参数。
func test_default_animated_subtree_has_priority_and_is_not_mutated() -> void:
	var frames: SpriteFrames = SpriteFrames.new()
	frames.add_frame(&"default", _solid_texture(Vector2i(20, 10)))
	var template: AnimatedSprite2D = AnimatedSprite2D.new()
	template.name = &"IdleAnimation"
	template.sprite_frames = frames
	template.autoplay = &""
	var packed: PackedScene = _pack_and_free(template)
	var style: MenuEntryStyle = _row_style()
	style.focus_marker_scene = packed
	var view: MenuEntryViewDefault = await _mount_default(style, "SAMPLE", false)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var existing: Node2D = Node2D.new()
	existing.name = &"ExistingTree"
	view.add_child(existing)
	expect_null(view._marker_scene_instance, "尚未聚焦时不实例化被覆盖的场景")
	var animated: AnimatedSprite2D = AnimatedSprite2D.new()
	animated.name = &"IdleAnimation"
	animated.sprite_frames = frames
	animated.position = Vector2(16.0, 12.0)
	animated.scale = Vector2(1.5, 2.0)
	animated.speed_scale = 0.37
	animated.autoplay = &""
	existing.add_child(animated)
	animated.stop()
	animated.frame = 0
	view.focus_marker_node_path = NodePath("ExistingTree")
	view.set_focused(true)
	await _settle()
	expect_eq(view._marker_source_kind(), &"subtree", "已有子树根覆盖 PackedScene")
	expect_null(view._marker_scene_instance, "子树胜出时不实例化被覆盖的场景")
	expect_true(existing.visible, "聚焦显示子树根")
	expect_true(animated.visible, "内部动画节点保持可见")
	expect_false(animated.is_playing(), "聚焦不触发 AnimatedSprite2D 播放")
	_assert_close(animated.speed_scale, 0.37, 0.0001, "不改动画速度")
	expect_eq(animated.frame, 0, "不改当前帧")
	expect_eq(animated.position, Vector2(16.0, 12.0), "不改动画节点内部位置")
	expect_eq(animated.scale, Vector2(1.5, 2.0), "不改动画节点内部缩放")
	view.set_focused(false)
	expect_false(existing.visible, "失焦隐藏子树根")
	expect_true(is_instance_valid(animated), "隐藏不销毁动画节点")
	expect_eq(animated.get_child_count(), 0, "AnimatedSprite2D不额外添加子节点")
	var existing_parent: Node = existing.get_parent()
	view.focus_marker_node_path = NodePath("ExistingBadge")
	expect_true(existing.visible, "切换标记路径时恢复原子树根的显隐")
	expect_false(is_instance_valid(view._existing_marker), "不存在的新路径不接管节点")
	expect_same(existing.get_parent(), existing_parent, "恢复只影响自己的父子关系")
	view.remove_child(existing)
	tree.root.add_child(existing)
	view.queue_free()
	await _settle(2)
	expect_true(is_instance_valid(existing), "视图释放后原动画子树仍存活")
	existing.queue_free()
	await _settle()


## 普通控件适配器：真实居中按钮文字参与距离计算，行内和固定标记都能复原。
func test_control_adapter_inline_and_fixed_markers_follow_text() -> void:
	var style: MenuEntryStyle = _row_style()
	style.focus_icon = _solid_texture(Vector2i(16, 16))
	style.focus_marker_rect = Rect2(29.0, 18.0, 18.0, 18.0)
	style.marker_min_width = 32.0
	var view: MenuEntryViewControl = await _mount_control(style)
	style.focus_icon = null
	view.apply_skin_style(style)
	await _settle()
	# 控件已由适配器调整大小，必须取布局后的真实按钮范围而非样式最小尺寸。
	var button: Button = view.get_content_control() as Button
	expect_not_null(button, "适配器保留传入的普通 Button")
	var title: Rect2 = view._title_visual_rect()
	var button_rect: Rect2 = MenuEntryMarkerGeometry.transform_rect(
		view.get_global_transform().affine_inverse(), button.get_global_rect()
	)
	expect_true(title.size.x < button_rect.size.x, "居中按钮仅使用字宽，不把内部空白算进标题")
	expect_true(title.position.x > button_rect.position.x, "按钮文字从内部居中位置开始")
	var marker: Rect2 = view._clamped_fixed_marker_rect()
	var baseline_gap: float = title.position.x - marker.end.x
	expect_true(baseline_gap > 0.0, "固定标记初始在真实文字左侧较远")
	var limit: float = maxf(baseline_gap - 12.0, 1.0)
	style.marker_max_distance_left = limit
	view.apply_skin_style(style)
	await _settle()
	marker = view._clamped_fixed_marker_rect()
	_assert_close(title.position.x - marker.end.x, limit, 0.1, "控件适配器固定标记跟随实际文字边界")
	expect_true(marker.position.x > style.focus_marker_rect.position.x, "固定标记向控件内文字移动，而不是停在控件边缘")
	style.marker_max_distance_left = 0.0
	style.focus_marker_rect = Rect2()
	style.marker_min_width = 40.0
	view.apply_skin_style(style)
	await _settle()
	var base_rect: Rect2 = view._inline_builtin_rect()
	expect_eq(view._marker_clamp_delta(base_rect), 0.0, "默认无上限时行内标记不位移")
	var gap: float = view._title_visual_rect().position.x - base_rect.end.x
	style.marker_max_distance_left = gap - 30.0
	view.apply_skin_style(style)
	await _settle()
	var bounded: Rect2 = view._inline_builtin_rect()
	var delta: float = view._marker_clamp_delta(bounded)
	expect_true(delta > 0.0, "限制小于初始距离时行内标记产生右移")
	expect_true(view.custom_minimum_size.x >= 0.0, "控件仍具有有效的自定义尺寸")
	style.marker_max_distance_left = 0.0
	view.apply_skin_style(style)
	await _settle()
	expect_eq(view._marker_clamp_delta(view._inline_builtin_rect()), 0.0, "控件清空限制后无残留位移")
	await _unmount(view)


## 普通控件适配器：单节点只显隐与位移，PackedScene 按需创建、复用、释放。
func test_control_adapter_existing_and_scene_lifecycle() -> void:
	var style: MenuEntryStyle = _row_style()
	style.focus_icon = _solid_texture(Vector2i(16, 16))
	style.marker_min_width = 16.0
	style.marker_max_distance_left = 20.0
	var view: MenuEntryViewControl = await _mount_control(style)
	var badge: Sprite2D = Sprite2D.new()
	badge.name = &"ControlBadge"
	badge.texture = _solid_texture(Vector2i(18, 18))
	badge.position = Vector2(14.0, 40.0)
	view.add_child(badge)
	view.focus_marker_node_path = NodePath("ControlBadge")
	await _settle()
	expect_eq(view._marker_source_kind(), &"node", "控件适配器识别已有单节点")
	expect_same(view._existing_marker, badge, "适配器记录接管节点")
	expect_true(badge.visible, "聚焦显示已有单节点")
	view.set_focused(false)
	var clamped_badge_position: Vector2 = badge.position
	expect_false(badge.visible, "失焦隐藏已有单节点但不释放")
	expect_eq(badge.position, clamped_badge_position, "失焦隐藏时保留已摆放的位置")
	expect_ne(badge.position, Vector2(14.0, 40.0), "适配器同样按真实边界钳制标记")
	view.focus_marker_node_path = NodePath()
	expect_true(badge.visible, "移除路径恢复原显隐")
	expect_eq(badge.position, Vector2(14.0, 40.0), "移除路径恢复原始位置")
	var template: Sprite2D = Sprite2D.new()
	template.name = &"ControlMarker"
	template.texture = _solid_texture(Vector2i(24, 12))
	var packed: PackedScene = _pack_and_free(template)
	style.focus_marker_scene = packed
	view.set_focused(true)
	view.apply_skin_style(style)
	await _settle()
	expect_eq(view._marker_source_kind(), &"scene", "控件适配器选中 PackedScene 来源")
	var first: Node = view._marker_scene_instance
	expect_not_null(first, "聚焦的控件视图按需实例化标记")
	expect_same(first.get_parent(), view._marker_overlay, "控件视图实例化到自己的隐藏层")
	expect_true(view._marker_overlay.visible, "聚焦显示自定义场景层")
	view.set_focused(false)
	expect_false(view._marker_overlay.visible, "失焦仅隐藏控件视图的场景层")
	expect_same(view._marker_scene_instance, first, "失焦保留同一控件标记实例")
	view.set_focused(true)
	await _settle()
	expect_same(view._marker_scene_instance, first, "控件视图重新聚焦复用实例")
	style.focus_marker_scene = null
	view.apply_skin_style(style)
	await _settle()
	expect_null(view._marker_scene_instance, "移除场景来源清空控件视图实例引用")
	expect_false(is_instance_valid(first), "旧控件场景实例被释放")
	view.remove_child(badge)
	(Engine.get_main_loop() as SceneTree).root.add_child(badge)
	await _unmount(view)
	expect_true(is_instance_valid(badge), "控件视图释放后外部已有节点持续存活")
	badge.queue_free()
	await _settle()
