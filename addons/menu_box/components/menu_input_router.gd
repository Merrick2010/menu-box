@tool
@icon("res://addons/menu_box/icons/menu_input_router.svg")
class_name MenuInputRouter
extends Node


##
## 把项目输入动作与指针入口转换为 [MenuIntent] 的同步输入路由器。
##
## 在 [method Node._unhandled_input] 中只读取 InputMap 的按下动作，按确认、取消、上、下、左、右的
## 固定顺序生成意图。不读取或修改菜单状态，也不决定页面切换。[br]
## 每个被接受的意图先发出 [signal intent_generated]，若 [member stack] 非 null，再同步调用
## [method MenuStack.dispatch]。派发被业务拒绝仍视为路由成功。[br]
## [member enabled] 是总开关，关闭后所有入口返回 [code]false[/code] 且不生成意图。[br]
## [member mouse_input_enabled] 只控制鼠标入口，动作事件与 [method route_intent] 不受它限制。[br]
## [member stack] 通常由 [method MenuController.setup] 注入，路由器不改变其生命周期。
##


## 已接受的非 null 意图即将提交时发出，先于 [method MenuStack.dispatch]。[br]
## [param intent] 本次要路由的 [MenuIntent]。总开关关闭或意图为 null 时不发出，[br]
## [member stack] 为 null 时仍会发出，便于只监听输入而不连接菜单栈。
signal intent_generated(intent: MenuIntent)


## 路由总开关，默认 [code]true[/code]。[br]
## 为 [code]false[/code] 时 [method route_event]、[method route_intent]、[method focus_entry] 与
## [method activate_entry] 都直接返回 [code]false[/code]，不发出信号，也不向菜单栈派发。[br]
## 它不会清空已有焦点或修改栈。再次设为 [code]true[/code] 后下一次入口调用即恢复。
@export var enabled: bool = true

## 是否允许指针悬停和左键点击操作菜单。[br]
## 默认 [code]true[/code]。为 [code]false[/code] 时 [method focus_entry] 与 [method activate_entry]
## 返回 [code]false[/code] 且不生成意图，展示器的悬停和左键处理也会忽略鼠标操作。[br]
## 关闭后动作事件与直接调用 [method route_intent] 不受影响，也不会清除已有焦点。[br]
## 下一次指针事件才读取新设置，且鼠标入口仍必须满足 [member enabled]。
@export var mouse_input_enabled: bool = true

## 确认动作的 InputMap 名称，默认 [code]&"confirm"[/code]。[br]
## [method route_event] 用 [code]is_action_pressed[/code] 匹配。本插件不创建或注册输入映射。[br]
## 名称未绑定或为空时不会命中，运行时修改对下一次事件生效。
@export var confirm_action: StringName = &"confirm"

## 取消动作的 InputMap 名称，默认 [code]&"cancel"[/code]。[br]
## 命中后生成取消意图，仅在 [member confirm_action] 未命中时匹配。[br]
## 名称未绑定或为空时不会命中，运行时修改对下一次事件生效。
@export var cancel_action: StringName = &"cancel"

## 向上移动的 InputMap 动作名称，默认 [code]&"move_up"[/code]。[br]
## 命中后生成方向为 [code]Vector2i.UP[/code] 的移动意图。名称未绑定或为空时不会命中。
@export var move_up_action: StringName = &"move_up"

## 向下移动的 InputMap 动作名称，默认 [code]&"move_down"[/code]。[br]
## 命中后生成方向为 [code]Vector2i.DOWN[/code] 的移动意图。名称未绑定或为空时不会命中。
@export var move_down_action: StringName = &"move_down"

## 向左移动的 InputMap 动作名称，默认 [code]&"move_left"[/code]。[br]
## 命中后生成方向为 [code]Vector2i.LEFT[/code] 的移动意图。名称未绑定或为空时不会命中。
@export var move_left_action: StringName = &"move_left"

## 向右移动的 InputMap 动作名称，默认 [code]&"move_right"[/code]。[br]
## 命中后生成方向为 [code]Vector2i.RIGHT[/code] 的移动意图。名称未绑定或为空时不会命中。
@export var move_right_action: StringName = &"move_right"


## 可选的共享菜单栈，默认 null。[br]
## 非 null 时，[method route_intent] 在发出信号后同步调用 [method MenuStack.dispatch]，
## 不读取派发结果。[br]
## 为 null 时只发信号并仍返回 [code]true[/code]。[method MenuController.setup] 成功初始化时
## 会将其设为控制器的栈，替换引用立即影响后续派发。
var stack: MenuStack = null


## 处理到达本节点的未处理输入事件，将可识别动作转成菜单意图。[br]
## 编辑器提示下直接忽略。运行时交给 [method route_event]，未生成意图时返回且不标记事件。[br]
## 生成意图后，若节点在场景树中且视口有效，调用
## [method Viewport.set_input_as_handled] 消费事件。[br]
## [param p_event] 引擎转发的输入事件。null、禁用、释放、回显或未匹配时不会生成意图或消费事件。
func _unhandled_input(p_event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not route_event(p_event):
		return
	if is_inside_tree():
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


## 把单个输入事件转换为菜单意图，并返回本次事件是否生成了意图。[br]
## [param p_event] 要检查的输入事件。总开关关闭或为 null 时直接返回 [code]false[/code]。[br]
## 只响应按下动作，不响应释放、回显或未绑定的输入。同一事件命中多个动作时只处理首个，[br]
## 匹配顺序为 [member confirm_action]、[member cancel_action]、[member move_up_action]、[br]
## [member move_down_action]、[member move_left_action]、[member move_right_action]。[br]
## 每个匹配动作生成对应 [MenuIntent] 后交给 [method route_intent]。不检查鼠标开关或标记事件。[br]
## 返回 [code]true[/code] 只表示已路由，目标是否存在及业务是否接受仍由菜单栈决定。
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


## 接受并发出菜单意图，按需同步派发给共享栈。[br]
## [param p_intent] 要路由的意图，可为任意种类。总开关关闭或为 null 时返回 [code]false[/code]，
## 且不发信号、不派发。[br]
## 先发出 [signal intent_generated]，再在 [member stack] 非 null 时同步调用
## [method MenuStack.dispatch]，不读取返回结果。[br]
## 返回 [code]true[/code] 表示路由器已接受本次入口。栈为空、返回 NONE 或被业务拒绝时仍为 true。
func route_intent(p_intent: MenuIntent) -> bool:
	if not enabled or p_intent == null:
		return false
	intent_generated.emit(p_intent)
	if stack != null:
		stack.dispatch(p_intent)
	return true


## 把指针悬停目标转换为聚焦指定条目的意图。[br]
## [param p_entry_id] 要聚焦的条目标识，原样写入 [method MenuIntent.focus]。[br]
## 路由器不检查其是否存在、可见或可聚焦，空标识也会生成并交由菜单栈判定。[br]
## 仅当 [member mouse_input_enabled] 与 [member enabled] 都为 [code]true[/code] 时，[br]
## 才通过 [method route_intent] 发出意图并返回 [code]true[/code]。任一关闭则返回 false 且无副作用。
func focus_entry(p_entry_id: StringName) -> bool:
	if not mouse_input_enabled:
		return false
	return route_intent(MenuIntent.focus(p_entry_id))


## 把指针左键目标转换为激活指定条目的意图。[br]
## [param p_entry_id] 要激活的条目标识，原样写入 [method MenuIntent.activate]。[br]
## 路由器不检查其存在性或可确认性，是否先聚焦并提交由会话决定。[br]
## 仅当 [member mouse_input_enabled] 与 [member enabled] 都为 [code]true[/code] 时，[br]
## 才通过 [method route_intent] 发出意图并返回 [code]true[/code]。任一关闭则返回 false 且无副作用。
func activate_entry(p_entry_id: StringName) -> bool:
	if not mouse_input_enabled:
		return false
	return route_intent(MenuIntent.activate(p_entry_id))
