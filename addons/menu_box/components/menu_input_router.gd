@tool
@icon("res://addons/menu_box/icons/menu_input_router.svg")
class_name MenuInputRouter
extends Node


##
## 将玩家输入动作转换为菜单意图的输入路由器。
##
## 只读取 InputMap 并生成菜单意图，不访问菜单状态也不决定页面切换。[br]
## 可以直接把生成的意图交给菜单栈，也可以只监听 [signal intent_generated]。
##


## 在把菜单意图交给菜单栈之前发出，便于观察或记录输入。
signal intent_generated(intent: MenuIntent)


## 是否启用路由，为 false 时忽略输入事件和直接提交的意图。
@export var enabled: bool = true

## 是否允许指针悬停和左键点击操作菜单。[br]
## 关闭后键盘操作与直接提交的意图不受影响。[br]
## 已存在的焦点不会被清除，下一次指针事件开始遵循新设置。
@export var mouse_input_enabled: bool = true

## 确认动作的 InputMap 名称。
@export var confirm_action: StringName = &"confirm"

## 取消动作的 InputMap 名称。
@export var cancel_action: StringName = &"cancel"

## 向上移动的 InputMap 动作名称。
@export var move_up_action: StringName = &"move_up"

## 向下移动的 InputMap 动作名称。
@export var move_down_action: StringName = &"move_down"

## 向左移动的 InputMap 动作名称。
@export var move_left_action: StringName = &"move_left"

## 向右移动的 InputMap 动作名称。
@export var move_right_action: StringName = &"move_right"


## 可选的菜单栈，非 null 时在发出信号后同步调用 dispatch。
var stack: MenuStack = null


func _unhandled_input(p_event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not route_event(p_event):
		return
	if is_inside_tree():
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


## 将输入事件翻译为菜单意图，返回本次事件是否生成了意图。[br]
## 只响应按下动作，不响应释放、回显和未绑定的输入。
func route_event(p_event: InputEvent) -> bool:
	if not enabled or p_event == null:
		return false
	if p_event.is_action_pressed(confirm_action):
		return route_intent(MenuIntent.confirm())
	if p_event.is_action_pressed(cancel_action):
		return route_intent(MenuIntent.cancel())
	if p_event.is_action_pressed(move_up_action):
		return route_intent(MenuIntent.move(Vector2i.UP))
	if p_event.is_action_pressed(move_down_action):
		return route_intent(MenuIntent.move(Vector2i.DOWN))
	if p_event.is_action_pressed(move_left_action):
		return route_intent(MenuIntent.move(Vector2i.LEFT))
	if p_event.is_action_pressed(move_right_action):
		return route_intent(MenuIntent.move(Vector2i.RIGHT))
	return false


## 发出意图并可选地同步交给菜单栈。[br]
## 返回是否成功生成意图。[br]
## 菜单栈的业务拒绝仍算已路由。
func route_intent(p_intent: MenuIntent) -> bool:
	if not enabled or p_intent == null:
		return false
	intent_generated.emit(p_intent)
	if stack != null:
		stack.dispatch(p_intent)
	return true


## 将指针悬停转换为聚焦指定条目的意图。[br]
## 总开关或鼠标开关关闭时不生成意图并返回 false。
func focus_entry(p_entry_id: StringName) -> bool:
	if not mouse_input_enabled:
		return false
	return route_intent(MenuIntent.focus(p_entry_id))


## 将指针点击转换为激活指定条目的意图。[br]
## 总开关或鼠标开关关闭时不生成意图并返回 false。
func activate_entry(p_entry_id: StringName) -> bool:
	if not mouse_input_enabled:
		return false
	return route_intent(MenuIntent.activate(p_entry_id))
