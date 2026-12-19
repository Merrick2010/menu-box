@tool
@icon("res://addons/menu_box/icons/menu_intent.svg")
class_name MenuIntent
extends RefCounted


##
## 菜单意图的值对象。
##
## 输入路由与视图交互只把动作翻译成意图，不直接修改菜单状态。[br]
## 会话控制器根据意图类型读取 [member direction] 或 [member entry_id]。
##


## 意图的种类。
enum Kind {
	MOVE, ## 请求沿指定方向移动焦点。
	FOCUS, ## 请求聚焦指定条目。
	CONFIRM, ## 请求确认当前聚焦的条目。
	ACTIVATE, ## 请求激活指定条目，通常用于鼠标点击。
	CANCEL, ## 请求取消当前页面。
}


## 意图种类。
var kind: Kind = Kind.CONFIRM

## 移动方向，仅 [constant Kind.MOVE] 使用。
var direction: Vector2i = Vector2i.ZERO

## 目标条目标识，仅 [constant Kind.FOCUS] 与 [constant Kind.ACTIVATE] 使用。
var entry_id: StringName = &""


## 创建沿指定方向移动焦点的意图。
static func move(p_direction: Vector2i) -> MenuIntent:
	var intent: MenuIntent = MenuIntent.new(Kind.MOVE)
	intent.direction = p_direction
	return intent


## 创建聚焦指定条目的意图。
static func focus(p_entry_id: StringName) -> MenuIntent:
	var intent: MenuIntent = MenuIntent.new(Kind.FOCUS)
	intent.entry_id = p_entry_id
	return intent


## 创建确认当前焦点条目的意图。
static func confirm() -> MenuIntent:
	return MenuIntent.new(Kind.CONFIRM)


## 创建激活指定条目的意图。
static func activate(p_entry_id: StringName) -> MenuIntent:
	var intent: MenuIntent = MenuIntent.new(Kind.ACTIVATE)
	intent.entry_id = p_entry_id
	return intent


## 创建请求取消当前页面的意图。
static func cancel() -> MenuIntent:
	return MenuIntent.new(Kind.CANCEL)


func _init(p_kind: Kind = Kind.CONFIRM) -> void:
	kind = p_kind
