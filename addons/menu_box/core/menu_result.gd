@tool
@icon("res://addons/menu_box/icons/menu_result.svg")
class_name MenuResult
extends RefCounted


##
## 菜单会话处理意图后的结果。
##
## 会话只返回结果，不直接切换页面或修改视图。[br]
## 栈根据结果执行压栈、弹栈或替换，并决定是否交给业务动作处理。[br]
## 本类是纯数据对象：静态工厂和字段赋值只描述请求，不会创建会话、切页或发出信号。[br]
## 各结果种类只使用部分字段：[constant Kind.FOCUS_MOVED] 使用 [member from_id]
## 与 [member entry_id]，[constant Kind.SUBMITTED] 使用 [member entry_id]。[br]
## [constant Kind.PUSH] 与 [constant Kind.REPLACE] 使用 [member page_id] 与 [member payload]。[br]
## [constant Kind.POP] 与 [constant Kind.CANCEL_REQUESTED] 使用 [member return_value]。
## [constant Kind.REJECTED] 使用 [member entry_id] 与 [member reason]。[br]
## 业务动作通常返回 [method none]、[method push]、[method replace]、[method pop]、
## [method cancel_requested] 或 [method rejected]，[method focus_moved] 与 [method submitted]
## 主要由 [MenuSession] 产生并交给 [MenuStack] 继续处理。[br]
## 工厂不校验参数，目标页面是否可用、返回数据如何使用都由使用结果的一方决定。
##


## 结果种类。
enum Kind {
	NONE, ## 没有发生逻辑变化，默认种类，栈不据此执行操作。
	FOCUS_MOVED, ## 焦点已从 [member from_id] 移到 [member entry_id]，由会话在状态和通知完成后返回。
	SUBMITTED, ## 条目已通过确认检查，等待栈查找业务动作，条目见 [member entry_id]。
	CANCEL_REQUESTED, ## 当前会话请求取消返回上层。有父会话时弹出，数据见 [member return_value]。
	PUSH, ## 请求压入 [member page_id] 对应页面，[member payload] 传给它的工厂，由栈创建会话。
	POP, ## 请求正常返回上一层，仅存在父会话时由栈弹出，数据见 [member return_value]。
	REPLACE, ## 用 [member page_id] 对应页面替换当前页，[member payload] 交给该页工厂。
	REJECTED, ## 操作被拒绝，原因见 [member reason]，相关条目见 [member entry_id]。
}

## 操作被拒绝的原因。
enum RejectionReason {
	NONE, ## 没有拒绝原因，只在非拒绝结果或未指定原因时使用。
	NO_FOCUS, ## 当前没有可确认的焦点条目，移动或确认时可能出现。
	ENTRY_NOT_FOUND, ## 指定或待处理的条目标识不存在，反馈的 [member entry_id] 通常就是该标识。
	ENTRY_HIDDEN, ## 条目存在但当前不可见（[member MenuEntryState.is_visible] 为 false）。
	ENTRY_NOT_FOCUSABLE, ## 条目存在但不能获得焦点（[member MenuEntryState.can_focus] 为 false）。
	ENTRY_DISABLED, ## 条目存在但已被禁用，确认与激活总会拒绝，聚焦仅在策略允许时例外。
	INVALID_DIRECTION, ## 移动方向不是单位四方向，仅移动意图会产生。
	PAGE_NOT_FOUND, ## 目标页面未注册、工厂未能创建有效会话，或得到的会话已在栈中。
	BUSY, ## 会话或栈正在同步处理上一次意图（包括动作回调执行期间），不能重入。
	ACTION_NOT_FOUND, ## 已提交条目没有可用的页面内动作，也没有同名的全局动作。
	INVALID_ACTION_RESULT, ## 业务动作的返回值不是 [MenuResult]，包括返回 [code]null[/code]。
}


## 结果种类，默认 [constant Kind.NONE]。[br]
## 会话与栈按此值决定后续动作，使用其他字段前应先检查它。
var kind: Kind = Kind.NONE

## 移动前的焦点条目标识，默认 [code]&""[/code]，仅 [constant Kind.FOCUS_MOVED] 使用。[br]
## 由 [method focus_moved] 写入，原本没有焦点时可以为空。
var from_id: StringName = &""

## 结果的条目标识，默认 [code]&""[/code]。[br]
## [constant Kind.FOCUS_MOVED] 时是移动后的焦点标识，[constant Kind.SUBMITTED] 时是被提交的条目，
## [constant Kind.REJECTED] 时是反馈关联的条目，没有关联条目（如无焦点）时可以为空。[br]
## 其他种类不读取本字段。
var entry_id: StringName = &""

## 目标页面标识，默认 [code]&""[/code]，仅 [constant Kind.PUSH] 与
## [constant Kind.REPLACE] 使用。[br]
## 应已在 [MenuContext] 中注册。栈应用结果时若无法创建对应会话，
## 会以 [code]PAGE_NOT_FOUND[/code] 拒绝且不修改栈。
var page_id: StringName = &""

## 压入或替换页面时传给页面工厂的数据，默认 [code]null[/code]，
## 仅 [constant Kind.PUSH] 与 [constant Kind.REPLACE] 使用。[br]
## 原样传给 [method MenuContext.create_session]，不检查类型、不复制也不解释内容。
var payload: Variant = null

## 返回上一层时携带的数据，默认 [code]null[/code]，
## 仅 [constant Kind.POP] 与 [constant Kind.CANCEL_REQUESTED] 使用。[br]
## 栈弹出子会话时把它原样写入 [signal MenuStack.submenu_returned] 的 [code]return_value[/code]，
## 不复制也不校验类型。根页面不会弹栈，数据也不会被消费。
var return_value: Variant = null

## 拒绝原因，默认 [constant RejectionReason.NONE]，仅 [constant Kind.REJECTED] 使用。[br]
## 由 [method rejected] 写入，其他种类不读取。
var reason: RejectionReason = RejectionReason.NONE


## 创建表示没有逻辑变化的结果。[br]
## 适用于动作已完成自身修改、不需要切页的情况，栈不会因此修改会话栈或发出通知。[br]
## 返回 [member kind] 为 [constant Kind.NONE] 的新结果，其余字段保持默认值。
static func none() -> MenuResult:
	return MenuResult.new()


## 创建焦点已从指定条目移到另一条目的结果。[br]
## 只记录新旧标识，不移动焦点，也不发出通知。会话在写完状态并发出通知后才返回这类结果。[br]
## [param p_from_id] 移动前的焦点条目标识，写入 [member from_id]，原本无焦点时为空标识。[br]
## [param p_to_id] 移动后的焦点条目标识，写入 [member entry_id]。[br]
## 返回 [member kind] 为 [constant Kind.FOCUS_MOVED] 的新结果。
static func focus_moved(p_from_id: StringName, p_to_id: StringName) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.FOCUS_MOVED)
	result.from_id = p_from_id
	result.entry_id = p_to_id
	return result


## 创建条目已通过确认检查的结果。[br]
## 只记录条目，不调用业务动作也不修改状态，后续动作由栈按 [member entry_id] 查找并执行。[br]
## [param p_entry_id] 通过确认检查的条目标识，写入 [member entry_id]。[br]
## 返回 [member kind] 为 [constant Kind.SUBMITTED] 的新结果。
static func submitted(p_entry_id: StringName) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.SUBMITTED)
	result.entry_id = p_entry_id
	return result


## 创建取消当前页面并返回上一层的结果，可携带返回数据。[br]
## 本身不弹出页面。交给 [MenuStack] 应用且存在父会话时，栈弹出当前页并以
## [code]cancelled = true[/code] 发出 [signal MenuStack.submenu_returned]。[br]
## 栈中只剩当前页时不会弹出，也不会发出子菜单返回通知。[br]
## [param p_return_value] 交给父级的数据，默认 [code]null[/code]，原样传递且不检查类型。[br]
## 返回 [member kind] 为 [constant Kind.CANCEL_REQUESTED]、[member return_value] 为
## [param p_return_value] 的新结果。
static func cancel_requested(p_return_value: Variant = null) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.CANCEL_REQUESTED)
	result.return_value = p_return_value
	return result


## 创建请求压入指定页面的结果。[br]
## 本身不创建会话。交给 [MenuStack] 应用时，栈通过 [MenuContext.create_session] 按
## [member payload] 创建会话并压到栈顶，原栈顶会话保留在下方。[br]
## 创建失败（如页面未注册或工厂返回无效会话）时，栈发出拒绝通知并返回新的
## [constant Kind.REJECTED] 结果，原栈保持不变。[br]
## [param p_page_id] 目标页面标识，写入 [member page_id]，应在上下文中已注册。[br]
## [param p_payload] 传给页面工厂的载荷，写入 [member payload]，默认 [code]null[/code]。[br]
## 返回 [member kind] 为 [constant Kind.PUSH] 的新结果。
static func push(p_page_id: StringName, p_payload: Variant = null) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.PUSH)
	result.page_id = p_page_id
	result.payload = p_payload
	return result


## 创建正常返回上一层的结果，可携带返回数据。[br]
## 本身不弹出页面。交给 [MenuStack] 应用且存在父会话时，栈弹出当前页并以
## [code]cancelled = false[/code] 发出 [signal MenuStack.submenu_returned]。[br]
## 栈中只剩当前页时不会弹出，也不会发出子菜单返回通知。[br]
## [param p_return_value] 交给父级的数据，默认 [code]null[/code]，原样传递且不检查类型。[br]
## 返回 [member kind] 为 [constant Kind.POP]、[member return_value] 为
## [param p_return_value] 的新结果。
static func pop(p_return_value: Variant = null) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.POP)
	result.return_value = p_return_value
	return result


## 创建请求用指定页面替换当前页面的结果。[br]
## 本身不创建会话。交给 [MenuStack] 应用时，栈通过 [MenuContext.create_session] 按
## [member payload] 创建会话并替换栈顶，下层会话保留在栈中。[br]
## 被替换的会话不会收到 [signal MenuStack.submenu_returned]。[br]
## 创建失败时与 [constant Kind.PUSH] 一样由栈发出拒绝通知并返回新的
## [constant Kind.REJECTED] 结果，原栈顶保持不变。[br]
## [param p_page_id] 目标页面标识，写入 [member page_id]，应在上下文中已注册。[br]
## [param p_payload] 传给页面工厂的载荷，写入 [member payload]，默认 [code]null[/code]。[br]
## 返回 [member kind] 为 [constant Kind.REPLACE] 的新结果。
static func replace(p_page_id: StringName, p_payload: Variant = null) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.REPLACE)
	result.page_id = p_page_id
	result.payload = p_payload
	return result


## 创建操作被拒绝的结果。[br]
## 返回本结果不会切页或弹出。经会话或栈产生并返回给调用方前，它们会发出对应的拒绝信号。
## 业务动作直接返回本结果时，由栈代为发出 [signal MenuStack.action_rejected]。[br]
## [param p_entry_id] 反馈关联的条目标识，写入 [member entry_id]，没有对应条目时可为空。[br]
## [param p_reason] 拒绝原因，写入 [member reason]，应取 [enum RejectionReason] 中具体的值。[br]
## 返回 [member kind] 为 [constant Kind.REJECTED] 的新结果。
static func rejected(p_entry_id: StringName, p_reason: RejectionReason) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.REJECTED)
	result.entry_id = p_entry_id
	result.reason = p_reason
	return result


## 创建指定种类的结果。
##
## 只设置 [member kind]，不填充该种类使用的其他字段，也不校验两者是否匹配。[br]
## 应优先用 [method none]、[method push] 等静态工厂，以保证对应字段已写入。[br]
## [param p_kind] 结果种类，默认 [constant Kind.NONE]。
func _init(p_kind: Kind = Kind.NONE) -> void:
	kind = p_kind
