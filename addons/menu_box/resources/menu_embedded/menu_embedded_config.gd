@tool
@icon("res://addons/menu_box/icons/menu_entry_view.svg")
class_name MenuEmbeddedConfig
extends Resource


##
## 内嵌菜单的外观与交互配置。
##
## 可同时挂在条目、页面和项目默认资源上。条目覆盖页面，页面覆盖项目默认值。[br]
## 只有显式开启的覆盖项才参与继承，未开启的布尔字段不会意外关闭上层设置。
##


## 外层条目何时进入内层菜单。
enum ActivationMode {
	ON_CONFIRM, ## 外层焦点落在条目上只高亮槽位，确认后才进入内层。
	ON_FOCUS, ## 外层焦点落入条目就立即进入内层，适合始终展开的编辑区域。
}


## 项目设置中保存全局默认配置路径的键。
const PROJECT_SETTING: String = "menu_box/embedded/default_config"

## 未设置项目项时使用的内置默认资源。
const DEFAULT_RESOURCE: String = (
	"res://addons/menu_box/resources/menu_embedded/"
	+ "default_embedded.tres"
)


@export_group("Scene")
## 要实例化的内嵌场景，根节点应为 Control。[br]
## 通常在其中放置独立的 MenuController 管理内层菜单。
@export var scene: PackedScene = null

## 获得外层的焦点时，在内层哪段控件上叠加高亮。[br]
## 相对内嵌场景根节点。留空或找不到时按整条目规则处理。
@export var focus_target_path: NodePath = NodePath("")

@export_group("Highlight")
## 是否允许高亮整个外层选项作为目标找不到时的回退。
@export var override_highlight_whole_option: bool = false

## 找不到指定目标时是否高亮整个外层选项。
@export var highlight_whole_option: bool = true

## 是否采用当前 MenuSkin 的 focused_panel 作为外层高亮。
@export var override_use_skin_highlight: bool = false

## 为 true 且皮肤提供聚焦面板时优先使用皮肤的样式。
@export var use_skin_highlight: bool = true

## 自定义的外层高亮样式。[br]
## 皮肤高亮关闭或不可用时使用。仍为空时绘制通用半透明金色描边。
@export var focus_style: StyleBox = null

## 内层接管输入时保留在外层槽位上的弱高亮样式。[br]
## 内层交互期间自动采用分层高亮：外层低对比标记当前槽位，内层强调实际获得
## 焦点的控件。仅在外层条目聚焦且内层交互期间生效。[br]
## 按条目、页面、项目默认值的顺序取最具体的非空样式。全部为空时使用内置的
## 通用弱高亮，不改变未进入内层时的 [member focus_style] 或皮肤整项高亮。
@export var active_outer_style: StyleBox = null

## 内层接管输入时强调当前内层焦点控件的样式。[br]
## 自动跟随内层菜单的真实焦点，不依赖固定节点路径或内层控件自绘。
## 保留空值时使用当前皮肤的高亮面板，皮肤也没有时使用通用金色描边。
## 自定义固定目标 [member focus_target_path] 适用于不做焦点跟随的静态强调。
@export var inner_focus_style: StyleBox = null

@export_group("Activation")
## 是否在进入内层的方式上采用本层设置。
@export var override_activation_mode: bool = false

## 进入内层的方式。[br]
## 默认确认后进入：外层可先浏览同级槽位，按确认或点击当前条目才创建并接管内层。[br]
## 开启覆盖并改为 [constant ActivationMode.ON_FOCUS] 可恢复随外层焦点自动展开的行为。
@export var activation_mode: ActivationMode = ActivationMode.ON_CONFIRM

@export_group("Outer Pause")
## 是否在外层菜单处理该条目时暂停外层并转发操作给内层。
@export var override_pause_outer: bool = false

## 是否暂停外层菜单。关闭后确认只打开内层，不拦截方向等操作。
@export var pause_outer: bool = true

## 打开内嵌菜单时叠加在外层上的变暗浓度。[br]
## 负值表示继承上层，最终默认是 0.0，即完全不改变外层亮度。
@export_range(-1.0, 1.0, 0.01, "suffix:%") var dim_outer: float = -1.0

@export_group("Instance Lifetime")
## 每次进入时是否丢弃旧实例并重新创建内嵌内容。
@export var override_recreate_on_enter: bool = false

## 为 true 时每次打开都从场景或来源节点重新创建，内层状态不跨次保留。
@export var recreate_on_enter: bool = true

@export_group("Disabled Appearance")
## 禁用条目是否改变内嵌内容的外观。
@export var override_disabled_appearance: bool = false

## 是否在内嵌控件上叠加禁用颜色。
@export var disabled_appearance: bool = true

## 禁用时叠加的颜色，默认继承皮肤样式或全局设置。
@export var override_disabled_modulate: bool = false

## 禁用时叠加的乘法颜色。alpha 越小越透明。
@export var disabled_modulate: Color = Color.WHITE

## 是否只给指定路径的控件加禁用颜色。
@export var override_disabled_paths: bool = false

## 只对 [member disabled_paths] 的控件应用禁用外观。[br]
## 默认 false，对全部内嵌内容应用，包括嵌套的按钮和标签。
@export var disabled_selected_only: bool = false

## 需要单独应用禁用外观的节点路径，相对内嵌场景根节点。
@export var disabled_paths: Array[NodePath] = []


## 读取当前项目采用的全局默认配置。[br]
## 项目设置为空、路径无效或资源类型不符时回退到内置资源。[br]
## 返回配置资源或 null。无副作用。
static func get_project_config() -> MenuEmbeddedConfig:
	var configured: Variant = ProjectSettings.get_setting(PROJECT_SETTING, DEFAULT_RESOURCE)
	var path: String = str(configured)
	if path.is_empty():
		path = DEFAULT_RESOURCE
	if ResourceLoader.exists(path):
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is MenuEmbeddedConfig:
			return loaded as MenuEmbeddedConfig
	return null


## 返回条目有效场景、页面和全局三层中最后指定的非空对象。[br]
## [param p_layers] 按从最通用到最具体的顺序传入。[br]
## null 项被跳过。[br]
## [param p_property] 是这些资源上的属性名。没有匹配时返回 [param p_fallback]。
static func resolve_property(
	p_layers: Array[MenuEmbeddedConfig],
	p_property: StringName,
	p_fallback: Variant,
) -> Variant:
	for index: int in range(p_layers.size() - 1, -1, -1):
		var config: MenuEmbeddedConfig = p_layers[index]
		if config == null:
			continue
		var value: Variant = config.get(p_property)
		if value != null:
			return value
	return p_fallback


## 从三层配置解析一个布尔覆盖字段。[br]
## [param p_override_property] 为 true 的那层采用对应的 [param p_value_property]。[br]
## 否则继续向上，都没有显式覆盖时返回 [param p_fallback]。
static func is_toggle_enabled(
	p_layers: Array[MenuEmbeddedConfig],
	p_override_property: StringName,
	p_value_property: StringName,
	p_fallback: bool,
) -> bool:
	for index: int in range(p_layers.size() - 1, -1, -1):
		var config: MenuEmbeddedConfig = p_layers[index]
		if config == null or not bool(config.get(p_override_property)):
			continue
		return bool(config.get(p_value_property))
	return p_fallback


## 按从通用到具体的配置层解析进入内层的方式。[br]
## 只采信开启 [member override_activation_mode] 的最具体层。全部未覆盖时，[br]
## 返回 [param p_fallback]，默认是确认后进入。[br]
## [param p_layers] 的顺序与 [method is_toggle_enabled] 相同。[br]
## [param p_fallback] 用作没有任何覆盖时的默认方式。
static func resolve_activation_mode(
	p_layers: Array[MenuEmbeddedConfig],
	p_fallback: ActivationMode = ActivationMode.ON_CONFIRM,
) -> ActivationMode:
	for index: int in range(p_layers.size() - 1, -1, -1):
		var config: MenuEmbeddedConfig = p_layers[index]
		if config != null and config.override_activation_mode:
			return config.activation_mode
	return p_fallback


## 按项目、页面、条目三层合并后的有效场景判断内嵌内容是否可用。[br]
## [param p_entry] 是要检查的条目状态。[br]
## 读取其内嵌元数据但不修改它。[br]
## 返回最具体一层指定的场景，没有任何场景或路径类型不符时返回 null。[br]
## 仅配置变暗、高亮等外观覆盖并不会凭空创建内嵌内容，此时仍采用普通条目视图。
static func resolve_entry_scene(p_entry: MenuEntryState) -> PackedScene:
	if p_entry == null:
		return null
	var layers: Array[MenuEmbeddedConfig] = []
	var project: MenuEmbeddedConfig = get_project_config()
	if project != null:
		layers.append(project)
	var page_value: Variant = p_entry.metadata.get(&"embedded_page_config")
	if page_value is MenuEmbeddedConfig and page_value != project:
		layers.append(page_value as MenuEmbeddedConfig)
	var entry_value: Variant = p_entry.metadata.get(&"embedded_config")
	if entry_value is MenuEmbeddedConfig and entry_value != project:
		layers.append(entry_value as MenuEmbeddedConfig)
	var resolved: Variant = resolve_property(layers, &"scene", null)
	return resolved as PackedScene if resolved is PackedScene else null
