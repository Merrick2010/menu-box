@tool
@icon("res://addons/menu_box/icons/menu_result.svg")
class_name MenuResult
extends RefCounted


##
## 菜单会话处理意图后的结果。
##
## 会话只返回结果，不直接切换页面或修改视图。[br]
## 栈根据结果执行压栈、弹栈或替换，并决定是否交给业务动作处理。
##


## 结果种类。
enum Kind {
	NONE, ## 没有发生逻辑变化。
	FOCUS_MOVED, ## 焦点移动到另一个条目。
	SUBMITTED, ## 已确认可用的条目，等待处理业务动作。
	CANCEL_REQUESTED, ## 当前会话请求返回，由栈决定是否弹栈。
	PUSH, ## 请求压入一个指定页面。
	POP, ## 请求弹出当前页面。
	REPLACE, ## 请求替换当前页面。
	REJECTED, ## 操作被拒绝，原因见 [member reason]。
}

## 操作被拒绝的原因。
enum RejectionReason {
	NONE, ## 没有拒绝原因。
	NO_FOCUS, ## 当前没有可确认的焦点条目。
	ENTRY_NOT_FOUND, ## 指定条目标识不存在。
	ENTRY_HIDDEN, ## 条目存在但当前不可见。
	ENTRY_NOT_FOCUSABLE, ## 条目存在但当前不能获得焦点。
	ENTRY_DISABLED, ## 条目存在但当前不允许确认。
	INVALID_DIRECTION, ## 移动方向不是单位四方向。
	PAGE_NOT_FOUND, ## 页面未注册或页面工厂未能创建会话。
	BUSY, ## 会话正在处理上一次意图，不能重入。
	ACTION_NOT_FOUND, ## 已提交条目没有注册对应的业务动作。
	INVALID_ACTION_RESULT, ## 业务动作的返回值不是 MenuResult。
}


## 结果种类。
var kind: Kind = Kind.NONE

## 移动前的焦点条目标识，仅 [constant Kind.FOCUS_MOVED] 使用。
var from_id: StringName = &""

## 结果的条目标识，用于聚焦、提交或拒绝反馈。
var entry_id: StringName = &""

## 目标页面标识，仅 [constant Kind.PUSH] 与 [constant Kind.REPLACE] 使用。
var page_id: StringName = &""

## 压入或替换页面时传递给页面工厂的数据。
var payload: Variant = null

## 返回上一层时携带的数据，仅 [constant Kind.POP] 与 [constant Kind.CANCEL_REQUESTED] 使用。
var return_value: Variant = null

## 拒绝原因，仅 [constant Kind.REJECTED] 使用。
var reason: RejectionReason = RejectionReason.NONE


## 创建没有变化的结果。
static func none() -> MenuResult:
	return MenuResult.new()


## 创建焦点从指定条目移动到另一条目的结果。
static func focus_moved(p_from_id: StringName, p_to_id: StringName) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.FOCUS_MOVED)
	result.from_id = p_from_id
	result.entry_id = p_to_id
	return result


## 创建已提交条目的结果。
static func submitted(p_entry_id: StringName) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.SUBMITTED)
	result.entry_id = p_entry_id
	return result


## 创建请求取消并返回上一层的结果，可携带返回数据。
static func cancel_requested(p_return_value: Variant = null) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.CANCEL_REQUESTED)
	result.return_value = p_return_value
	return result


## 创建请求压入页面的结果。
static func push(p_page_id: StringName, p_payload: Variant = null) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.PUSH)
	result.page_id = p_page_id
	result.payload = p_payload
	return result


## 创建请求正常返回上一层的结果，可携带返回数据。
static func pop(p_return_value: Variant = null) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.POP)
	result.return_value = p_return_value
	return result


## 创建请求替换当前页面的结果。
static func replace(p_page_id: StringName, p_payload: Variant = null) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.REPLACE)
	result.page_id = p_page_id
	result.payload = p_payload
	return result


## 创建操作被拒绝的结果。
static func rejected(p_entry_id: StringName, p_reason: RejectionReason) -> MenuResult:
	var result: MenuResult = MenuResult.new(Kind.REJECTED)
	result.entry_id = p_entry_id
	result.reason = p_reason
	return result


func _init(p_kind: Kind = Kind.NONE) -> void:
	kind = p_kind
