@tool
@icon("res://addons/menu_box/icons/menu_entry.svg")
class_name MenuEntry
extends Node


##
## 场景中的菜单条目声明节点。
##
## 保存检查器中可编辑的初始字段，由所属 [MenuPage] 递归收集并转换为 [MenuEntryState]。[br]
## 节点只是会话模板，运行时的焦点、可用性和 metadata 变化由 [MenuSession] 保存。
##


@export_group("Entry Definition")
## 条目的稳定标识，在所属页面内必须非空且唯一。[br]
## [method to_state] 将其复制到 [member MenuEntryState.id]。[method MenuPage.create_session]
## 收集为空或重复的标识时推送错误，并使本次会话创建返回 null。
@export var entry_id: StringName = &""

## 条目的业务类型。[br]
## 原样复制到 [member MenuEntryState.kind]，展示器按它保留或替换对应视图。[br]
## 插件不根据该值选择动作，动作始终由 [MenuContext] 注册的处理器决定。
@export var kind: StringName = &"button"

## 该条目专用视图的场景，使用展示器的常规视图优先级。[br]
## 非 null 时由 [method to_state] 复制到 [member MenuEntryState.view_scene]。[br]
## [br]
## [MenuPresenter] 为每个条目实例化一次，根节点必须是 Control。自定义根脚本可继承
## [MenuEntryView] 并实现 [method MenuEntryView._render_entry_view]。[br]
## 无效场景会被释放并回退到工厂、全局视图场景或通用视图。
@export var view_scene: PackedScene = null

## 条目的业务值，可为任意 Variant。[br]
## 原样赋给 [member MenuEntryState.value]。metadata 中没有 value_text 时，[br]
## 通用视图把非 null 值转为字符串显示，null 显示为空。[br]
## 数组、字典或对象只复制引用，不深拷贝。
@export var value: Variant = null

## 条目标题文本。[br]
## 非空时由 [method to_state] 写入 [code]metadata[&"label"][/code]，
## 留空时不写该键。[br]
## 通用视图缺少该键时显示 [member entry_id]。[member extra] 中的非空同键值会覆盖本字段。
@export var label: String = ""

## 条目值的显示文本。[br]
## 非空时由 [method to_state] 写入 [code]metadata[&"value_text"][/code]，
## 留空时不写该键。[br]
## 通用视图缺少该键时回退为字符串化的 [member value]。[member extra] 中的非空同键值
## 会覆盖本字段。
@export var value_text: String = ""

## 条目初始是否允许确认。[br]
## 复制到 [member MenuEntryState.is_enabled]。禁用只影响确认是否被接受，不改变可见性。[br]
## 能否仍被聚焦由 [member NavigationPolicy.can_focus_disabled] 决定。[br]
## 运行时应通过 [method MenuSession.set_entry_enabled] 修改状态并修复焦点。
@export var is_enabled: bool = true

## 条目初始是否可见。[br]
## 复制到 [member MenuEntryState.is_visible]。隐藏条目仍保留声明与状态，[br]
## 但聚焦与确认检查会拒绝它，展示器也会隐藏对应视图。[br]
## 运行时应通过 [method MenuSession.set_entry_visible] 修改以触发焦点修复和通知。
@export var is_visible: bool = true

## 条目初始是否允许获得焦点。[br]
## 复制到 [member MenuEntryState.can_focus]。为 [code]false[/code] 时无法被聚焦，[br]
## 确认或激活该条目也会被拒绝。运行时应通过 [method MenuSession.set_entry_focusable] 修改。
@export var can_focus: bool = true

## 条目在页面中的逻辑位置。[br]
## 复制到 [member MenuEntryState.position]，供网格与空间导航策略读取。线性策略不依赖该坐标。[br]
## 坐标不要求是像素位置。修改本字段不会移动任何 Control，也不会改变已有会话状态。
@export var position: Vector2 = Vector2.ZERO

## 附加到元数据的自定义键值。[br]
## [method to_state] 把键经字符串转为 [code]StringName[/code]，转换后为空则跳过，
## 值为 null 的项也跳过。[br]
## 非空值在 [member label] 与 [member value_text] 之后写入，同名键会覆盖这两个字段的键。[br]
## 字典内容不会整体存入状态，值按 Variant 引用传递，不深拷贝。
@export var extra: Dictionary[Variant, Variant] = {}

@export_group("Embedded Scene")
## 可选的内嵌菜单配置。[br]
## 非 null 时由 [MenuEntryViewEmbedded] 读取场景、焦点高亮与暂停规则。
## 字段为空时依次继承 [member MenuPage.embedded_config] 和项目全局内嵌配置。
@export var embedded_config: MenuEmbeddedConfig = null

## 可直接作为内嵌内容借用的已有节点。[br]
## 非 null 时优先于 [member embedded_config] 中的场景，每次进入菜单时从该节点复制一份，
## 原节点归调用方所有，不被菜单修改。仅适合可安全复制的 Control 子树。
@export var embedded_source: Control = null


## 把当前节点声明转换为独立的运行时条目状态。[br]
## 每次调用都新建 [MenuEntryState]，复制标识、类型、值、启用、可见、聚焦与位置，[br]
## 并按 [member label]、[member value_text]、[member extra] 的规则组装新的 metadata 字典。[br]
## 不读取或修改任何会话，也不写入缓存。空或重复的 [member entry_id] 留到 [MenuPage] 收集时校验。[br]
## 返回新建的非 null 状态。其中的引用类型值与原节点共享，不深拷贝。
func to_state() -> MenuEntryState:
	var state: MenuEntryState = MenuEntryState.new(entry_id, kind, value)
	state.view_scene = view_scene
	state.is_enabled = is_enabled
	state.is_visible = is_visible
	state.can_focus = can_focus
	state.position = position
	if not label.is_empty():
		state.metadata[&"label"] = label
	if not value_text.is_empty():
		state.metadata[&"value_text"] = value_text
	for key: Variant in extra:
		var metadata_key: StringName = StringName(str(key))
		if not metadata_key.is_empty() and extra[key] != null:
			state.metadata[metadata_key] = extra[key]
	if embedded_config != null:
		state.metadata[&"embedded_config"] = embedded_config
	if embedded_source != null:
		state.metadata[&"embedded_source"] = embedded_source
	return state
