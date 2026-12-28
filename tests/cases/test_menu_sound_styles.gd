extends MenuTestCase


##
## 菜单提示音、零值条目样式与蓝色预设的回归测试。
##


## 当前测试实例使用的确认音。
var _confirm_stream: AudioStreamWAV

## 当前测试实例使用的取消音。
var _cancel_stream: AudioStreamWAV

## 当前测试实例使用的禁用确认音。
var _disabled_stream: AudioStreamWAV

## 当前测试实例使用的默认样式移动音。
var _move_stream: AudioStreamWAV

## 当前测试实例使用的另一种移动音，用来分辨目标条目的样式。
var _special_move_stream: AudioStreamWAV


## 为每个测试实例生成三段音高不同的一秒内存 WAV，不读取项目音频文件。
func _init() -> void:
	_confirm_stream = _create_test_stream(440.0)
	_cancel_stream = _create_test_stream(660.0)
	_disabled_stream = _create_test_stream(880.0)
	_move_stream = _create_test_stream(550.0)
	_special_move_stream = _create_test_stream(770.0)


## 返回指定频率的短单声道 16 位 PCM 流，供真实播放器播放。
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


## 返回可用的菜单条目状态。
func _make_entry(
	p_id: StringName,
	p_kind: StringName = &"button",
	p_enabled: bool = true,
) -> MenuEntryState:
	var entry: MenuEntryState = MenuEntryState.new(p_id, p_kind, null)
	entry.metadata[&"label"] = String(p_id)
	entry.is_enabled = p_enabled
	return entry


## 返回提交结果，让确认意图由会话栈真正完成业务派发。
func _handle_sound_action(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.submitted(p_entry.id)


## 返回留在当前页的成功结果，验证确认音不只对切页或再次提交生效。
func _handle_sound_noop(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.none()


## 返回无效结果，验证处理器违反约定时仍以拒绝处理且不冒用确认音。
func _handle_sound_invalid(_p_context: MenuContext, _p_entry: MenuEntryState) -> void:
	pass


## 把控制器加入根窗口，以便内置音频播放器可以真实播放。
func _create_sound_controller(p_style: MenuEntryStyle) -> MenuController:
	var controller: MenuController = MenuController.new()
	controller.name = &"SoundController"
	controller.auto_setup = false
	var router: MenuInputRouter = MenuInputRouter.new()
	router.mouse_input_enabled = true
	router.name = &"Router"
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.name = &"Presenter"
	var container: Control = Control.new()
	container.name = &"ViewContainer"
	presenter.view_container = container
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = p_style
	presenter.skin = skin
	controller.add_child(router)
	controller.add_child(presenter)
	controller.add_child(container)
	controller.router = router
	controller.presenter = presenter
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(controller)
	expect_true(controller.setup(), "带提示音的控制器可以完成装配")
	for action_id: StringName in [&"enabled", &"disabled", &"special"]:
		expect_true(
			controller.context.register_action(action_id, _handle_sound_action),
			"提示音测试动作注册成功",
		)
	return controller


## 压入含可用、禁用、隐藏与特殊类型的测试菜单。
func _push_sound_entries(p_controller: MenuController) -> MenuSession:
	var entries: Array[MenuEntryState] = [
		_make_entry(&"enabled"),
		_make_entry(&"disabled", &"button", false),
		_make_entry(&"hidden"),
		_make_entry(&"special", &"choice"),
	]
	entries[2].is_visible = false
	var session: MenuSession = MenuSession.new(MenuState.new(&"main", entries))
	expect_true(session.set_focus(&"enabled"), "默认可聚焦条目成为焦点")
	expect_true(p_controller.stack.push_session(session), "测试会话压栈成功")
	return session


## 释放已加入根窗口的控制器，并等待队列释放完成。
func _free_sound_controller(p_controller: MenuController) -> void:
	p_controller.queue_free()
	await (Engine.get_main_loop() as SceneTree).process_frame


## 条目样式属性全部零值，蓝色预设显式保留原布局与配色。
func test_zero_style_and_explicit_blue_preset() -> void:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	expect_eq(style.minimum_size, Vector2.ZERO, "最小尺寸为零向量")
	expect_eq(style.padding_left, 0, "左内边距为零")
	expect_eq(style.padding_right, 0, "右内边距为零")
	expect_eq(style.padding_top, 0, "上内边距为零")
	expect_eq(style.padding_bottom, 0, "下内边距为零")
	expect_eq(style.content_separation, 0, "内容间距为零")
	expect_false(style.show_panel, "不显示面板")
	expect_false(style.show_value, "不显示值文本")
	expect_eq(style.focus_marker, "", "焦点标记为空字符串")
	expect_null(style.focus_icon, "焦点图标为空")
	expect_eq(style.focus_icon_size, Vector2.ZERO, "焦点图标尺寸为零向量")
	expect_eq(style.marker_min_width, 0.0, "标记最小宽度为零")
	expect_eq(style.name_alignment, HORIZONTAL_ALIGNMENT_LEFT, "标题对齐取零值枚举")
	expect_eq(style.value_alignment, HORIZONTAL_ALIGNMENT_LEFT, "值文本对齐取零值枚举")
	expect_null(style.name_font, "标题字体为空")
	expect_null(style.value_font, "值文本字体为空")
	expect_null(style.marker_font, "标记字体为空")
	expect_eq(style.name_font_size, 0, "标题字号为零")
	expect_eq(style.value_font_size, 0, "值文本字号为零")
	expect_eq(style.marker_font_size, 0, "标记字号为零")
	expect_eq(style.name_color, Color.BLACK, "普通标题颜色为黑色")
	expect_eq(style.name_focused_color, Color.BLACK, "聚焦标题颜色为黑色")
	expect_eq(style.name_disabled_color, Color.BLACK, "禁用标题颜色为黑色")
	expect_eq(style.value_color, Color.BLACK, "普通值文本颜色为黑色")
	expect_eq(style.value_focused_color, Color.BLACK, "聚焦值文本颜色为黑色")
	expect_eq(style.value_disabled_color, Color.BLACK, "禁用值文本颜色为黑色")
	expect_eq(style.marker_color, Color.BLACK, "焦点标记颜色为黑色")
	expect_eq(style.marker_disabled_color, Color.BLACK, "禁用焦点标记颜色为黑色")
	expect_null(style.normal_panel, "普通面板为空")
	expect_null(style.focused_panel, "聚焦面板为空")
	expect_null(style.disabled_panel, "禁用面板为空")
	expect_null(style.sound, "提示音为空")
	var blue_skin: MenuSkin = load(
		"res://addons/menu_box/resources/menu_skins/blue.tres"
	) as MenuSkin
	expect_not_null(blue_skin, "蓝色预设仍作为菜单皮肤提供")
	if blue_skin == null:
		return
	var blue: MenuEntryStyle = blue_skin.default_style
	expect_not_null(blue, "蓝色预设带默认样式")
	if blue == null:
		return
	expect_eq(blue.minimum_size, Vector2(420.0, 56.0), "蓝色预设显式保留最小尺寸")
	expect_eq(blue.padding_left, 18, "蓝色预设显式保留左内边距")
	expect_eq(blue.padding_right, 18, "蓝色预设显式保留右内边距")
	expect_eq(blue.padding_top, 10, "蓝色预设显式保留上内边距")
	expect_eq(blue.padding_bottom, 10, "蓝色预设显式保留下内边距")
	expect_eq(blue.content_separation, 12, "蓝色预设显式保留内容间距")
	expect_true(blue.show_panel, "蓝色预设显式保留面板")
	expect_true(blue.show_value, "蓝色预设显式保留值文本")
	expect_eq(blue.focus_marker, ">", "蓝色预设显式保留文字焦点标记")
	expect_null(blue.focus_icon, "蓝色预设不使用焦点图标")
	expect_eq(blue.focus_icon_size, Vector2(24.0, 24.0), "蓝色预设显式保留焦点图标尺寸")
	expect_eq(blue.marker_min_width, 24.0, "蓝色预设显式保留标记最小宽度")
	expect_eq(blue.name_alignment, HORIZONTAL_ALIGNMENT_LEFT, "蓝色预设标题左对齐")
	expect_eq(blue.value_alignment, HORIZONTAL_ALIGNMENT_RIGHT, "蓝色预设值文本右对齐")
	expect_null(blue.name_font, "蓝色预设标题沿用视图内置字体")
	expect_null(blue.value_font, "蓝色预设值文本沿用视图内置字体")
	expect_null(blue.marker_font, "蓝色预设标记沿用视图内置字体")
	expect_eq(blue.name_font_size, 28, "蓝色预设显式保留标题字号")
	expect_eq(blue.value_font_size, 24, "蓝色预设显式保留值文本字号")
	expect_eq(blue.marker_font_size, 26, "蓝色预设显式保留标记字号")
	expect_eq(blue.name_color, Color(0.93, 0.95, 1.0), "蓝色预设保留普通文字配色")
	expect_eq(blue.name_focused_color, Color(1.0, 0.96, 0.8), "蓝色预设保留聚焦文字配色")
	expect_eq(blue.name_disabled_color, Color(0.45, 0.48, 0.57), "蓝色预设保留禁用标题配色")
	expect_eq(blue.value_color, Color(0.72, 0.8, 1.0), "蓝色预设保留普通值文本配色")
	expect_eq(blue.value_focused_color, Color(1.0, 0.9, 0.62), "蓝色预设保留聚焦值文本配色")
	expect_eq(blue.value_disabled_color, Color(0.4, 0.44, 0.55), "蓝色预设保留禁用值文本配色")
	expect_eq(blue.marker_color, Color(1.0, 0.85, 0.35), "蓝色预设保留焦点标记配色")
	expect_eq(blue.marker_disabled_color, Color(0.45, 0.48, 0.57), "蓝色预设保留禁用标记配色")
	expect_null(blue.sound, "蓝色预设不带预置提示音")
	expect_not_null(blue.normal_panel as StyleBoxFlat, "蓝色预设带普通面板")
	expect_not_null(blue.focused_panel as StyleBoxFlat, "蓝色预设带聚焦面板")
	expect_not_null(blue.disabled_panel as StyleBoxFlat, "蓝色预设带禁用面板")


## 插件不携带内置音频，三个槽位为空，测试夹具全部由内存合成。
func test_no_bundled_audio_assets_and_memory_tones() -> void:
	var old_directory: String = "res://addons/menu_box/resources/sounds"
	expect_false(
		DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(old_directory)),
		"旧的声音资源目录已删除",
	)
	for file_name: String in [
		"default_menu_sound.tres",
		"confirm.wav",
		"cancel.wav",
		"disabled_confirm.wav",
	]:
		expect_false(
			FileAccess.file_exists(old_directory.path_join(file_name)),
			"旧的内置声音文件已删除：%s" % file_name,
		)
	var sound_directory: String = "res://addons/menu_box/resources/menu_sounds"
	expect_true(
		FileAccess.file_exists(sound_directory.path_join("menu_sound.gd")),
		"可选的 MenuSound 脚本仍在新目录提供",
	)
	var directory: DirAccess = DirAccess.open(sound_directory)
	expect_not_null(directory, "提示音资源目录可读取")
	if directory != null:
		for file_name: String in directory.get_files():
			expect_false(
				file_name.get_extension() in ["wav", "ogg", "mp3", "tres"],
				"提示音目录不含预置音频资源：%s" % file_name,
			)
	var sound: MenuSound = MenuSound.new()
	expect_null(sound.confirm_sound, "确认槽没有预置流")
	expect_null(sound.cancel_sound, "取消槽没有预置流")
	expect_null(sound.disabled_confirm_sound, "禁用确认槽没有预置流")
	expect_null(sound.move_sound, "移动槽没有预置流")
	expect_false(sound.play_move_sound_on_hover, "鼠标悬停移动默认静音，需要逐样式显式开启")
	for stream: AudioStreamWAV in [
		_confirm_stream,
		_cancel_stream,
		_disabled_stream,
		_move_stream,
		_special_move_stream,
	]:
		expect_true(stream.data.size() > 0, "内存夹具包含 PCM 数据")
	expect_ne(_confirm_stream.data, _cancel_stream.data, "确认与取消不是同一音色")
	expect_ne(_confirm_stream.data, _disabled_stream.data, "确认与禁用不是同一音色")


## 实际处理结果决定播放哪个槽，空栈、未触发或被拒绝的非禁用操作静音。
func test_actual_results_select_view_sound() -> void:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	var sound: MenuSound = MenuSound.new()
	sound.confirm_sound = _confirm_stream
	sound.cancel_sound = _cancel_stream
	sound.disabled_confirm_sound = _disabled_stream
	style.sound = sound
	var controller: MenuController = _create_sound_controller(style)
	var router: MenuInputRouter = controller.router
	router.route_intent(MenuIntent.confirm())
	expect_eq(controller.presenter.get_view(&"enabled"), null, "空栈时不创建条目视图")
	var session: MenuSession = _push_sound_entries(controller)
	var enabled_view: MenuEntryView = controller.presenter.get_view(&"enabled") as MenuEntryView
	var disabled_view: MenuEntryView = controller.presenter.get_view(&"disabled") as MenuEntryView
	expect_not_null(enabled_view, "展示器创建可用条目的视图")
	expect_not_null(disabled_view, "展示器创建禁用条目的视图")
	if enabled_view == null or disabled_view == null:
		await _free_sound_controller(controller)
		return
	var enabled_player: AudioStreamPlayer = enabled_view.get_feedback_player()
	var disabled_player: AudioStreamPlayer = disabled_view.get_feedback_player()
	expect_not_null(enabled_player, "每个默认视图创建自己的提示音播放器")
	expect_true(enabled_player != disabled_player, "不同条目视图不复用同一个播放器")
	expect_eq(controller.find_child("MenuSoundPlayer", true, false), null, "控制器不再创建全局提示音播放器")
	expect_eq(enabled_player.bus, &"Master", "视图播放器使用 Master 总线")
	expect_eq(enabled_player.volume_db, 0.0, "视图播放器不额外调整音量")
	router.route_intent(MenuIntent.confirm())
	expect_same(enabled_player.stream, _confirm_stream, "可用条目确认被接受时由自身视图播放确认音")
	expect_true(enabled_player.playing, "可用条目视图的播放器正在播放确认音")
	expect_null(disabled_player.stream, "其它条目的播放器不参与本次发声")
	expect_same(enabled_view.get_feedback_player(), enabled_player, "重复发声不创建新播放器")
	router.route_intent(MenuIntent.move(Vector2i.DOWN))
	enabled_player.stop()
	enabled_player.stream = null
	disabled_player.stream = null
	router.route_intent(MenuIntent.focus(&"hidden"))
	expect_null(enabled_player.stream, "移动焦点或聚焦被拒绝不播放提示音")
	expect_null(disabled_player.stream, "移动焦点不触发其它视图发声")
	expect_true(session.state.set_focus(&"disabled", true), "测试直接聚焦禁用条目")
	router.route_intent(MenuIntent.confirm())
	expect_same(disabled_player.stream, _disabled_stream, "禁用确认由被拒绝的条目视图播放禁用音")
	expect_null(enabled_player.stream, "禁用拒绝不串到其它视图播放器")
	session.state.set_focus(&"enabled")
	enabled_player.stream = null
	router.route_intent(MenuIntent.confirm())
	expect_same(enabled_player.stream, _confirm_stream, "再次确认由当前焦点视图重新播放确认音")
	router.route_intent(MenuIntent.cancel())
	expect_same(enabled_player.stream, _cancel_stream, "根页面接受取消请求时由来源视图播放取消音")
	expect_true(enabled_player.playing, "取消音正在同一视图播放器上播放")
	enabled_player.stop()
	enabled_player.stream = null
	router.route_intent(MenuIntent.activate(&"hidden"))
	expect_null(enabled_player.stream, "激活隐藏条目的其它拒绝原因不播放")
	sound.confirm_sound = null
	router.route_intent(MenuIntent.confirm())
	expect_null(enabled_player.stream, "样式未配置对应声音时静音")
	controller.presenter.skin = null
	sound.confirm_sound = _confirm_stream
	enabled_player.stop()
	enabled_player.stream = null
	router.route_intent(MenuIntent.confirm())
	expect_null(enabled_player.stream, "没有生效皮肤时不播放也不报错")
	await _free_sound_controller(controller)


## 动作成功返回 none() 时仍由来源视图播放确认音，无效返回值保持拒绝且静音。
func test_confirmation_sound_for_none_and_invalid_handler_results() -> void:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	var sound: MenuSound = MenuSound.new()
	sound.confirm_sound = _confirm_stream
	style.sound = sound
	var controller: MenuController = _create_sound_controller(style)
	var processed: Array[MenuResult] = []
	controller.router.intent_processed.connect(
		func(
			_p_intent: MenuIntent,
			p_result: MenuResult,
			_p_session: MenuSession,
			_p_entry: MenuEntryState,
		) -> void:
			processed.append(p_result)
	)
	_push_sound_entries(controller)
	var enabled_view: MenuEntryView = controller.presenter.get_view(&"enabled") as MenuEntryView
	expect_not_null(enabled_view, "可确认条目创建了带播放器的视图")
	if enabled_view == null:
		await _free_sound_controller(controller)
		return
	var enabled_player: AudioStreamPlayer = enabled_view.get_feedback_player()
	expect_true(
		controller.context.register_action(&"enabled", _handle_sound_noop),
		"用成功留在本页的处理器替换原动作",
	)
	expect_true(controller.router.route_intent(MenuIntent.confirm()), "确认意图进入路由器")
	expect_eq(processed.size(), 1, "一次确认只有一个最终处理结果")
	expect_eq(processed[0].kind, MenuResult.Kind.NONE, "确认处理器成功返回 none，没有切页")
	expect_same(enabled_player.stream, _confirm_stream, "返回 none 仍由来源条目播放确认音")
	expect_true(enabled_player.playing, "返回 none 的确认音实际开始播放")
	enabled_player.stop()
	enabled_player.stream = null
	expect_true(controller.router.activate_entry(&"enabled"), "鼠标激活入口仍被路由")
	expect_eq(processed.size(), 2, "激活也产生最终处理结果")
	expect_eq(processed[1].kind, MenuResult.Kind.NONE, "激活处理器同样可以成功返回 none")
	expect_same(enabled_player.stream, _confirm_stream, "返回 none 的激活由同一视图播放确认音")
	expect_true(enabled_player.playing, "返回 none 的激活音实际开始播放")
	enabled_player.stop()
	enabled_player.stream = null
	expect_true(
		controller.context.register_action(&"enabled", _handle_sound_invalid),
		"注册错误地不返回 MenuResult 的处理器",
	)
	expect_true(controller.router.route_intent(MenuIntent.confirm()), "无效处理器的确认仍被路由")
	expect_eq(processed.size(), 3, "无效处理器也产生一个最终处理结果")
	expect_eq(processed[2].kind, MenuResult.Kind.REJECTED, "无返回值的处理器仍以拒绝结束")
	expect_eq(
		processed[2].reason,
		MenuResult.RejectionReason.INVALID_ACTION_RESULT,
		"无返回值的处理器拒绝原因保持不变",
	)
	expect_null(enabled_player.stream, "无效处理器没有成功确认，不冒用确认音")
	expect_false(enabled_player.playing, "无效处理器结束后播放器保持静音")
	expect_true(controller.router.activate_entry(&"enabled"), "无效处理器的激活也仍被路由")
	expect_eq(processed.size(), 4, "无效激活产生最终处理结果")
	expect_eq(processed[3].kind, MenuResult.Kind.REJECTED, "无效激活仍以拒绝结束")
	expect_eq(
		processed[3].reason,
		MenuResult.RejectionReason.INVALID_ACTION_RESULT,
		"无效激活的拒绝原因保持不变",
	)
	expect_null(enabled_player.stream, "无效激活同样不冒用确认音")
	expect_false(enabled_player.playing, "无效激活结束后播放器保持静音")
	await _free_sound_controller(controller)


## 鼠标激活与直接确认都按实际命中的条目解析样式，直接调用栈不会自动发声。
func test_entry_styles_router_entries_and_direct_stack_dispatch() -> void:
	var default_style: MenuEntryStyle = MenuEntryStyle.new()
	var default_sound: MenuSound = MenuSound.new()
	default_sound.confirm_sound = _confirm_stream
	default_style.sound = default_sound
	var special_style: MenuEntryStyle = MenuEntryStyle.new()
	var special_sound: MenuSound = MenuSound.new()
	special_sound.confirm_sound = _cancel_stream
	special_sound.disabled_confirm_sound = _disabled_stream
	special_style.sound = special_sound
	var controller: MenuController = _create_sound_controller(default_style)
	controller.presenter.skin.kind_styles[&"choice"] = special_style
	_push_sound_entries(controller)
	var enabled_view: MenuEntryView = controller.presenter.get_view(&"enabled") as MenuEntryView
	var special_view: MenuEntryView = controller.presenter.get_view(&"special") as MenuEntryView
	var disabled_view: MenuEntryView = controller.presenter.get_view(&"disabled") as MenuEntryView
	if enabled_view == null or special_view == null or disabled_view == null:
		expect_true(false, "三种测试视图均已创建")
		await _free_sound_controller(controller)
		return
	var enabled_player: AudioStreamPlayer = enabled_view.get_feedback_player()
	var special_player: AudioStreamPlayer = special_view.get_feedback_player()
	var disabled_player: AudioStreamPlayer = disabled_view.get_feedback_player()
	var processed: Array[Dictionary] = []
	controller.router.intent_processed.connect(
		func(
			p_intent: MenuIntent,
			p_result: MenuResult,
			p_previous_session: MenuSession,
			p_previous_entry: MenuEntryState,
		) -> void:
			processed.append({
				&"intent": p_intent,
				&"result": p_result,
				&"session": p_previous_session,
				&"entry": p_previous_entry,
			})
	)
	expect_true(controller.router.activate_entry(&"special"), "鼠标激活入口接受请求")
	expect_eq(processed.size(), 1, "一次激活只发出一个处理完成信号")
	expect_not_null(processed[0][&"entry"], "处理完成信号携带派发前的焦点条目")
	expect_eq((processed[0][&"entry"] as MenuEntryState).id, &"enabled", "派发前焦点为普通条目")
	expect_same(special_player.stream, _cancel_stream, "鼠标激活特殊条目由被激活条目视图播放其类型样式音频")
	expect_null(enabled_player.stream, "原焦点视图不错误播放被激活条目的音频")
	expect_same(special_view.get_feedback_player(), special_player, "特殊条目复用自己的播放器")
	controller.presenter.skin.id_styles[&"disabled"] = special_style
	special_player.stop()
	special_player.stream = null
	expect_true(controller.router.activate_entry(&"disabled"), "鼠标激活禁用条目仍被路由")
	expect_same(disabled_player.stream, _disabled_stream, "禁用激活由被激活条目视图读取样式上的禁用确认音")
	expect_true(controller.router.focus_entry(&"hidden"), "鼠标悬停入口仍被路由")
	enabled_player.stop()
	disabled_player.stop()
	disabled_player.stream = null
	var direct_result: MenuResult = controller.stack.dispatch(MenuIntent.confirm())
	expect_eq(direct_result.kind, MenuResult.Kind.SUBMITTED, "直接派发仍正常提交")
	expect_null(enabled_player.stream, "绕过 Router 直接调用 MenuStack 不会自动播放")
	expect_null(disabled_player.stream, "直接派发也不触发其它视图的播放器")
	await _free_sound_controller(controller)


## 成功移到新条目时只在新焦点目标的视图播放它自己的移动音，边界和空槽静音。
func test_move_sound_uses_new_focus_target_style() -> void:
	var default_style: MenuEntryStyle = MenuEntryStyle.new()
	var default_sound: MenuSound = MenuSound.new()
	default_sound.move_sound = _move_stream
	default_style.sound = default_sound
	var special_style: MenuEntryStyle = MenuEntryStyle.new()
	var special_sound: MenuSound = MenuSound.new()
	special_sound.move_sound = _special_move_stream
	special_style.sound = special_sound
	var controller: MenuController = _create_sound_controller(default_style)
	controller.presenter.skin.kind_styles[&"choice"] = special_style
	var session: MenuSession = _push_sound_entries(controller)
	var enabled_view: MenuEntryView = controller.presenter.get_view(&"enabled") as MenuEntryView
	var special_view: MenuEntryView = controller.presenter.get_view(&"special") as MenuEntryView
	expect_eq(session.state.focus_id, &"enabled", "默认从第一个可用条目开始")
	expect_not_null(enabled_view, "默认样式条目的视图已创建")
	expect_not_null(special_view, "另一种样式条目的视图已创建")
	if enabled_view == null or special_view == null:
		await _free_sound_controller(controller)
		return
	var enabled_player: AudioStreamPlayer = enabled_view.get_feedback_player()
	var special_player: AudioStreamPlayer = special_view.get_feedback_player()
	expect_null(enabled_player.stream, "初始聚焦不播放移动音")
	expect_null(special_player.stream, "其它条目也不播放初始提示音")
	expect_true(controller.router.route_intent(MenuIntent.move(Vector2i.DOWN)), "方向路由正常发出")
	expect_eq(session.state.focus_id, &"special", "向下实际跳到可用且有特殊样式的条目")
	expect_same(special_player.stream, _special_move_stream, "移动音取新焦点目标的样式")
	expect_true(special_player.playing, "由目标条目自己的播放器播放")
	expect_null(enabled_player.stream, "原焦点视图不播放目标的移动音")
	special_player.stop()
	special_player.stream = null
	expect_true(controller.router.route_intent(MenuIntent.move(Vector2i.UP)), "反向移动正常发出")
	expect_eq(session.state.focus_id, &"enabled", "向上回到默认样式条目")
	expect_same(enabled_player.stream, _move_stream, "反向移动同样按新目标取流")
	expect_null(special_player.stream, "上一焦点的播放器不参与本次移动")
	enabled_player.stop()
	enabled_player.stream = null
	expect_true(controller.router.route_intent(MenuIntent.move(Vector2i.DOWN)), "再次向下回到特殊条目")
	expect_eq(session.state.focus_id, &"special", "焦点确实回到特殊条目")
	special_player.stop()
	special_player.stream = null
	expect_true(controller.router.route_intent(MenuIntent.move(Vector2i.DOWN)), "末项继续向下仍可路由")
	expect_eq(session.state.focus_id, &"special", "无候选的边界移动不改变焦点")
	controller.router.route_intent(MenuIntent.move(Vector2i(1, 0)))
	expect_eq(session.state.focus_id, &"special", "跨轴方向不成立也不改变焦点")
	expect_null(special_player.stream, "边界、跨轴和未改变焦点均不播放")
	expect_null(enabled_player.stream, "未移动时原焦点的播放器也保持静音")
	expect_true(controller.router.focus_entry(&"enabled"), "显式聚焦可回到默认条目")
	expect_null(enabled_player.stream, "显式聚焦即使改变焦点也不播放移动音")
	expect_true(controller.router.route_intent(MenuIntent.move(Vector2i.DOWN)), "再次正常移动到特殊条目")
	special_player.stop()
	special_player.stream = null
	expect_true(controller.router.focus_entry(&"enabled"), "再次显式回到默认条目")
	special_sound.move_sound = null
	expect_true(controller.router.route_intent(MenuIntent.move(Vector2i.DOWN)), "目标缺少流不阻止移动")
	expect_eq(session.state.focus_id, &"special", "缺少移动音时焦点照常移动")
	expect_null(special_player.stream, "目标样式的移动槽为空时静音")
	expect_null(enabled_player.stream, "空槽也不回退或借用上一焦点的声音")
	special_style.sound = null
	expect_true(controller.router.focus_entry(&"enabled"), "准备验证目标没有声音资源配置")
	expect_true(controller.router.route_intent(MenuIntent.move(Vector2i.DOWN)), "缺少声音资源仍可移动")
	expect_eq(session.state.focus_id, &"special", "声音资源缺失不影响焦点")
	expect_null(special_player.stream, "目标样式没配置 sound 时静音")
	await _free_sound_controller(controller)


## 直接聚焦和绕过路由器的会话移动没有展示器反馈来源，因此保持静音。
func test_move_sound_requires_router_dispatch() -> void:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	var sound: MenuSound = MenuSound.new()
	sound.move_sound = _move_stream
	style.sound = sound
	var controller: MenuController = _create_sound_controller(style)
	var session: MenuSession = _push_sound_entries(controller)
	var enabled_view: MenuEntryView = controller.presenter.get_view(&"enabled") as MenuEntryView
	var special_view: MenuEntryView = controller.presenter.get_view(&"special") as MenuEntryView
	expect_not_null(enabled_view, "默认视图已创建")
	expect_not_null(special_view, "特殊视图已创建")
	if enabled_view == null or special_view == null:
		await _free_sound_controller(controller)
		return
	var enabled_player: AudioStreamPlayer = enabled_view.get_feedback_player()
	var special_player: AudioStreamPlayer = special_view.get_feedback_player()
	expect_true(controller.router.focus_entry(&"special"), "显式聚焦路由到可用的特殊条目")
	expect_eq(session.state.focus_id, &"special", "显式聚焦确实改变焦点")
	expect_null(special_player.stream, "直接请求聚焦不播放移动音")
	expect_null(enabled_player.stream, "直接请求聚焦也不影响原视图")
	var direct_result: MenuResult = controller.stack.dispatch(MenuIntent.move(Vector2i.UP))
	expect_eq(direct_result.kind, MenuResult.Kind.FOCUS_MOVED, "绕过路由器直接移动仍改变会话")
	expect_eq(direct_result.entry_id, &"enabled", "直接移动记录新的焦点")
	expect_eq(session.state.focus_id, &"enabled", "直接移动生效")
	expect_null(enabled_player.stream, "绕过路由器的直接移动不自动播放")
	expect_null(special_player.stream, "直接移动也不向其它视图播放")
	await _free_sound_controller(controller)


## 鼠标悬停只有在目标样式的 play_move_sound_on_hover 开启时才播放其移动音。
func test_hover_move_sound_is_target_style_opt_in() -> void:
	var default_style: MenuEntryStyle = MenuEntryStyle.new()
	var default_sound: MenuSound = MenuSound.new()
	default_sound.move_sound = _move_stream
	default_style.sound = default_sound
	var special_style: MenuEntryStyle = MenuEntryStyle.new()
	var special_sound: MenuSound = MenuSound.new()
	special_sound.move_sound = _special_move_stream
	special_style.sound = special_sound
	var controller: MenuController = _create_sound_controller(default_style)
	controller.presenter.skin.kind_styles[&"choice"] = special_style
	var session: MenuSession = _push_sound_entries(controller)
	var enabled_view: MenuEntryView = controller.presenter.get_view(&"enabled") as MenuEntryView
	var special_view: MenuEntryView = controller.presenter.get_view(&"special") as MenuEntryView
	expect_not_null(enabled_view, "可悬停的默认视图已创建")
	expect_not_null(special_view, "可悬停的特殊样式视图已创建")
	if enabled_view == null or special_view == null:
		await _free_sound_controller(controller)
		return
	var enabled_player: AudioStreamPlayer = enabled_view.get_feedback_player()
	var special_player: AudioStreamPlayer = special_view.get_feedback_player()
	special_view.mouse_entered.emit()
	expect_eq(session.state.focus_id, &"special", "悬停通过路由器真实改变了焦点")
	expect_null(special_player.stream, "默认关闭悬停发声时静音")
	default_sound.play_move_sound_on_hover = true
	expect_true(controller.router.focus_entry(&"enabled"), "静默回到默认条目以重新开始悬停")
	special_view.mouse_entered.emit()
	expect_eq(session.state.focus_id, &"special", "第二次悬停命中目标条目")
	expect_null(special_player.stream, "是否发声由目标而不是来源样式的开关决定")
	expect_null(enabled_player.stream, "来源的播放器也不误播")
	special_sound.play_move_sound_on_hover = true
	expect_true(controller.router.focus_entry(&"enabled"), "再次静默回位")
	expect_null(enabled_player.stream, "显式回位即使开启悬停也不播放")
	special_view.mouse_entered.emit()
	expect_eq(session.state.focus_id, &"special", "目标开关开启后悬停切到特殊条目")
	expect_same(special_player.stream, _special_move_stream, "开启悬停时播放目标样式的移动音")
	expect_true(special_player.playing, "悬停移动音由目标视图真实播放")
	expect_null(enabled_player.stream, "悬停移动同样不串到来源播放器")
	special_player.stop()
	special_player.stream = null
	special_view.mouse_entered.emit()
	expect_eq(session.state.focus_id, &"special", "重复进入已是焦点的条目")
	expect_null(special_player.stream, "没有实际焦点移动时不重复发声")
	enabled_view.mouse_entered.emit()
	expect_eq(session.state.focus_id, &"enabled", "悬停到默认样式条目")
	expect_same(enabled_player.stream, _move_stream, "目标默认样式开启了悬停则按目标播放")
	expect_null(special_player.stream, "目标播放器仍在原地")
	enabled_player.stop()
	enabled_player.stream = null
	default_sound.play_move_sound_on_hover = false
	expect_true(controller.router.focus_entry(&"enabled"), "显式重置到默认条目保持静音")
	special_view.mouse_entered.emit()
	expect_same(special_player.stream, _special_move_stream, "来源样式关闭不妨碍开启了悬停的目标样式")
	special_player.stop()
	special_player.stream = null
	default_sound.play_move_sound_on_hover = false
	expect_true(controller.router.focus_entry(&"special"), "静默回到特殊条目")
	expect_null(enabled_player.stream, "显式聚焦回到特殊条目不播")
	enabled_view.mouse_entered.emit()
	expect_eq(session.state.focus_id, &"enabled", "悬停到默认条目")
	expect_null(enabled_player.stream, "默认样式开关已关时即使特殊样式开启也不播")
	expect_null(special_player.stream, "未发声的悬停不污染其它播放器")
	await _free_sound_controller(controller)
