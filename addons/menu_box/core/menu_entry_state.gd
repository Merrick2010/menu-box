@tool
@icon("res://addons/menu_box/icons/menu_entry_state.svg")
class_name MenuEntryState
extends RefCounted


##
## 菜单条目的运行时状态。
##
## 保存导航、确认与展示所需的条目数据，不持有视图节点，也不发起动作或发出通知。[br]
## 由 [method MenuEntry.to_state] 从场景声明生成，或直接用 [code]MenuEntryState.new()[/code]
## 创建，之后作为 [member MenuState.entries] 的元素参与导航和确认。[br]
## 字段都是公开可写的纯数据。直接改写字段或 [member metadata] 不会发出
## [signal MenuSession.changed]，也不会修复焦点，应通过 [MenuSession] 的
## [code]set_entry_*()[/code] 方法或 [method MenuSession.upsert_entry] 写入。[br]
## [member id] 必须非空且在所属页面内唯一，由 [method MenuState.replace_entries] 校验。
## 插入状态后不要直接修改 [member id]，查找和焦点都用它作为键。[br]
## [member kind] 只是业务与视图工厂约定的标识，核心不会按它执行特定行为。
##


## 条目的稳定标识，默认 [code]&""[/code]。[br]
## 插入 [MenuState] 前必须非空且在页面内唯一，否则 [method MenuState.replace_entries] 会拒绝，
## [method MenuState.upsert_entry] 也会拒绝空标识。[br]
## 插入后不要直接修改，[method MenuState.find_entry] 与 [member MenuState.focus_id] 都以它为键。
var id: StringName = &""

## 条目的业务类型标识，默认 [code]&"button"[/code]。[br]
## 可取 [code]&"toggle"[/code]、[code]&"slider"[/code] 或项目自定义的任意 [StringName]，
## 核心不校验也不解释它。[br]
## 业务动作可据此区分条目，视图工厂与 [MenuPresenter] 也可按它选择或保留控件。
var kind: StringName = &"button"

## 条目当前是否允许确认，默认 [code]true[/code]。[br]
## 为 [code]false[/code] 时，确认与激活意图都会以 [code]ENTRY_DISABLED[/code] 被拒绝。[br]
## 禁用条目能否被聚焦取决于传入的 [code]allow_disabled_focus[/code] 或
## [member NavigationPolicy.can_focus_disabled]，默认不能。[br]
## 通过 [method MenuSession.set_entry_enabled] 修改会触发焦点修复与通知。
var is_enabled: bool = true

## 条目当前是否可见，默认 [code]true[/code]。[br]
## 为 [code]false[/code] 时条目对象仍保留在 [member MenuState.entries] 中，
## 但导航会跳过它，聚焦或激活它都会被拒绝。[br]
## 通过 [method MenuSession.set_entry_visible] 修改会触发焦点修复与通知。
var is_visible: bool = true

## 条目当前是否允许获得焦点，默认 [code]true[/code]。[br]
## 为 [code]false[/code] 时方向导航不会选中它，直接聚焦或激活它会以
## [code]ENTRY_NOT_FOCUSABLE[/code] 被拒绝。[br]
## 它不影响 [member is_enabled]，修改请用 [method MenuSession.set_entry_focusable]。
var can_focus: bool = true

## 条目当前携带的业务值，默认 [code]null[/code]。[br]
## 可为任意 [Variant]，核心不校验类型也不解释内容，实际含义由业务决定。[br]
## 默认视图在缺少 [code]metadata[&"value_text"][/code] 时显示 [code]str()[/code] 转换后的文本。[br]
## 通过 [method MenuSession.set_entry_value] 写入会通知视图，但不会触发确认或动作。
var value: Variant = null

## 条目在页面中的逻辑位置，默认 [code]Vector2.ZERO[/code]，无固定单位。[br]
## 由调用方自行填写，不随控件布局自动更新，由 [GridNavigationPolicy] 与
## [SpatialNavigationPolicy] 读取来计算候选，[LinearNavigationPolicy] 不使用它。[br]
## 通过 [method MenuSession.set_entry_position] 修改后，导航策略在下一次移动时读取新值。
var position: Vector2 = Vector2.ZERO

## 条目附带的自定义数据，默认空字典，键为非空 [StringName]。[br]
## 默认视图读取 [code]&"label"[/code] 作为标题（缺省回退为 [member id]）和
## [code]&"value_text"[/code] 作为值文本（缺省回退为字符串化的 [member value]），
## 其他键可自由存放业务数据。[br]
## [method MenuEntry.to_state] 会写入非空标题、值文本和 [member MenuEntry.extra] 中的非空值。[br]
## 直接修改本字典不会发出 [signal MenuSession.changed]，需再调用会话方法通知视图。
var metadata: Dictionary[StringName, Variant] = {}

## 条目专用的视图场景，默认 null。[br]
## [method MenuEntry.to_state] 从 [member MenuEntry.view_scene] 复制此引用。
## [MenuPresenter] 创建该条目的视图时优先实例化它；根节点必须是 Control，[br]
## 实例化失败会释放无效节点并回退到工厂、全局场景或默认视图。
var view_scene: PackedScene = null


## 创建条目运行时状态。
##
## 只设置 [member id]、[member kind] 与 [member value]。[br]
## 其余字段保持初始值：[member is_enabled]、[member is_visible] 与 [member can_focus]
## 均为 [code]true[/code]，[member position] 为 [code]Vector2.ZERO[/code]，
## [member metadata] 为空字典。[br]
## 不会把条目加入任何 [MenuState]，也不校验标识是否为空或唯一。[br]
## [param p_id] 稳定的条目标识，默认空 [StringName]，插入页面状态前必须改为非空唯一值。[br]
## [param p_kind] 业务类型标识，默认 [code]&"button"[/code]，不校验取值。[br]
## [param p_value] 条目携带的任意初始值，默认 [code]null[/code]，不校验类型也不复制。
func _init(p_id: StringName = &"", p_kind: StringName = &"button", p_value: Variant = null) -> void:
	id = p_id
	kind = p_kind
	value = p_value
