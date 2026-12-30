extends MenuTestCase


##
## 原生控件视图、对外信号和真实菜单装配的回归测试。
##


## 构造带标题的原生控件条目。
func _make_state(
	p_kind: StringName,
	p_value: Variant,
	p_label: String,
	p_enabled: bool = true,
) -> MenuEntryState:
	var entry: MenuEntryState = MenuEntryState.new(&"control", p_kind, p_value)
	entry.metadata[&"label"] = p_label
	entry.is_enabled = p_enabled
	return entry


## 在独立容器中挂载并配置原生条目视图。
func _mount_view(
	p_kind: StringName,
	p_value: Variant,
	p_label: String = "选项",
) -> MenuEntryViewNative:
	var container: Control = Control.new()
	container.size = Vector2(720.0, 260.0)
	(Engine.get_main_loop() as SceneTree).root.add_child(container)
	var view: MenuEntryViewNative = MenuEntryViewNative.new()
	container.add_child(view)
	view.position = Vector2.ZERO
	view.size = Vector2(680.0, 180.0)
	view.configure(p_kind)
	view.apply_state(_make_state(p_kind, p_value, p_label))
	await _wait_frames(2)
	return view


## 释放承载视图的测试容器并等待场景树清理。
func _unmount_view(p_view: Control) -> void:
	var container: Node = p_view.get_parent()
	container.queue_free()
	await _wait_frames(2)


## 等待指定数量的场景树处理帧。
func _wait_frames(p_count: int = 2) -> void:
	for index: int in range(p_count):
		await (Engine.get_main_loop() as SceneTree).process_frame


## 向根视口派发一次按下和释放的真实键盘事件。
func _press_key(p_keycode: Key) -> void:
	var down: InputEventKey = InputEventKey.new()
	down.keycode = p_keycode
	down.physical_keycode = p_keycode
	down.pressed = true
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.push_input(down)
	await tree.process_frame
	var up: InputEventKey = down.duplicate() as InputEventKey
	up.pressed = false
	tree.root.push_input(up)
	await tree.process_frame


## 向当前原生输入焦点逐字派发文本事件。
func _type_text(p_text: String) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for index: int in range(p_text.length()):
		var down: InputEventKey = InputEventKey.new()
		down.unicode = p_text.unicode_at(index)
		down.pressed = true
		tree.root.push_input(down)
		await tree.process_frame
		var up: InputEventKey = down.duplicate() as InputEventKey
		up.pressed = false
		tree.root.push_input(up)
		await tree.process_frame


## 复选框在状态、原生信号和键盘焦点之间保持双向一致。
func test_check_box_round_trip_and_focus() -> void:
	var view: MenuEntryViewNative = await _mount_view(&"check_box", false, "显示提示")
	var native: CheckBox = view.get_native_control() as CheckBox
	expect_true(native != null, "复选框应创建真实 CheckBox")
	var observed: Array[bool] = []
	native.toggled.connect(func(p_pressed: bool) -> void: observed.append(p_pressed))
	expect_eq(view.get_native_value(), false, "初始值来自条目状态")
	var state: MenuEntryState = _make_state(&"check_box", false, "显示提示")
	view.apply_state(state)
	expect_false(native.text.is_empty(), "标题应传给原生控件")
	native.button_pressed = true
	expect_eq(observed, [true] as Array[bool], "用户切换只发出一次真实值")
	expect_eq(view.get_native_value(), true, "读取值应反映控件内容")
	state.value = false
	view.apply_state(state)
	expect_false(view.get_native_value() as bool, "外部写回应恢复状态值")
	expect_eq(observed.size(), 1, "外部写回不能回声用户信号")
	view.set_focused(true)
	await _wait_frames(3)
	expect_true(view.has_native_focus(), "焦点应进入原生复选框")
	expect_true(native.has_focus(), "真实控件持有焦点")
	view.set_enabled(false)
	await _wait_frames(2)
	expect_false(view.has_native_focus(), "禁用后释放焦点")
	expect_true(native.disabled, "禁用状态传给原生控件")
	await _unmount_view(view)


## 开关按钮同样支持布尔值写回与键盘切换。
func test_check_button_round_trip_and_focus() -> void:
	var view: MenuEntryViewNative = await _mount_view(&"check_button", true, "背景音乐")
	var native: CheckButton = view.get_native_control() as CheckButton
	expect_true(native != null, "开关应创建真实 CheckButton")
	var observed: Array[bool] = []
	native.toggled.connect(func(p_pressed: bool) -> void: observed.append(p_pressed))
	expect_eq(view.get_native_value(), true, "开关读取布尔值")
	native.button_pressed = false
	expect_eq(observed, [false] as Array[bool], "点击开关发出真实 bool")
	var state: MenuEntryState = _make_state(&"toggle", false, "背景音乐")
	view.apply_state(state)
	expect_false(view.get_native_value() as bool, "toggle 别名保持 CheckButton 并更新值")
	view.set_focused(true)
	await _wait_frames(3)
	expect_true(native.has_focus(), "开关可获得键盘焦点")
	await _press_key(KEY_SPACE)
	expect_true(view.get_native_value() as bool, "空格切换原生开关并发出新值")
	expect_eq(observed.size(), 2, "用户输入每次只发出一个信号")
	await _unmount_view(view)


## 下拉框选择同步到条目，选项更新不会破坏菜单焦点。
func test_option_button_selection_and_focus() -> void:
	var view: MenuEntryViewNative = await _mount_view(&"option_button", 1, "画质")
	var native: OptionButton = view.get_native_control() as OptionButton
	expect_true(native != null, "下拉应创建真实 OptionButton")
	expect_eq(native.item_count, 3, "默认提供三项可替换选项")
	expect_eq(native.selected, 1, "选中索引来自条目状态")
	expect_eq(view.get_native_value(), 1, "读取整数索引而非 BaseButton 布尔值")
	var observed: Array[int] = []
	native.item_selected.connect(func(p_index: int) -> void: observed.append(p_index))
	native.select(2)
	native.item_selected.emit(2)
	expect_eq(observed, [2] as Array[int], "选择回调收到整数索引")
	expect_eq(view.get_native_value(), 2, "读取更新后的索引")
	view.set_focused(true)
	await _wait_frames(3)
	expect_true(native.has_focus(), "下拉可获得焦点")
	view.set_enabled(false)
	await _wait_frames(2)
	expect_true(native.disabled, "禁用下拉")
	expect_false(native.has_focus(), "禁用释放焦点")
	await _unmount_view(view)


## 滑条响应方向键、暴露范围并区分用户输入和外部设置。
func test_slider_value_keyboard_and_external_update() -> void:
	var view: MenuEntryViewNative = await _mount_view(&"slider", 40.0, "主音量")
	var native: HSlider = view.get_native_control() as HSlider
	expect_true(native != null, "滑条应创建真实 HSlider")
	var observed: Array[float] = []
	native.value_changed.connect(func(p_value: float) -> void: observed.append(p_value))
	native.value = 75.0
	expect_eq(observed, [75.0] as Array[float], "用户改值发出一次 float")
	expect_eq(view.get_native_value(), 75.0, "读取滑条数值")
	var state: MenuEntryState = _make_state(&"slider", 40.0, "主音量")
	view.apply_state(state)
	expect_eq(view.get_native_value(), 40.0, "外部写回状态值")
	expect_eq(observed.size(), 1, "外部写回不再次发射")
	native.grab_focus()
	await _wait_frames(3)
	expect_true(view.has_native_focus(), "滑条持有焦点")
	await _press_key(KEY_RIGHT)
	expect_true(view.get_native_value() as float > 40.0, "右方向键由原生滑条增加数值")
	await _press_key(KEY_ESCAPE)
	await _wait_frames(2)
	expect_false(view.has_native_focus(), "Escape 交还焦点")
	view.set_enabled(false)
	await _wait_frames(2)
	expect_false(native.editable, "禁用后原生滑条不可编辑")
	await _unmount_view(view)


## 数值框响应增减输入并把结果写回条目。
func test_spin_box_value_and_focus() -> void:
	var view: MenuEntryViewNative = await _mount_view(&"spin_box", 25.0, "数量")
	var native: SpinBox = view.get_native_control() as SpinBox
	expect_true(native != null, "数值框应创建真实 SpinBox")
	var observed: Array[float] = []
	native.value_changed.connect(func(p_value: float) -> void: observed.append(p_value))
	native.value = 60.0
	expect_eq(observed, [60.0] as Array[float], "用户改值发出一次 float")
	expect_eq(view.get_native_value(), 60.0, "读取数值框")
	var state: MenuEntryState = _make_state(&"spin_box", 25.0, "数量")
	view.apply_state(state)
	expect_eq(view.get_native_value(), 25.0, "外部写回状态值")
	expect_eq(observed.size(), 1, "外部写回不发射")
	view.set_focused(true)
	await _wait_frames(3)
	expect_true(view.has_native_focus(), "数值框可获得焦点")
	view.set_focused(false)
	await _wait_frames(2)
	expect_false(view.has_native_focus(), "失去焦点后释放数值框")
	state.is_enabled = false
	view.apply_state(state)
	expect_false((native.get_line_edit() as LineEdit).editable, "禁用状态传给内部输入框")
	await _unmount_view(view)


## 进度条获得焦点后用方向键、翻页键、首尾键按步长调值并写回状态。
func test_progress_bar_keyboard_edits_value() -> void:
	var view: MenuEntryViewNative = await _mount_view(&"progress_bar", 66.0, "进度")
	var native: ProgressBar = view.get_native_control() as ProgressBar
	expect_true(native != null, "进度应创建真实 ProgressBar")
	expect_eq(view.get_native_value(), 66.0, "进度值来自状态")
	expect_eq(native.focus_mode, Control.FOCUS_ALL, "进度条可以进入菜单焦点")
	var observed: Array[Variant] = []
	view.native_value_changed.connect(
		func(p_value: Variant) -> void: observed.append(p_value)
	)
	view.set_focused(true)
	await _wait_frames(3)
	expect_true(view.has_native_focus(), "进度条作为原生控件持有焦点")
	await _press_key(KEY_RIGHT)
	expect_eq(native.value, 67.0, "右方向键按步长加一")
	expect_eq(observed.back(), 67.0, "键盘调值写回状态")
	await _press_key(KEY_DOWN)
	expect_eq(native.value, 66.0, "下方向键按步长减一")
	await _press_key(KEY_PAGEUP)
	expect_eq(native.value, 76.0, "上翻页按十个步长调值")
	await _press_key(KEY_END)
	expect_eq(native.value, 100.0, "End 直达最大值")
	var observed_count: int = observed.size()
	await _press_key(KEY_RIGHT)
	expect_eq(native.value, 100.0, "最大值处不越界")
	expect_eq(observed.size(), observed_count, "到达边界不重复发出值变化")
	await _press_key(KEY_HOME)
	expect_eq(native.value, 0.0, "Home 直达最小值")
	await _press_key(KEY_PAGEDOWN)
	expect_eq(native.value, 0.0, "最小值处不越界")
	var state: MenuEntryState = _make_state(&"progress_bar", 80.0, "进度")
	observed_count = observed.size()
	view.apply_state(state)
	expect_eq(view.get_native_value(), 80.0, "外部状态仍可更新进度")
	expect_eq(observed.size(), observed_count, "外部状态写回不误报用户编辑")
	view.set_focused(false)
	await _wait_frames(2)
	state.is_enabled = false
	view.apply_state(state)
	view.set_focused(true)
	await _wait_frames(2)
	await _press_key(KEY_RIGHT)
	expect_eq(native.value, 80.0, "禁用条目持有焦点也不能被键盘改值")
	await _unmount_view(view)


## 进度条可点击、拖动、滚轮调值，关闭指针和禁用时不改值。
func test_progress_bar_pointer_edits_value() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = Vector2i(1280, 960)
	var view: MenuEntryViewNative = await _mount_view(&"progress_bar", 50.0, "进度")
	var native: ProgressBar = view.get_native_control() as ProgressBar
	view.set_pointer_input_enabled(true)
	expect_eq(native.mouse_filter, Control.MOUSE_FILTER_STOP, "开启指针后恢复进度条可点击过滤器")
	view.set_focused(true)
	await _wait_frames(3)
	var rect: Rect2 = native.get_global_rect()
	expect_true(rect.size.x > 20.0, "进度条拥有足够宽的可见轨道")
	var quarter: Vector2 = Vector2(rect.position.x + rect.size.x * 0.25, rect.get_center().y)
	await _move_pointer_to(quarter)
	await _click_window_point(quarter)
	expect_true(absf(native.value - 25.0) < 0.01, "左键点击四分之一轨道跳到该值")
	var three_quarters: Vector2 = Vector2(
		rect.position.x + rect.size.x * 0.75,
		rect.get_center().y
	)
	await _drag_window_points(quarter, three_quarters)
	expect_true(absf(native.value - 75.0) < 0.01, "按住左键拖动进度条跟随指针")
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.position = three_quarters
	wheel.global_position = three_quarters
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	(Engine.get_main_loop() as SceneTree).root.push_input(wheel)
	await _wait_frames(2)
	expect_eq(native.value, 76.0, "滚轮按步长调值")
	var state: MenuEntryState = _make_state(&"progress_bar", 50.0, "进度")
	state.is_enabled = false
	view.apply_state(state)
	await _click_window_point(quarter)
	expect_eq(native.value, 50.0, "禁用条目不响应鼠标")
	state.is_enabled = true
	view.apply_state(state)
	view.set_pointer_input_enabled(false)
	await _click_window_point(quarter)
	expect_eq(native.value, 50.0, "菜单关闭鼠标输入后不响应点击")
	await _unmount_view(view)
	tree.root.size = original_root_size


## 单行输入同步文本，取消键交还焦点并播放取消音。
func test_line_edit_value_focus_and_escape() -> void:
	var view: MenuEntryViewNative = await _mount_view(&"line_edit", "初始名", "角色名")
	var native: LineEdit = view.get_native_control() as LineEdit
	expect_true(native != null, "单行输入应创建真实 LineEdit")
	expect_eq(native.text, "初始名", "文字来自条目状态")
	expect_false(native.placeholder_text.is_empty(), "标题传给占位提示")
	var observed: Array[String] = []
	native.text_changed.connect(func(p_text: String) -> void: observed.append(p_text))
	view.set_focused(true)
	await _wait_frames(3)
	expect_true(view.has_native_focus(), "单行输入持有焦点")
	await _type_text("新")
	expect_eq(observed.size(), 1, "输入回调收到一次字符串变化")
	expect_eq(observed[0], native.text, "回调文本与原生控件一致")
	expect_ne(native.text, "初始名", "键盘输入实际修改文本")
	expect_eq(view.get_native_value(), native.text, "读取当前文本")
	var state: MenuEntryState = _make_state(&"line_edit", "初始名", "角色名")
	view.apply_state(state)
	expect_eq(view.get_native_value(), "初始名", "外部写回恢复文本")
	expect_eq(observed.size(), 1, "外部写回不发射输入信号")
	await _press_key(KEY_RIGHT)
	expect_true(view.has_native_focus(), "方向键留在输入框内移动光标")
	await _press_key(KEY_ESCAPE)
	await _wait_frames(2)
	expect_false(view.has_native_focus(), "Escape 退出输入")
	view.set_enabled(false)
	await _wait_frames(2)
	expect_false(native.editable, "禁用后输入框只读")
	await _unmount_view(view)


## 多行输入同步文本，取消键交还焦点并播放取消音。
func test_text_edit_value_focus_and_escape() -> void:
	var view: MenuEntryViewNative = await _mount_view(&"text_edit", "第一行\n第二行", "备注")
	var native: TextEdit = view.get_native_control() as TextEdit
	expect_true(native != null, "多行输入应创建真实 TextEdit")
	expect_eq(native.text, "第一行\n第二行", "多行文字来自条目状态")
	expect_false(native.placeholder_text.is_empty(), "标题传给多行占位提示")
	var observed: Array[String] = []
	native.text_changed.connect(func() -> void: observed.append(native.text))
	var initial_text: String = native.text
	view.set_focused(true)
	await _wait_frames(3)
	expect_true(view.has_native_focus(), "多行输入持有焦点")
	await _type_text("新")
	expect_eq(observed.size(), 1, "多行回调收到一次字符串变化")
	expect_eq(observed[0], native.text, "多行回调收到完整字符串")
	expect_eq(native.text.length(), initial_text.length() + 1, "键盘输入增加多行文本")
	expect_eq(view.get_native_value(), native.text, "读取多行文本")
	var state: MenuEntryState = _make_state(&"text_edit", "第一行\n第二行", "备注")
	view.apply_state(state)
	expect_eq(view.get_native_value(), "第一行\n第二行", "外部写回多行文本")
	expect_eq(observed.size(), 1, "外部写回不多发信号")
	await _press_key(KEY_RIGHT)
	expect_true(view.has_native_focus(), "方向键留给多行编辑器")
	await _press_key(KEY_ESCAPE)
	await _wait_frames(2)
	expect_false(view.has_native_focus(), "Escape 退出多行输入")
	view.set_enabled(false)
	await _wait_frames(2)
	expect_false(native.editable, "禁用后多行编辑器只读")
	await _unmount_view(view)


## 新快照可以安全替换原生控件种类并保留可用值。
func test_apply_state_switches_native_kind() -> void:
	var view: MenuEntryViewNative = await _mount_view(&"check_box", true, "混合条目")
	expect_true(view.get_native_control() is CheckBox, "初始为复选框")
	view.apply_state(_make_state(&"slider", 30.0, "混合条目"))
	await _wait_frames(2)
	expect_true(view.get_native_control() is HSlider, "状态切为滑条时重建原生控件")
	expect_eq(view.get_native_value(), 30.0, "新控件接收同一状态的数值")
	view.apply_state(_make_state(&"choice", 2, "混合条目"))
	await _wait_frames(2)
	expect_true(view.get_native_control() is OptionButton, "choice 别名创建下拉")
	expect_eq(view.get_native_value(), 2, "新下拉接收同一状态的索引")
	view.apply_state(_make_state(&"check_button", false, "混合条目"))
	await _wait_frames(2)
	expect_true(view.get_native_control() is CheckButton, "再次切换创建开关")
	await _unmount_view(view)


## 同一种类的多个控件各自保存值，不共享输入状态。
func test_grouped_controls_keep_independent_values() -> void:
	var first: MenuEntryViewNative = await _mount_view(&"check_box", true, "提醒")
	var second: MenuEntryViewNative = await _mount_view(&"slider", 20.0, "音量")
	var third: MenuEntryViewNative = await _mount_view(&"option_button", 0, "难度")
	(second.get_native_control() as HSlider).value = 65.0
	(first.get_native_control() as CheckBox).button_pressed = false
	(third.get_native_control() as OptionButton).select(2)
	expect_eq(first.get_native_value(), false, "分组内各条目保留自己的布尔值")
	expect_eq(second.get_native_value(), 65.0, "滑条不串写其它条目")
	expect_eq(third.get_native_value(), 2, "下拉不串写其它条目")
	await _unmount_view(first)
	await _unmount_view(second)
	await _unmount_view(third)


## 建立由真实展示器创建原生视图的菜单，并加入根窗口以接收键盘输入。
func _handle_native_integration_action(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	return MenuResult.submitted(p_entry.id)


## 装配使用原生视图场景的真实输入、展示和会话链路。
func _create_presented_native_menu(
	p_entries: Array[MenuEntryState],
	p_sound: MenuSound,
	p_mouse_enabled: bool = true,
) -> MenuController:
	var controller: MenuController = MenuController.new()
	controller.name = &"NativeIntegrationController"
	controller.auto_setup = false
	var router: MenuInputRouter = MenuInputRouter.new()
	router.name = &"Router"
	router.mouse_input_enabled = p_mouse_enabled
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.name = &"Presenter"
	var container: VBoxContainer = VBoxContainer.new()
	container.name = &"NativeViews"
	container.position = Vector2.ZERO
	container.size = Vector2(720.0, 900.0)
	presenter.view_container = container
	presenter.entry_view_scene = load(
		"res://addons/menu_box/nodes/views/menu_entry_view_native.tscn"
	) as PackedScene
	var skin: MenuSkin = MenuSkin.new()
	var blue_skin: MenuSkin = load(
		"res://addons/menu_box/resources/menu_skins/blue.tres"
	) as MenuSkin
	var style: MenuEntryStyle = blue_skin.default_style.duplicate(true) as MenuEntryStyle
	style.sound = p_sound
	skin.default_style = style
	presenter.skin = skin
	controller.add_child(router)
	controller.add_child(presenter)
	controller.add_child(container)
	controller.router = router
	controller.presenter = presenter
	(Engine.get_main_loop() as SceneTree).root.add_child(controller)
	expect_true(controller.setup(), "原生集成控制器可以完成装配")
	for entry: MenuEntryState in p_entries:
		var id: StringName = entry.id
		expect_true(
			controller.context.register_action(
				id,
				_handle_native_integration_action
			),
			"原生集成测试可以注册动作"
		)
	var state: MenuState = MenuState.new(&"native_form", p_entries)
	expect_true(state.set_focus(p_entries[0].id), "原生菜单默认聚焦第一个条目")
	expect_true(controller.stack.push_session(MenuSession.new(state)), "原生菜单会话压栈成功")
	return controller


## 展示器把原生控件的真实用户改变写回会话，外部写回和声音互不串扰。
func test_presented_native_values_focus_and_feedback() -> void:
	var confirm_stream: AudioStreamWAV = _create_test_stream(440.0)
	var cancel_stream: AudioStreamWAV = _create_test_stream(660.0)
	var sound: MenuSound = MenuSound.new()
	sound.confirm_sound = confirm_stream
	sound.cancel_sound = cancel_stream
	var check_entry: MenuEntryState = _make_state(&"check_box", false, "显示提示")
	check_entry.id = &"remember"
	var entries: Array[MenuEntryState] = [check_entry]
	var slider_entry: MenuEntryState = _make_state(&"slider", 40.0, "主音量")
	slider_entry.id = &"volume"
	var name_entry: MenuEntryState = _make_state(&"line_edit", "旧名字", "角色名")
	name_entry.id = &"name"
	entries.append(slider_entry)
	entries.append(name_entry)
	var controller: MenuController = _create_presented_native_menu(entries, sound)
	await _wait_frames(3)
	var check_view: MenuEntryViewNative = controller.presenter.get_view(
		&"remember"
	) as MenuEntryViewNative
	var slider_view: MenuEntryViewNative = controller.presenter.get_view(
		&"volume"
	) as MenuEntryViewNative
	var name_view: MenuEntryViewNative = controller.presenter.get_view(&"name") as MenuEntryViewNative
	expect_not_null(check_view, "entry_view_scene 创建真实原生复选框视图")
	expect_not_null(slider_view, "entry_view_scene 创建真实原生滑条视图")
	expect_not_null(name_view, "entry_view_scene 创建真实原生输入框视图")
	if check_view == null or slider_view == null or name_view == null:
		controller.queue_free()
		await _wait_frames(2)
		return
	var session: MenuSession = controller.stack.get_active_session()
	var check_native: CheckBox = check_view.get_native_control() as CheckBox
	var slider_native: HSlider = slider_view.get_native_control() as HSlider
	var name_native: LineEdit = name_view.get_native_control() as LineEdit
	expect_not_null(check_native, "原生视图嵌入真实 CheckBox")
	expect_not_null(slider_native, "原生视图嵌入真实 HSlider")
	expect_not_null(name_native, "原生视图嵌入真实 LineEdit")
	if check_native == null or slider_native == null or name_native == null:
		controller.queue_free()
		await _wait_frames(2)
		return
	var check_player: AudioStreamPlayer = check_view.get_feedback_player()
	var slider_player: AudioStreamPlayer = slider_view.get_feedback_player()
	var name_player: AudioStreamPlayer = name_view.get_feedback_player()
	expect_false(check_native.button_pressed, "真实复选框初始值与条目一致")
	check_native.button_pressed = true
	expect_eq(session.state.find_entry(&"remember").value, true, "用户切换复选框写回同一会话")
	expect_null(check_player.stream, "改值本身不播放确认提示音")
	check_player.stop()
	check_player.stream = null
	await _press_key(KEY_SPACE)
	expect_eq(session.state.find_entry(&"remember").value, false, "空格操作真实复选框并写回条目")
	expect_same(check_player.stream, confirm_stream, "复选框键盘确认由自己的视图播放确认音")
	expect_null(slider_player.stream, "复选框发声不串到滑条视图")
	expect_null(name_player.stream, "复选框发声不串到输入框视图")
	check_player.stop()
	check_player.stream = null
	expect_true(controller.router.focus_entry(&"volume"), "焦点路由可以切换到原生滑条")
	await _wait_frames(3)
	expect_true(slider_native.has_focus(), "菜单焦点同步到真实 HSlider")
	var before: float = session.state.find_entry(&"volume").value as float
	slider_player.stop()
	slider_player.stream = null
	await _press_key(KEY_RIGHT)
	expect_true(slider_native.value > before, "右方向键由真实滑条自行增值")
	expect_eq(session.state.find_entry(&"volume").value, slider_native.value, "滑条用户改值写回会话")
	expect_same(slider_player.stream, confirm_stream, "滑条方向键操作播放确认音")
	slider_player.stop()
	slider_player.stream = null
	slider_native.value = 82.0
	expect_eq(session.state.find_entry(&"volume").value, 82.0, "原生滑条改值即时写回")
	expect_null(slider_player.stream, "只有值变化不播放提示音")
	expect_true(controller.router.focus_entry(&"name"), "焦点路由可以切换到原生输入框")
	await _wait_frames(3)
	expect_true(name_native.has_focus(), "真实 LineEdit 接收菜单焦点")
	name_player.stop()
	name_player.stream = null
	await _type_text("新")
	expect_eq(session.state.find_entry(&"name").value, name_native.text, "单行输入内容写回会话")
	expect_null(name_player.stream, "文本输入不播放确认提示音")
	await _press_key(KEY_ESCAPE)
	await _wait_frames(2)
	expect_false(name_native.has_focus(), "Escape 退出原生输入并交还控件焦点")
	expect_same(name_player.stream, cancel_stream, "Escape 由当前原生视图播放取消音")
	expect_null(check_player.stream, "其它视图不会重播此前的确认音")
	expect_false(check_player.playing, "其它视图不会干扰当前取消音")
	expect_true(name_player.playing, "取消音由获得过焦点的原生输入视图播放")
	controller.queue_free()
	await _wait_frames(2)


## 鼠标开关默认关闭。关与开会同步拦截、恢复真实原生控件，键盘路径不受影响。
func test_native_pointer_policy_defaults_off_and_restores_real_controls() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = Vector2i(1152, 648)
	var check_entry: MenuEntryState = _make_state(&"check_box", false, "鼠标切换")
	check_entry.id = &"pointer_toggle"
	var slider_entry: MenuEntryState = _make_state(&"slider", 30.0, "鼠标悬停")
	slider_entry.id = &"pointer_slider"
	var entries: Array[MenuEntryState] = [check_entry, slider_entry]
	var controller: MenuController = _create_presented_native_menu(entries, null, false)
	await _wait_frames(4)
	var check_view: MenuEntryViewNative = controller.presenter.get_view(
		&"pointer_toggle"
	) as MenuEntryViewNative
	var slider_view: MenuEntryViewNative = controller.presenter.get_view(
		&"pointer_slider"
	) as MenuEntryViewNative
	expect_not_null(check_view, "默认关闭时不阻止创建真实复选框")
	expect_not_null(slider_view, "默认关闭时不阻止创建真实滑条")
	if check_view == null or slider_view == null:
		controller.queue_free()
		await _wait_frames(2)
		tree.root.size = original_root_size
		return
	var check_native: CheckBox = check_view.get_native_control() as CheckBox
	var slider_native: HSlider = slider_view.get_native_control() as HSlider
	var session: MenuSession = controller.stack.get_active_session()
	expect_false(controller.router.mouse_input_enabled, "路由器的鼠标操作默认关闭")
	expect_true(controller.router.enabled, "路由器的原生控件交互默认启用")
	expect_eq(session.state.focus_id, &"pointer_toggle", "键盘初始焦点仍是首项")
	expect_eq(check_native.mouse_filter, Control.MOUSE_FILTER_IGNORE, "默认关闭时复选框忽略鼠标")
	expect_eq(slider_native.mouse_filter, Control.MOUSE_FILTER_IGNORE, "默认关闭时滑条忽略鼠标")
	var check_point: Vector2 = check_native.get_global_rect().get_center()
	var slider_point: Vector2 = slider_native.get_global_rect().get_center()
	await _move_pointer_to(slider_point)
	expect_eq(session.state.focus_id, &"pointer_toggle", "关闭时鼠标悬停不改变菜单焦点")
	await _click_window_point(check_point)
	expect_false(check_native.button_pressed, "关闭时真实鼠标点击不切换控件")
	expect_eq(session.state.find_entry(&"pointer_toggle").value, false, "关闭时点击不改写会话值")
	await _press_key(KEY_SPACE)
	expect_true(
		check_view.get_feedback_player().stream != null or check_native.button_pressed,
		"关闭鼠标时键盘空格仍驱动原生控件"
	)
	expect_true(check_native.button_pressed, "键盘空格切换真实复选框")
	expect_eq(session.state.find_entry(&"pointer_toggle").value, true, "键盘切换仍写回会话")
	controller.router.mouse_input_enabled = true
	await _wait_frames(2)
	expect_eq(check_native.mouse_filter, Control.MOUSE_FILTER_STOP, "重新启用鼠标恢复复选框原有过滤设置")
	expect_eq(slider_native.mouse_filter, Control.MOUSE_FILTER_STOP, "重新启用鼠标恢复滑条原有过滤设置")
	await _move_pointer_to(slider_point)
	expect_eq(session.state.focus_id, &"pointer_slider", "启用后悬停滑条同步菜单焦点")
	await _click_window_point(check_point)
	expect_false(check_native.button_pressed, "启用后点击复选框真实切换状态")
	expect_eq(session.state.find_entry(&"pointer_toggle").value, false, "启用后的点击写回会话")
	expect_eq(session.state.focus_id, &"pointer_toggle", "启用后的点击交还菜单焦点")
	controller.router.mouse_input_enabled = false
	await _wait_frames(2)
	expect_eq(check_native.mouse_filter, Control.MOUSE_FILTER_IGNORE, "再次关闭立即拦截复选框")
	expect_eq(slider_native.mouse_filter, Control.MOUSE_FILTER_IGNORE, "再次关闭立即拦截滑条")
	await _move_pointer_to(slider_point)
	expect_eq(session.state.focus_id, &"pointer_toggle", "再次关闭后悬停不再抢占焦点")
	controller.router.mouse_input_enabled = true
	await _wait_frames(2)
	controller.router.enabled = false
	await _wait_frames(2)
	expect_eq(check_native.mouse_filter, Control.MOUSE_FILTER_IGNORE, "全局禁用时也拦截原生控件")
	expect_eq(session.state.focus_id, &"pointer_toggle", "全局禁用不丢弃当前键盘焦点")
	controller.router.enabled = true
	await _wait_frames(2)
	expect_eq(check_native.mouse_filter, Control.MOUSE_FILTER_STOP, "解除全局禁用后按路由开关恢复鼠标")
	controller.queue_free()
	await _wait_frames(2)
	tree.root.size = original_root_size


## 向根窗口发送一次指针移动，让真实控件处理悬停。
func _move_pointer_to(p_window_point: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = p_window_point
	motion.global_position = p_window_point
	(Engine.get_main_loop() as SceneTree).root.push_input(motion)
	await _wait_frames(2)


## 在给定窗口点按下并释放鼠标左键，验证原生控件自己完成点击。
func _click_window_point(p_window_point: Vector2) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.position = p_window_point
	down.global_position = p_window_point
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(down)
	await _wait_frames(2)
	var up: InputEventMouseButton = down.duplicate() as InputEventMouseButton
	up.pressed = false
	up.button_mask = 0
	tree.root.push_input(up)
	await _wait_frames(2)


## 在根窗口按住左键从起点拖到终点，检验进度条持续跟随指针。
func _drag_window_points(p_from: Vector2, p_to: Vector2) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.position = p_from
	down.global_position = p_from
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(down)
	await _wait_frames(2)
	for index: int in range(1, 5):
		var point: Vector2 = p_from.lerp(p_to, float(index) / 4.0)
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.relative = (p_to - p_from) / 4.0
		tree.root.push_input(motion)
		await _wait_frames(1)
	var up: InputEventMouseButton = down.duplicate() as InputEventMouseButton
	up.position = p_to
	up.global_position = p_to
	up.pressed = false
	up.button_mask = 0
	tree.root.push_input(up)
	await _wait_frames(2)


## 真实鼠标悬停同步菜单焦点，点击原生复选框切换值且不误播确认音。
func test_presented_native_mouse_hover_and_click() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = Vector2i(1152, 648)
	var check_entry: MenuEntryState = _make_state(&"check_box", false, "鼠标切换")
	check_entry.id = &"mouse_toggle"
	var slider_entry: MenuEntryState = _make_state(&"slider", 30.0, "鼠标悬停")
	slider_entry.id = &"mouse_slider"
	var entries: Array[MenuEntryState] = [check_entry, slider_entry]
	var controller: MenuController = _create_presented_native_menu(entries, null)
	await _wait_frames(4)
	var check_view: MenuEntryViewNative = controller.presenter.get_view(
		&"mouse_toggle"
	) as MenuEntryViewNative
	var slider_view: MenuEntryViewNative = controller.presenter.get_view(
		&"mouse_slider"
	) as MenuEntryViewNative
	expect_not_null(check_view, "展示器创建可点击的复选框视图")
	expect_not_null(slider_view, "展示器创建可悬停的滑条视图")
	if check_view == null or slider_view == null:
		controller.queue_free()
		await _wait_frames(2)
		tree.root.size = original_root_size
		return
	var check_native: CheckBox = check_view.get_native_control() as CheckBox
	var slider_native: HSlider = slider_view.get_native_control() as HSlider
	var check_rect: Rect2 = check_native.get_global_rect()
	expect_true(check_rect.has_point(check_rect.get_center()), "复选框有真实可见矩形")
	var slider_point: Vector2 = slider_native.get_global_rect().get_center()
	await _move_pointer_to(slider_point)
	expect_eq(controller.stack.get_active_session().state.focus_id, &"mouse_slider", "鼠标悬停原生滑条即同步菜单焦点")
	var check_point: Vector2 = check_native.get_global_rect().get_center()
	await _move_pointer_to(check_point)
	expect_eq(controller.stack.get_active_session().state.focus_id, &"mouse_toggle", "鼠标进入复选框同步菜单焦点")
	await _click_window_point(check_point)
	var session: MenuSession = controller.stack.get_active_session()
	expect_eq(session.state.find_entry(&"mouse_toggle").value, true, "左键点击真实复选框切换并写回会话")
	expect_true(check_native.button_pressed, "真实 CheckBox 的按钮状态与写回值一致")
	expect_true(controller.router.focus_entry(&"mouse_slider"), "再次通过路由聚焦滑条")
	await _wait_frames(3)
	expect_true(slider_native.has_focus(), "滑条在鼠标点击测试前持有键盘焦点")
	await _click_window_point(check_point)
	expect_eq(session.state.find_entry(&"mouse_toggle").value, false, "再次左键点击复选框恢复原值")
	expect_eq(session.state.focus_id, &"mouse_toggle", "点击同时把菜单焦点交还被点击条目")
	controller.queue_free()
	await _wait_frames(2)
	tree.root.size = original_root_size


## 返回指定频率的一秒单声道 16 位 PCM 流，供原生视图提示音测试使用。
func _create_test_stream(p_frequency: float) -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.stereo = false
	var sample_count: int = int(float(stream.mix_rate) * 1.0)
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(sample_count * 2)
	for index: int in range(sample_count):
		var phase: float = TAU * p_frequency * float(index) / float(stream.mix_rate)
		samples.encode_s16(index * 2, int(sin(phase) * 8000.0))
	stream.data = samples
	return stream
