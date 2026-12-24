extends MenuTestCase


##
## 条目样式使用纹理焦点图标时的显示、占位与回退测试。
##


## 创建指定尺寸的纯色 CPU 纹理，供无窗口测试使用。[br]
## [param p_size] 是纹理的像素尺寸，每个分量必须大于零。
func _make_solid_texture(p_size: Vector2i) -> ImageTexture:
	var image: Image = Image.create_empty(p_size.x, p_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.9, 0.4, 0.7, 1.0))
	return ImageTexture.create_from_image(image)


## 创建一个已绑定测试状态且获得焦点的默认视图。[br]
## [param p_style] 为 null 时使用内置默认样式。
func _make_view(p_style: MenuEntryStyle) -> MenuEntryViewDefault:
	var view: MenuEntryViewDefault = MenuEntryViewDefault.new()
	view.apply_skin_style(p_style)
	view.apply_state(MenuEntryState.new(&"hero", &"button", "剑士"))
	view.set_focused(true)
	return view


## 创建使用指定图标和显示尺寸的条目样式。
func _make_icon_style(p_texture: Texture2D, p_size: Vector2) -> MenuEntryStyle:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.focus_marker = ">"
	style.focus_icon = p_texture
	style.focus_icon_size = p_size
	return style


## 未设置纹理时继续使用原有的文字焦点标记。
func test_text_marker_remains_default_without_icon() -> void:
	var view: MenuEntryViewDefault = _make_view(null)
	expect_null(view._focus_icon.texture, "默认样式没有焦点纹理")
	expect_false(view._focus_icon.visible, "没有纹理时隐藏图标节点")
	expect_true(view._arrow_label.visible, "没有纹理时文字标记可见")
	expect_eq(view._arrow_label.text, ">", "默认焦点显示内置文字标记")
	view.set_focused(false)
	expect_eq(view._arrow_label.text, " ", "未聚焦时文字标记仍占位")
	expect_false(view._focus_icon.visible, "未聚焦时仍不显示纹理节点")
	var text_style: MenuEntryStyle = MenuEntryStyle.new()
	text_style.focus_marker = "◆"
	text_style.focus_icon_size = Vector2(24.0, 24.0)
	view.apply_skin_style(text_style)
	expect_false(view._focus_icon.visible, "空纹理样式不启用图标")
	expect_true(view._arrow_label.visible, "空纹理样式保留文字标记")
	expect_eq(view._focus_icon.custom_minimum_size, Vector2(24.0, 24.0), "指定图标尺寸但无纹理时仅保留预留空间")
	view.set_focused(true)
	expect_eq(view._arrow_label.text, "◆", "可直接使用普通 Unicode 标记字符")
	view.free()


## 有纹理时以图标代替标记文字，并在失焦时透明保留原占位。
func test_icon_replaces_marker_text_and_preserves_layout() -> void:
	var texture: ImageTexture = _make_solid_texture(Vector2i(64, 32))
	var style: MenuEntryStyle = _make_icon_style(texture, Vector2(44.0, 22.0))
	var view: MenuEntryViewDefault = _make_view(style)
	expect_same(view._skin_style, style, "视图保留样式资源引用")
	expect_same(view._focus_icon.texture, texture, "图标使用样式指定的纹理")
	expect_true(view._focus_icon.visible, "设置纹理后显示图标节点")
	expect_eq(view._focus_icon.custom_minimum_size, Vector2(44.0, 22.0), "采用样式指定的显示尺寸")
	expect_eq(view._focus_icon.expand_mode, TextureRect.EXPAND_IGNORE_SIZE, "允许在指定尺寸内收缩纹理")
	expect_eq(view._focus_icon.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "保持纹理纵横比并居中")
	expect_eq(view._focus_icon.mouse_filter, Control.MOUSE_FILTER_IGNORE, "图标不拦截菜单指针输入")
	expect_eq(view._focus_icon.modulate, Color(1.0, 1.0, 1.0, 1.0), "聚焦时图标完全不透明")
	expect_eq(view._arrow_label.text, "", "聚焦时不写入标记文字")
	expect_false(view._arrow_label.visible, "图标存在时隐藏文字标记")
	expect_eq(view._arrow_label.get_index(), view._focus_icon.get_index() + 1, "图标位于文字标记之前")
	view.set_focused(false)
	expect_eq(view._focus_icon.modulate.a, 0.0, "失焦时图标透明")
	expect_true(view._focus_icon.visible, "失焦时保留图标节点与原布局位置")
	expect_eq(view._focus_icon.custom_minimum_size, Vector2(44.0, 22.0), "失焦不改变图标尺寸")
	expect_eq(view._arrow_label.text, "", "失焦时文字标记仍为空")
	view.set_focused(true)
	expect_eq(view._focus_icon.modulate.a, 1.0, "重新聚焦恢复不透明")
	view.set_enabled(false)
	expect_eq(view._focus_icon.modulate.a, 1.0, "禁用但仍有焦点时图标保持可见")
	expect_eq(view._focus_icon.get_parent().get_child_count(), 4, "行内只保留图标、标记、标题和值四个子节点")
	view.free()


## 支持 AtlasTexture 图集子区域，并把负的显示尺寸钳制为零。
func test_atlas_icon_and_negative_size_are_accepted() -> void:
	var source: ImageTexture = _make_solid_texture(Vector2i(128, 64))
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = source
	atlas.region = Rect2(12.0, 8.0, 48.0, 48.0)
	var style: MenuEntryStyle = _make_icon_style(atlas, Vector2(-10.0, -4.0))
	var view: MenuEntryViewDefault = _make_view(style)
	expect_same(view._focus_icon.texture, atlas, "图集纹理原样交给 TextureRect")
	expect_eq(
		(view._focus_icon.texture as AtlasTexture).region,
		Rect2(12.0, 8.0, 48.0, 48.0),
		"图集子区域不被改写",
	)
	expect_eq(view._focus_icon.custom_minimum_size, Vector2.ZERO, "负尺寸被钳制为零")
	expect_true(view._focus_icon.visible, "负尺寸不清除图标")
	view.free()


## 更换皮肤可移除图标并恢复文字，再设为 null 回到内置默认值。
func test_reapplying_style_restores_text_marker() -> void:
	var texture: ImageTexture = _make_solid_texture(Vector2i(16, 16))
	var icon_style: MenuEntryStyle = _make_icon_style(texture, Vector2(30.0, 30.0))
	var view: MenuEntryViewDefault = _make_view(icon_style)
	var text_style: MenuEntryStyle = MenuEntryStyle.new()
	text_style.focus_marker = "★"
	text_style.marker_font_size = 26
	view.apply_skin_style(text_style)
	expect_false(view._focus_icon.visible, "更换为无图标样式后隐藏 TextureRect")
	expect_null(view._focus_icon.texture, "更换样式后清除旧纹理引用")
	expect_true(view._arrow_label.visible, "恢复文字标记节点")
	expect_eq(view._arrow_label.text, "★", "恢复新样式的文字标记")
	expect_eq(view._arrow_label.get_theme_font_size("font_size"), 26, "恢复文字样式指定的标记字号")
	view.set_focused(false)
	expect_eq(view._arrow_label.text, " ", "恢复的文字标记失焦时占位")
	view.apply_skin_style(null)
	view.set_focused(true)
	expect_false(view._focus_icon.visible, "清空皮肤后仍没有图标")
	expect_true(view._arrow_label.visible, "清空皮肤后显示内置文字标记")
	expect_eq(view._arrow_label.text, ">", "清空皮肤后恢复内置标记")
	expect_false(view._arrow_label.has_theme_font_override("font"), "清空皮肤后没有额外字体引用")
	view.free()


## 展示器把皮肤图标交给各条目视图，并在焦点切换时更新透明度。
func test_presenter_applies_icon_to_focused_and_idle_entries() -> void:
	var texture: ImageTexture = _make_solid_texture(Vector2i(32, 32))
	var style: MenuEntryStyle = _make_icon_style(texture, Vector2(28.0, 28.0))
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = style
	var entries: Array[MenuEntryState] = [
		MenuEntryState.new(&"hero_a", &"button", "剑士"),
		MenuEntryState.new(&"hero_b", &"button", "法师"),
	]
	var session: MenuSession = MenuSession.new(MenuState.new(&"heroes", entries))
	expect_true(session.set_focus(&"hero_a"), "聚焦第一个角色")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "压入角色选择菜单")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.skin = skin
	presenter.bind(stack, null, container)
	var first: MenuEntryViewDefault = presenter.get_view(&"hero_a") as MenuEntryViewDefault
	var second: MenuEntryViewDefault = presenter.get_view(&"hero_b") as MenuEntryViewDefault
	expect_not_null(first, "展示器创建第一个角色视图")
	expect_not_null(second, "展示器创建第二个角色视图")
	if first == null or second == null:
		presenter.unbind()
		presenter.free()
		container.free()
		return
	expect_true(first._focus_icon.visible, "聚焦角色显示图标节点")
	expect_true(second._focus_icon.visible, "未聚焦角色也保留图标占位")
	expect_same(first._focus_icon.texture, texture, "聚焦角色视图收到皮肤纹理")
	expect_eq(first._focus_icon.modulate.a, 1.0, "聚焦角色图标不透明")
	expect_eq(second._focus_icon.modulate.a, 0.0, "未聚焦角色图标透明")
	expect_false(first._arrow_label.visible, "聚焦角色隐藏文字标记")
	expect_false(second._arrow_label.visible, "未聚焦角色也不显示文字标记")
	expect_true(session.set_focus(&"hero_b"), "焦点切换到第二个角色")
	expect_eq(first._focus_icon.modulate.a, 0.0, "旧角色图标变为透明")
	expect_eq(second._focus_icon.modulate.a, 1.0, "新角色图标变为不透明")
	expect_eq(second._focus_icon.get_parent().get_child_count(), 4, "刷新焦点不重复添加图标节点")
	presenter.unbind()
	presenter.free()
	container.free()
