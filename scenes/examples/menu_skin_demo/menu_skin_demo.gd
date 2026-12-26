extends MenuShowcaseBase


##
## 皮肤与自定义样式演示。
##
## 同一组菜单在零值继承、Blue 预设、Deltarune 预设与自定义分层样式之间实时切换，[br]
## 右侧显示当前资源、样式查找顺序与每个条目命中的层级。[br]
## 界面、皮肤与菜单节点声明在场景树中，脚本只负责绑定、更新显示与处理交互。
##


## 本演示的页面标识。
const PAGE_ID: StringName = &"skin_demo"

## Blue 预设资源路径。
const BLUE_SKIN_PATH: String = "res://addons/menu_box/resources/menu_skins/blue.tres"

## Deltarune 预设资源路径（使用插件自带字体）。
const DELTARUNE_SKIN_PATH: String = "res://addons/menu_box/resources/menu_skins/deltarune.tres"

## 自定义分层皮肤资源路径。
const CUSTOM_SKIN_PATH: String = "res://scenes/examples/menu_skin_demo/custom_skin.tres"

## 零值继承模式标识。
const SKIN_ZERO: StringName = &"zero"

## Blue 预设模式标识。
const SKIN_BLUE: StringName = &"blue"

## Deltarune 预设模式标识。
const SKIN_DELTARUNE: StringName = &"deltarune"

## 自定义分层模式标识。
const SKIN_CUSTOM: StringName = &"custom"

## 皮肤标签顺序。
const SKIN_ORDER: Array[StringName] = [SKIN_ZERO, SKIN_BLUE, SKIN_DELTARUNE, SKIN_CUSTOM]


## 当前活动会话。
var _session: MenuSession = null

## 当前皮肤模式标识。
var _active_key: StringName = SKIN_ZERO

## 场景中声明的菜单条目，用于按 id / kind / default 统计命中层级。
var _skin_entries: Array[MenuEntry] = []

## 缓存的预设资源：模式标识 → MenuSkin。
var _loaded_skins: Dictionary[StringName, MenuSkin] = {}


## 菜单控制器绑定。
@onready var _controller: MenuController = $MenuController

## 输入路由器绑定。
@onready var _router: MenuInputRouter = $MenuInputRouter

## 菜单展示器绑定。
@onready var _presenter: MenuPresenter = $MenuPresenter

## 四个皮肤标签按钮绑定。
@onready var _tabs: Dictionary[StringName, Button] = {
	SKIN_ZERO: %SkinTab_zero,
	SKIN_BLUE: %SkinTab_blue,
	SKIN_DELTARUNE: %SkinTab_deltarune,
	SKIN_CUSTOM: %SkinTab_custom,
}

## 当前皮肤名称标签绑定。
@onready var _skin_name_label: Label = %CurrentSkinLabel

## 当前皮肤资源说明标签绑定。
@onready var _skin_source_label: Label = %SkinSourceLabel

## 当前样式命中情况标签绑定。
@onready var _lookup_label: Label = %SkinLookupLabel

## 最近一次确认或拒绝的反馈标签绑定。
@onready var _feedback_label: Label = %SkinFeedbackLabel


## 绑定返回按钮与标题，启动菜单并应用默认的零值继承皮肤。
func _ready() -> void:
	back_button = %BackToHubButton
	page_title_label = %PageTitle
	_controller.setup()
	_session = _controller.stack.get_active_session()
	_controller.stack.action_rejected.connect(_on_action_rejected)
	var page: MenuPage = _controller.get_page(PAGE_ID)
	if page != null:
		for child: Node in page.get_children():
			if child is MenuEntry:
				_skin_entries.append(child as MenuEntry)
	_apply_skin(SKIN_ZERO)


## 返回模式的显示名。
func _skin_title(p_key: StringName) -> String:
	match p_key:
		SKIN_ZERO:
			return "零值继承 · MenuSkin + 菜单项样式"
		SKIN_BLUE:
			return "Blue · 内置预设"
		SKIN_DELTARUNE:
			return "Deltarune · 内置预设"
		_:
			return "自定义分层 · default / kind / id"


## 把皮肤模式解析为真实资源，资源缺失时返回 null 并报告。
func _resolve_skin(p_key: StringName) -> MenuSkin:
	match p_key:
		SKIN_ZERO:
			return _make_zero_skin()
		SKIN_BLUE:
			return _load_cached_skin(SKIN_BLUE, BLUE_SKIN_PATH)
		SKIN_DELTARUNE:
			return _load_cached_skin(SKIN_DELTARUNE, DELTARUNE_SKIN_PATH)
		_:
			return _load_cached_skin(SKIN_CUSTOM, CUSTOM_SKIN_PATH)


## 零值继承在运行时新建空白皮肤，不引用任何预设文件。
func _make_zero_skin() -> MenuSkin:
	var neutral: MenuSkin = MenuSkin.new()
	neutral.default_style = MenuEntryStyle.new()
	return neutral


## 按模式缓存并加载静态皮肤资源，缺失时保留空结果。
func _load_cached_skin(p_key: StringName, p_path: String) -> MenuSkin:
	if not _loaded_skins.has(p_key):
		var skin: MenuSkin = load(p_path) as MenuSkin
		if skin != null:
			_loaded_skins[p_key] = skin
	return _loaded_skins.get(p_key) as MenuSkin


## 标签点击或数字键切换皮肤：先释放标签焦点，再换皮肤并让展示器刷新。
func _on_tab_pressed(p_key: StringName) -> void:
	for key: StringName in SKIN_ORDER:
		var tab: Button = _tabs[key] as Button
		tab.release_focus()
	_apply_skin(p_key)


## 应用指定皮肤，并从实际资源读取各层级的命中条目。
func _apply_skin(p_key: StringName) -> void:
	if _presenter == null or _session == null:
		return
	var skin: MenuSkin = _resolve_skin(p_key)
	_active_key = p_key
	for key: StringName in SKIN_ORDER:
		set_tab_active(_tabs[key], key == p_key)
	_presenter.skin = skin
	_presenter.refresh()
	_skin_name_label.text = _skin_title(p_key)
	_update_info(p_key, skin)
	_feedback_label.text = "已切换皮肤：%s · 焦点与条目值保留" % _skin_title(p_key).get_slice(" · ", 0)


## 数字键 1–4 切换皮肤。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var offset: int = key.keycode - KEY_1
	if offset < 0 or offset >= SKIN_ORDER.size():
		return
	get_viewport().set_input_as_handled()
	_on_tab_pressed(SKIN_ORDER[offset])


## 更新当前资源说明和每个条目的 id / kind / default 命中层级。
func _update_info(p_key: StringName, p_skin: MenuSkin) -> void:
	var source: String = ""
	match p_key:
		SKIN_ZERO:
			source = (
				"资源：运行时新建 MenuSkin + 零值 MenuEntryStyle.new()。\n"
				+ "零值字段不额外限制尺寸、间距、字体或面板；四条都不命中 id/kind，统一继承视图内置中性外观。"
			)
		SKIN_BLUE:
			source = (
				"资源：%s\n"
				+ "直接赋给 MenuPresenter.skin 的内置预设；使用插件自带样式，不改写资源文件。"
			) % BLUE_SKIN_PATH
		SKIN_DELTARUNE:
			source = (
				"资源：%s\n"
				+ "直接赋给 MenuPresenter.skin 的内置预设；像素风字体与面板由预设和插件自带字体提供。"
			) % DELTARUNE_SKIN_PATH
		_:
			source = (
				"资源：%s\n"
				+ "静态 MenuSkin；default_style 保持零值，kind_styles[choice] 用青色，"
				+ "id_styles[difficulty] 用金色。"
			) % CUSTOM_SKIN_PATH
	_skin_source_label.text = source
	var lines: PackedStringArray = PackedStringArray()
	if p_skin == null:
		lines.append("皮肤资源未加载：请检查预设路径与导入状态。")
	else:
		lines.append("条目命中层级（id > kind > default）：")
		for entry: MenuEntry in _skin_entries:
			var id: StringName = entry.entry_id
			var kind: StringName = entry.kind
			var tier: String = "default_style"
			if p_skin.id_styles.has(id):
				tier = "id_styles[%s]" % str(id)
			elif p_skin.kind_styles.has(kind):
				tier = "kind_styles[%s]" % str(kind)
			elif p_skin.default_style == null:
				tier = "未匹配 · 视图内置外观"
			lines.append("· %s → %s" % [entry.label, tier])
	if p_key == SKIN_ZERO:
		lines.append("四条都未设置 id / kind 覆盖；default 为全零值，不会额外绘制面板或限制尺寸。")
	_lookup_label.text = "\n".join(lines)


## 没有登记业务动作的皮肤示例条目被确认时给出提示，不写入任何业务状态。
func _on_action_rejected(p_entry_id: StringName, p_reason: MenuResult.RejectionReason) -> void:
	if _feedback_label == null:
		return
	if p_reason == MenuResult.RejectionReason.ACTION_NOT_FOUND:
		var entry: MenuEntryState = _session.get_entry(p_entry_id) if _session != null else null
		var title_text: String = str(p_entry_id)
		if entry != null:
			title_text = str(entry.metadata.get(&"label", str(p_entry_id)))
		_feedback_label.text = "最近确认：「%s」仅用于皮肤展示，未登记业务动作" % title_text
