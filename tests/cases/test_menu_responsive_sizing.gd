extends MenuTestCase


##
## 小于内容自然尺寸的默认视图与普通控件回归测试。
##
## 验证尺寸下限只控制外框，不把自然尺寸当作强制最小尺寸。[br]
## 子内容可以大于外框，由视图自身裁剪，不推动父布局或向屏幕外溢出。[br]
## 放大外框后内容重新铺满可用区域，自动摆放仍读取完整自然尺寸。
##


## 等待布局、样式重绘和延迟释放完成。
func _settle(p_frames: int = 4) -> void:
	for _index: int in range(p_frames):
		await (Engine.get_main_loop() as SceneTree).process_frame


## 创建启用面板、明确内边距和正数尺寸下限的共享样式。
func _small_style() -> MenuEntryStyle:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.minimum_size = Vector2(96.0, 32.0)
	style.show_panel = true
	style.show_value = true
	style.padding_left = 12
	style.padding_right = 12
	style.padding_top = 8
	style.padding_bottom = 8
	style.content_separation = 8
	style.name_font_size = 28
	style.value_font_size = 24
	style.marker_min_width = 24.0
	return style


## 默认视图允许外框小于自然尺寸，只裁剪内容并继续报告完整自然尺寸。
func test_default_view_allows_smaller_than_natural_and_clips() -> void:
	var style: MenuEntryStyle = _small_style()
	var view: MenuEntryViewDefault = MenuEntryViewDefault.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.apply_skin_style(style)
	var long_text: String = "一个非常非常非常长的菜单标题与一些额外文字用于测试自然尺寸"
	var long_state: MenuEntryState = MenuEntryState.new(&"long", &"button")
	long_state.metadata[&"label"] = long_text
	long_state.metadata[&"value_text"] = "右侧的较长值文本"
	view.apply_state(long_state)
	await _settle()
	var natural: Vector2 = view.get_natural_size()
	var content_minimum: Vector2 = view._margin.get_combined_minimum_size()
	expect_true(natural.x > 300.0, "长内容自然宽度明显大于样式下限")
	expect_true(natural.x >= content_minimum.x, "自然尺寸包含完整内容，不小于内部排版自然宽度")
	expect_true(view.custom_minimum_size.x <= style.minimum_size.x + 0.01, "外框下限不再被长文本自然宽度抬高")
	expect_true(view.custom_minimum_size.y <= style.minimum_size.y + 0.01, "外框高度下限不再被自然高度抬高")
	expect_true(view.clip_contents, "默认视图启用边界裁剪")
	expect_true(view._content_host is Node2D, "排版容器放在不计入 Control 自然尺寸的 Node2D 宿主内")
	var target: Vector2 = Vector2(112.0, 34.0)
	view.size = target
	await _settle()
	expect_eq(view.size, target, "默认视图实际尺寸可以小于完整内容自然尺寸")
	var insets: Vector4 = view._panel_content_margins()
	expect_eq(view._content_host.position, Vector2.ZERO, "内容宿主从视图原点开始")
	expect_true(
		view._margin.position.distance_to(Vector2(insets.x, insets.y)) < 0.01,
		"排版容器贴合面板内容内边距起点",
	)
	expect_true(content_minimum.x > view.size.x, "较长内容仍保留自然宽度并由外层视图裁掉")
	expect_true(view.get_natural_size().x >= natural.x - 0.01, "缩小外框不会丢失自然尺寸信息")
	# 换成短内容，外框仍保留同一尺寸；排版容器应跟随外框重新铺满。
	var short_state: MenuEntryState = MenuEntryState.new(&"short", &"button", "短")
	short_state.metadata[&"label"] = "短"
	view.apply_state(short_state)
	var grown: Vector2 = Vector2(500.0, 100.0)
	view.size = grown
	await _settle()
	var available: Vector2 = Vector2(grown.x - insets.x - insets.z, grown.y - insets.y - insets.w)
	_expect_vector_close(view.size, grown, "默认视图放大后跟随外框尺寸")
	_expect_vector_close(view._margin.size, available, "排版容器在外框放大后铺满全部可用区域")
	view.queue_free()
	await _settle(2)


## 普通控件适配器允许外框小于原生自然尺寸，原始控件保持不变。
func test_control_view_allows_smaller_than_native_and_clips() -> void:
	var style: MenuEntryStyle = _small_style()
	var view: MenuEntryViewControl = MenuEntryViewControl.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_focus_marker = false
	var button: Button = Button.new()
	button.text = "一个很长很长的普通 Button 文本内容用于测试适配视图裁切"
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(360.0, 72.0)
	view.set_content_control(button)
	view.apply_skin_style(style)
	view.apply_state(MenuEntryState.new(&"entry", &"button", "Long"))
	await _settle()
	var natural: Vector2 = view.get_natural_size()
	var native_minimum: Vector2 = button.get_combined_minimum_size()
	expect_true(native_minimum.x >= 360.0 and native_minimum.y >= 72.0, "普通 Button 保留自己的自然最小尺寸")
	expect_true(natural.x >= native_minimum.x, "控件适配器自然尺寸包含原始控件完整大小")
	expect_true(natural.y >= native_minimum.y, "控件适配器自然高度包含原始控件完整高度")
	expect_eq(view.get_content_control(), button, "原始 Button 仍由适配器管理")
	expect_true(view.clip_contents, "控件适配器启用边界裁剪")
	expect_true(view.custom_minimum_size.x <= style.minimum_size.x + 0.01, "控件适配器外框下限不再包含 Button 自然宽度")
	expect_true(view.custom_minimum_size.y <= style.minimum_size.y + 0.01, "控件适配器外框下限不再包含 Button 自然高度")
	var target: Vector2 = Vector2(96.0, 34.0)
	view.size = target
	await _settle()
	expect_eq(view.size, target, "控件适配器可以实际缩到比原始 Button 更小")
	expect_eq(button.position, Vector2(12.0, 8.0), "原始控件从缩放后的内边距起点开始布局")
	expect_true(button.size.x >= native_minimum.x, "原始控件的自身尺寸不会被强制改小")
	expect_true(button.position.x + button.size.x > view.size.x, "原始控件超出外框的部分由裁剪隐藏而非被挤变形")
	# 换短内容后恢复正常铺满，验证之前的缩小未遗留最小尺寸或偏移。
	button.text = "短"
	button.custom_minimum_size = Vector2.ZERO
	style.show_panel = true
	var grown: Vector2 = Vector2(500.0, 120.0)
	view.size = grown
	view.apply_skin_style(style)
	await _settle()
	expect_eq(view.size, grown, "控件适配器外框放大后保持目标尺寸")
	expect_eq(button.position, Vector2(12.0, 8.0), "恢复后原始控件仍贴齐适配器内边距")
	expect_eq(button.size, Vector2(476.0, 104.0), "恢复后原始控件重新铺满适配器可用区域")
	expect_true(view.get_natural_size().x > button.get_combined_minimum_size().x, "恢复后自然尺寸仍计入适配器内边距")
	view.queue_free()
	await _settle(2)


## 浮点向量近似相等断言，避免不同字体或布局取整造成微小误差。
func _expect_vector_close(p_actual: Vector2, p_expected: Vector2, p_message: String) -> void:
	expect_true(
		p_actual.distance_to(p_expected) < 0.01,
		"%s（期望：%s，实际：%s）" % [p_message, str(p_expected), str(p_actual)],
	)


## 直接设置的最小尺寸属于调用方：重复同步样式、焦点和限制不能把它还原或逐帧改写。
func test_default_view_external_minimum_size_survives_style_refresh() -> void:
	var style: MenuEntryStyle = _small_style()
	var view: MenuEntryViewDefault = MenuEntryViewDefault.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.apply_state(MenuEntryState.new(&"entry", &"button", "Entry"))
	view.apply_skin_style(style)
	expect_eq(view.custom_minimum_size, Vector2(96.0, 32.0), "前置：样式提供基础最小尺寸。")
	view.custom_minimum_size = Vector2(0.0, 52.0)
	# 展示器每次收到会话 changed 都会重送同一份样式和限制；模拟连续刷新与焦点切换。
	for _index: int in range(3):
		view.apply_skin_style(style)
		view.set_focused(_index % 2 == 0)
		view.apply_control_size_limits(Vector2.ZERO, Vector2.ZERO)
		expect_eq(view.custom_minimum_size, Vector2(0.0, 52.0), "重复同步样式不能覆盖外部最小尺寸。")
	# 控件限制仍须生效，但短时夹紧不能吃掉原始覆盖值。
	view.apply_control_size_limits(Vector2(100.0, 40.0), Vector2.ZERO)
	expect_eq(view.custom_minimum_size, Vector2(100.0, 52.0), "外部覆盖仍应服从全局最小尺寸。")
	view.apply_control_size_limits(Vector2(80.0, 0.0), Vector2.ZERO)
	expect_eq(view.custom_minimum_size, Vector2(80.0, 52.0), "降低限制后应回到外部原始高度并服从新下限。")
	view.apply_skin_style(null)
	expect_eq(view.custom_minimum_size, Vector2(80.0, 52.0), "取消皮肤不能把外部最小尺寸恢复为内置高度。")
	view.apply_control_size_limits(Vector2.ZERO, Vector2.ZERO)
	expect_eq(view.custom_minimum_size, Vector2(0.0, 52.0), "外部宽度为零、高度 52 应原样保持。")
	style.minimum_size = Vector2(150.0, 64.0)
	view.apply_skin_style(style)
	expect_eq(view.custom_minimum_size, Vector2(0.0, 52.0), "样式原位修改后重送，仍不能覆盖显式外部尺寸。")
	view.clear_minimum_size_override()
	expect_eq(view.custom_minimum_size, Vector2(150.0, 64.0), "显式清除后应重新采用当前样式的最小尺寸。")
	view.apply_skin_style(null)
	expect_eq(view.custom_minimum_size, Vector2(420.0, 56.0), "清除后的视图继续随样式恢复内置尺寸。")
	view.queue_free()


## 普通控件适配器与默认视图遵守同一覆盖规则，重复样式同步不产生尺寸抖动。
func test_control_view_external_minimum_size_survives_style_refresh() -> void:
	var style: MenuEntryStyle = _small_style()
	var view: MenuEntryViewControl = MenuEntryViewControl.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_focus_marker = false
	var button: Button = Button.new()
	button.text = "Native Button"
	view.set_content_control(button)
	view.apply_state(MenuEntryState.new(&"entry", &"button", "Long label"))
	view.apply_skin_style(style)
	view.custom_minimum_size = Vector2(40.0, 36.0)
	for _index: int in range(3):
		view.apply_skin_style(style)
		view.set_focused(_index % 2 == 0)
		view.apply_control_size_limits(Vector2.ZERO, Vector2.ZERO)
		expect_eq(view.custom_minimum_size, Vector2(40.0, 36.0), "适配器重复刷新不能覆盖外部最小尺寸。")
	view.apply_control_size_limits(Vector2(60.0, 50.0), Vector2(120.0, 80.0))
	expect_eq(view.custom_minimum_size, Vector2(60.0, 50.0), "适配器外部覆盖仍应服从全局最小尺寸。")
	view.apply_control_size_limits(Vector2(20.0, 20.0), Vector2.ZERO)
	expect_eq(view.custom_minimum_size, Vector2(40.0, 36.0), "适配器降低限制后应恢复原始外部覆盖。")
	view.apply_control_size_limits(Vector2.ZERO, Vector2(32.0, 30.0))
	expect_eq(view.custom_minimum_size, Vector2(32.0, 30.0), "适配器最大尺寸仍优先约束外部覆盖。")
	view.apply_control_size_limits(Vector2.ZERO, Vector2.ZERO)
	expect_eq(view.custom_minimum_size, Vector2(40.0, 36.0), "取消上限后应恢复外部原始尺寸。")
	view.apply_skin_style(null)
	expect_eq(view.custom_minimum_size, Vector2(40.0, 36.0), "取消适配器皮肤不能覆盖外部最小尺寸。")
	view.clear_minimum_size_override()
	expect_eq(view.custom_minimum_size, Vector2.ZERO, "适配器清除覆盖后应回到无限制样式的基础值。")
	view.apply_control_size_limits(Vector2(60.0, 50.0), Vector2.ZERO)
	expect_eq(view.custom_minimum_size, Vector2(60.0, 50.0), "清除后由全局与局部控件限制继续管理尺寸。")
	view.queue_free()
