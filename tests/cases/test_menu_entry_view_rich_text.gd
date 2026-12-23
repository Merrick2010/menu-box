extends MenuTestCase


##
## 默认条目视图的富文本显示与内嵌原尺寸图标测试。
##


## 图标测试资源，导入后为 16×16 的 SVG。
const ICON_PATH: String = "res://addons/menu_box/icons/menu_box.svg"


## 等待场景树处理布局与富文本排版。
func _wait_rich_frames(p_count: int = 3) -> void:
	for index: int in range(p_count):
		await (Engine.get_main_loop() as SceneTree).process_frame


## 创建使用真实条目快照的默认视图。
func _mount_rich_view(
	p_title: String,
	p_value_text: String,
	p_mode: MenuEntryViewDefault.DisplayMode,
) -> MenuEntryViewDefault:
	var view: MenuEntryViewDefault = MenuEntryViewDefault.new()
	view.display_mode = p_mode
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var entry: MenuEntryState = MenuEntryState.new(&"rich_row", &"button", null)
	entry.metadata[&"label"] = p_title
	entry.metadata[&"value_text"] = p_value_text
	view.apply_state(entry)
	await _wait_rich_frames()
	return view


## 默认纯文本完整保留其它 BBCode，只把有效图片标记转换为原生排版。
func test_plain_mode_escapes_bbcode_but_keeps_inline_icons() -> void:
	var view: MenuEntryViewDefault = await _mount_rich_view(
		"[b]加粗？[/b] & [color=red]红[/color]",
		"[i]值[/i]",
		MenuEntryViewDefault.DisplayMode.PLAIN_TEXT,
	)
	expect_eq(view.display_mode, MenuEntryViewDefault.DisplayMode.PLAIN_TEXT, "纯文本是默认模式")
	var ordinary: Label = view.get("_name_label") as Label
	expect_true(ordinary.visible, "无图标时仍用旧 Label 显示")
	expect_eq(ordinary.text, "[b]加粗？[/b] & [color=red]红[/color]", "纯文本标签原样显示")
	expect_eq(
		(view.get("_value_label") as Label).text,
		"[i]值[/i]",
		"普通值也不解析 BBCode"
	)
	expect_eq(view.find_children("*", "RichTextLabel", true, false).size(), 0, "普通文本不创建富文本子节点")
	var entry: MenuEntryState = MenuEntryState.new(&"rich_row", &"button", &"ignored")
	entry.metadata[&"label"] = "[b]标题[/b] [img]%s[/img] 后缀" % ICON_PATH
	entry.metadata[&"value_text"] = "前缀 [i]原样[/i] [img]%s[/img]尾" % ICON_PATH
	view.apply_state(entry)
	var rich_title: RichTextLabel = view.get("_rich_name_label") as RichTextLabel
	var rich_value: RichTextLabel = view.get("_rich_value_label") as RichTextLabel
	expect_not_null(rich_title, "标题含有效内嵌图标时启用富文本")
	expect_true(rich_title.visible, "图标标题使用富文本控件")
	expect_false(ordinary.visible, "图标标题不重复显示在普通标签")
	expect_eq(
		rich_title.text,
		"[lb]b]标题[lb]/b] [img]%s[/img] 后缀" % ICON_PATH,
		"标题仅图标标签被转换"
	)
	expect_eq(rich_title.get_parsed_text(), "[b]标题[/b]   后缀", "纯文本模式不解析标题的加粗标签")
	expect_not_null(rich_value, "值含有效内嵌图标时启用富文本")
	expect_true(rich_value.visible, "图标值使用富文本控件")
	expect_eq(
		rich_value.text,
		"前缀 [lb]i]原样[lb]/i] [img]%s[/img]尾" % ICON_PATH,
		"值中其它 BBCode 全部转义"
	)
	expect_false((view.get("_value_label") as Label).visible, "图标值不重复显示在普通标签")
	view.queue_free()
	await _wait_rich_frames()


## 富文本模式解析标题和值的完整 BBCode，并与纯文本模式双向切换复用控件。
func test_rich_mode_parses_full_bbcode_and_switches_back() -> void:
	var view: MenuEntryViewDefault = await _mount_rich_view(
		"[b]粗体[/b] [color=#ff3322]颜色[/color] [center]居中[/center]",
		"[i]说明[/i] [u]图标[/u]",
		MenuEntryViewDefault.DisplayMode.PLAIN_TEXT,
	)
	expect_eq(view.find_children("*", "RichTextLabel", true, false).size(), 0, "普通标题和值初始不创建富文本控件")
	view.display_mode = MenuEntryViewDefault.DisplayMode.RICH_TEXT
	await _wait_rich_frames()
	var title: RichTextLabel = view.get("_rich_name_label") as RichTextLabel
	var value: RichTextLabel = view.get("_rich_value_label") as RichTextLabel
	expect_not_null(title, "切到富文本后创建标题控件")
	expect_not_null(value, "切到富文本后创建值控件")
	if title == null or value == null:
		view.queue_free()
		await _wait_rich_frames()
		return
	expect_true(title.visible and value.visible, "标题和值均由富文本控件显示")
	expect_false((view.get("_name_label") as Label).visible, "富文本模式隐藏普通标题")
	expect_false((view.get("_value_label") as Label).visible, "富文本模式隐藏普通值")
	expect_eq(
		title.text,
		"[b]粗体[/b] [color=#ff3322]颜色[/color] [center]居中[/center]",
		"标题原样交给 BBCode 解析",
	)
	expect_eq(title.get_parsed_text(), "粗体 颜色 居中", "标题标签解析为文字而非字面输出")
	expect_eq(value.text, "[i]说明[/i] [u]图标[/u]", "值的 BBCode 同样原样解析")
	expect_eq(value.get_parsed_text(), "说明 图标", "值标签被解析")
	expect_true(title.bbcode_enabled and value.bbcode_enabled, "两个富文本控件启用 BBCode")
	view.display_mode = MenuEntryViewDefault.DisplayMode.PLAIN_TEXT
	await _wait_rich_frames()
	expect_true((view.get("_name_label") as Label).visible, "切回纯文本恢复旧标题控件")
	expect_false(title.visible, "切回纯文本隐藏富文本标题")
	expect_false(value.visible, "切回纯文本隐藏富文本值")
	expect_eq(title.text, "", "隐藏的富文本标题不保留旧解析内容")
	expect_eq(value.text, "", "隐藏的富文本值不保留旧解析内容")
	expect_eq(
		(view.get("_name_label") as Label).text,
		"[b]粗体[/b] [color=#ff3322]颜色[/color] [center]居中[/center]",
		"切回纯文本后 BBCode 字面显示"
	)
	expect_eq(view.find_children("*", "RichTextLabel", true, false).size(), 2, "再次切换复用原富文本控件")
	view.queue_free()
	await _wait_rich_frames()


## 省略宽高的内嵌图标在两种模式下保持资源原始尺寸，不强制缩放到文字行高。
func test_inline_icon_keeps_original_texture_size() -> void:
	var value_markup: String = "[img]%s[/img]" % ICON_PATH
	var view: MenuEntryViewDefault = await _mount_rich_view(
		"",
		value_markup,
		MenuEntryViewDefault.DisplayMode.RICH_TEXT,
	)
	var value: RichTextLabel = view.get("_rich_value_label") as RichTextLabel
	expect_not_null(value, "单独图标值创建富文本控件")
	if value == null:
		view.queue_free()
		await _wait_rich_frames()
		return
	await _wait_rich_frames()
	var icon_texture: Texture2D = load(ICON_PATH) as Texture2D
	expect_not_null(icon_texture, "图标纹理可以加载")
	if icon_texture == null:
		view.queue_free()
		await _wait_rich_frames()
		return
	expect_eq(value.text, value_markup, "省略宽高时不追加尺寸标签")
	expect_eq(value.get_content_width(), icon_texture.get_width(), "图标排版宽度等于纹理原始宽度")
	expect_true(value.get_content_height() >= icon_texture.get_height(), "图标排版高度容纳原始纹理高度")
	view.queue_free()
	await _wait_rich_frames()
