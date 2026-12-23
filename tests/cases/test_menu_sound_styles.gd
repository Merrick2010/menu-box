extends MenuTestCase


##
## 菜单提示音、中性默认样式与蓝色预设的回归测试。
##


## 确认提示音测试资源。
const CONFIRM_STREAM: AudioStreamWAV = preload("res://addons/menu_box/resources/sounds/confirm.wav")

## 取消提示音测试资源。
const CANCEL_STREAM: AudioStreamWAV = preload("res://addons/menu_box/resources/sounds/cancel.wav")

## 禁用确认提示音测试资源。
const DISABLED_STREAM: AudioStreamWAV = preload(
	"res://addons/menu_box/resources/sounds/disabled_confirm.wav"
)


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


## 把控制器加入根窗口，以便内置音频播放器可以真实播放。
func _create_sound_controller(p_style: MenuEntryStyle) -> MenuController:
	var controller: MenuController = MenuController.new()
	controller.name = &"SoundController"
	controller.auto_setup = false
	var router: MenuInputRouter = MenuInputRouter.new()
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


## 默认条目样式使用中性灰色，旧的蓝色外观仍可由预设加载。
func test_neutral_default_style_and_blue_preset() -> void:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	expect_null(style.sound, "默认样式不配置提示音")
	expect_eq(style.name_color, Color(0.92, 0.92, 0.92), "默认标题为中性浅灰")
	expect_eq(style.name_focused_color, Color(1.0, 1.0, 1.0), "默认聚焦标题为白色")
	expect_eq(style.value_color, Color(0.72, 0.72, 0.72), "默认值为中性灰")
	expect_eq(style.marker_color, Color(0.85, 0.85, 0.85), "默认焦点标记为浅灰")
	expect_null(style.normal_panel, "默认面板使用中性深灰回退")
	expect_null(style.focused_panel, "默认聚焦面板使用浅灰描边回退")
	expect_null(style.disabled_panel, "默认禁用面板使用暗灰回退")
	var blue_skin: MenuSkin = load(
		"res://addons/menu_box/resources/skins/presets/blue.tres"
	) as MenuSkin
	expect_not_null(blue_skin, "蓝色预设仍作为菜单皮肤提供")
	if blue_skin == null:
		return
	var blue: MenuEntryStyle = blue_skin.default_style
	expect_not_null(blue, "蓝色预设带默认样式")
	if blue == null:
		return
	expect_eq(blue.name_color, Color(0.93, 0.95, 1.0), "蓝色预设保留普通文字配色")
	expect_eq(blue.name_focused_color, Color(1.0, 0.96, 0.8), "蓝色预设保留聚焦文字配色")
	expect_null(blue.sound, "蓝色预设默认静音")
	expect_not_null(blue.normal_panel as StyleBoxFlat, "蓝色预设带普通面板")
	expect_not_null(blue.focused_panel as StyleBoxFlat, "蓝色预设带聚焦面板")
	expect_not_null(blue.disabled_panel as StyleBoxFlat, "蓝色预设带禁用面板")


## 内置提示音资源三个槽位均为独立 WAV，且内容非空。
func test_default_menu_sound_resource_contains_three_tones() -> void:
	var sound: MenuSound = load(
		"res://addons/menu_box/resources/sounds/default_menu_sound.tres",
	) as MenuSound
	expect_not_null(sound, "默认提示音资源可以加载")
	if sound == null:
		return
	expect_same(sound.confirm_sound, CONFIRM_STREAM, "确认槽引用默认确认 WAV")
	expect_same(sound.cancel_sound, CANCEL_STREAM, "取消槽引用默认取消 WAV")
	expect_same(sound.disabled_confirm_sound, DISABLED_STREAM, "禁用确认槽引用默认禁用 WAV")
	expect_true(sound.confirm_sound.data.size() > 0, "确认 WAV 包含 PCM 数据")
	expect_true(sound.cancel_sound.data.size() > 0, "取消 WAV 包含 PCM 数据")
	expect_true(sound.disabled_confirm_sound.data.size() > 0, "禁用 WAV 包含 PCM 数据")
	expect_ne(sound.confirm_sound.data, sound.cancel_sound.data, "确认与取消不是同一音色")
	expect_ne(sound.confirm_sound.data, sound.disabled_confirm_sound.data, "确认与禁用不是同一音色")


## 实际处理结果决定播放哪个槽，空栈、未触发或被拒绝的非禁用操作静音。
func test_actual_results_select_builtin_sound() -> void:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	var sound: MenuSound = MenuSound.new()
	sound.confirm_sound = CONFIRM_STREAM
	sound.cancel_sound = CANCEL_STREAM
	sound.disabled_confirm_sound = DISABLED_STREAM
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
	expect_same(enabled_player.stream, CONFIRM_STREAM, "可用条目确认被接受时由自身视图播放确认音")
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
	expect_same(disabled_player.stream, DISABLED_STREAM, "禁用确认由被拒绝的条目视图播放禁用音")
	expect_null(enabled_player.stream, "禁用拒绝不串到其它视图播放器")
	session.state.set_focus(&"enabled")
	enabled_player.stream = null
	router.route_intent(MenuIntent.confirm())
	expect_same(enabled_player.stream, CONFIRM_STREAM, "再次确认由当前焦点视图重新播放确认音")
	router.route_intent(MenuIntent.cancel())
	expect_same(enabled_player.stream, CANCEL_STREAM, "根页面接受取消请求时由来源视图播放取消音")
	expect_true(enabled_player.playing, "取消音正在同一视图播放器上播放")
	enabled_player.stop()
	enabled_player.stream = null
	router.route_intent(MenuIntent.activate(&"hidden"))
	expect_null(enabled_player.stream, "激活隐藏条目的其它拒绝原因不播放")
	sound.confirm_sound = null
	router.route_intent(MenuIntent.confirm())
	expect_null(enabled_player.stream, "样式未配置对应声音时静音")
	controller.presenter.skin = null
	sound.confirm_sound = CONFIRM_STREAM
	enabled_player.stop()
	enabled_player.stream = null
	router.route_intent(MenuIntent.confirm())
	expect_null(enabled_player.stream, "没有生效皮肤时不播放也不报错")
	await _free_sound_controller(controller)


## 鼠标激活与直接确认都按实际命中的条目解析样式，直接调用栈不会自动发声。
func test_entry_styles_router_entries_and_direct_stack_dispatch() -> void:
	var default_style: MenuEntryStyle = MenuEntryStyle.new()
	var default_sound: MenuSound = MenuSound.new()
	default_sound.confirm_sound = CONFIRM_STREAM
	default_style.sound = default_sound
	var special_style: MenuEntryStyle = MenuEntryStyle.new()
	var special_sound: MenuSound = MenuSound.new()
	special_sound.confirm_sound = CANCEL_STREAM
	special_sound.disabled_confirm_sound = DISABLED_STREAM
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
	expect_same(special_player.stream, CANCEL_STREAM, "鼠标激活特殊条目由被激活条目视图播放其类型样式音频")
	expect_null(enabled_player.stream, "原焦点视图不错误播放被激活条目的音频")
	expect_same(special_view.get_feedback_player(), special_player, "特殊条目复用自己的播放器")
	controller.presenter.skin.id_styles[&"disabled"] = special_style
	special_player.stop()
	special_player.stream = null
	expect_true(controller.router.activate_entry(&"disabled"), "鼠标激活禁用条目仍被路由")
	expect_same(disabled_player.stream, DISABLED_STREAM, "禁用激活由被激活条目视图读取样式上的禁用确认音")
	expect_true(controller.router.focus_entry(&"hidden"), "鼠标悬停入口仍被路由")
	enabled_player.stop()
	disabled_player.stop()
	disabled_player.stream = null
	var direct_result: MenuResult = controller.stack.dispatch(MenuIntent.confirm())
	expect_eq(direct_result.kind, MenuResult.Kind.SUBMITTED, "直接派发仍正常提交")
	expect_null(enabled_player.stream, "绕过 Router 直接调用 MenuStack 不会自动播放")
	expect_null(disabled_player.stream, "直接派发也不触发其它视图的播放器")
	await _free_sound_controller(controller)
