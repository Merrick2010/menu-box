@tool
@icon("res://addons/menu_box/icons/menu_intent.svg")
class_name MenuIntent
extends RefCounted


##
## 菜单意图的值对象。
##
## 输入路由与视图交互只把动作翻译成意图，不直接修改菜单状态。[br]
## 意图本身只是请求数据：创建和修改字段都不会改变焦点、切页或发出信号，
## 需交给 [method MenuStack.dispatch] 或 [method MenuSession.handle_intent] 才会被解释。[br]
## 会话按 [member kind] 分派，只读取对应字段：[constant Kind.MOVE] 读 [member direction]，
## [constant Kind.FOCUS] 与 [constant Kind.ACTIVATE] 读 [member entry_id]，
## [constant Kind.CONFIRM] 与 [constant Kind.CANCEL] 不使用额外字段。[br]
## 字段公开可写，构造与静态工厂都不校验内容。方向与目标的合法性由会话在派发时判断，
## 直接 [code]MenuIntent.new(Kind.MOVE)[/code] 会留下零方向并在派发时被拒绝为非法方向。
##


## 意图的种类。
enum Kind {
	MOVE, ## 请求沿 [member direction] 移动焦点，方向必须是单位四方向之一。
	FOCUS, ## 聚焦 [member entry_id] 指定条目，须存在、可见、可聚焦。禁用项由策略决定。
	CONFIRM, ## 请求确认当前聚焦的条目，不读取额外字段。
	ACTIVATE, ## 请求激活 [member entry_id] 指定的条目，通常由鼠标点击生成，必要时先聚焦再提交。
	CANCEL, ## 请求取消当前页面，不读取额外字段，是否弹出由栈决定。
}


## 意图种类，默认 [constant Kind.CONFIRM]。[br]
## 会话按此值分派处理并只读取对应的字段。[br]
## 静态工厂会写入对应种类，直接构造后也可以改写。
var kind: Kind = Kind.CONFIRM

## 移动方向，默认 [code]Vector2i.ZERO[/code]，仅 [constant Kind.MOVE] 使用。[br]
## 合法值必须是 [code]Vector2i.UP[/code]、[code]Vector2i.DOWN[/code]、[code]Vector2i.LEFT[/code]、
## [code]Vector2i.RIGHT[/code] 之一，即 [code]absi(x) + absi(y) == 1[/code]，
## 其他值（包括零向量和对角线）会在派发时以 [code]INVALID_DIRECTION[/code] 被拒绝。[br]
## 其他意图种类忽略本字段。
var direction: Vector2i = Vector2i.ZERO

## 目标条目标识，默认 [code]&""[/code]，仅 [constant Kind.FOCUS] 与
## [constant Kind.ACTIVATE] 使用。[br]
## 须对应接收会话页面中的条目，空标识或不存在的标识会在派发时被拒绝。[br]
## 其他意图种类忽略本字段。
var entry_id: StringName = &""


## 创建沿指定方向移动焦点的意图。[br]
## 只保存方向，不检查方向是否合法，也不改变焦点。[br]
## [param p_direction] 移动方向，通常取 [code]Vector2i.UP[/code]、[code]Vector2i.DOWN[/code]、
## [code]Vector2i.LEFT[/code] 或 [code]Vector2i.RIGHT[/code]。传入其他值时仍会得到意图，
## 但在会话中会被拒绝为 [code]INVALID_DIRECTION[/code]。[br]
## 返回 [member kind] 为 [constant Kind.MOVE] 的新意图。
static func move(p_direction: Vector2i) -> MenuIntent:
	var intent: MenuIntent = MenuIntent.new(Kind.MOVE)
	intent.direction = p_direction
	return intent


## 创建聚焦指定条目的意图。[br]
## 只记录目标标识，不检查目标是否存在或可聚焦，也不改变当前焦点。[br]
## [param p_entry_id] 目标条目标识。空标识、不存在的标识或当前不可聚焦的条目会在派发时被拒绝。[br]
## 返回 [member kind] 为 [constant Kind.FOCUS] 的新意图，[member entry_id] 为目标标识。
static func focus(p_entry_id: StringName) -> MenuIntent:
	var intent: MenuIntent = MenuIntent.new(Kind.FOCUS)
	intent.entry_id = p_entry_id
	return intent


## 创建确认当前聚焦条目的意图，没有参数。[br]
## 会话会检查当前存在焦点且该条目可见、启用并可聚焦，通过后返回提交结果，
## 再由栈查找并调用业务动作。[br]
## 返回 [member kind] 为 [constant Kind.CONFIRM] 的新意图，其余字段保持默认值。
static func confirm() -> MenuIntent:
	return MenuIntent.new(Kind.CONFIRM)


## 创建激活指定条目的意图，通常用于鼠标点击。[br]
## 目标可用时，会话会先按需把焦点移到该条目再返回提交结果，随后由栈调用业务动作。[br]
## [param p_entry_id] 要激活的条目标识。目标不存在、不可见、禁用或不可聚焦时会在派发时被拒绝。[br]
## 返回 [member kind] 为 [constant Kind.ACTIVATE] 的新意图，[member entry_id] 为目标标识。
static func activate(p_entry_id: StringName) -> MenuIntent:
	var intent: MenuIntent = MenuIntent.new(Kind.ACTIVATE)
	intent.entry_id = p_entry_id
	return intent


## 创建取消当前页面的意图，没有参数。[br]
## 会话不检查焦点，直接返回 [constant MenuResult.Kind.CANCEL_REQUESTED]。[br]
## 是否弹出由 [MenuStack] 根据栈深度决定，根页面收到取消不会退出或改页。[br]
## 返回 [member kind] 为 [constant Kind.CANCEL] 的新意图，其余字段保持默认值。
static func cancel() -> MenuIntent:
	return MenuIntent.new(Kind.CANCEL)


## 创建指定种类的意图。
##
## 只设置 [member kind]，不设置 [member direction] 或 [member entry_id]，
## 也不校验这两个字段是否适合该种类。[br]
## 创建 MOVE、FOCUS 或 ACTIVATE 意图时应优先使用对应的静态工厂，以同时填入所需字段。[br]
## [param p_kind] 意图种类，默认 [constant Kind.CONFIRM]。
func _init(p_kind: Kind = Kind.CONFIRM) -> void:
	kind = p_kind
