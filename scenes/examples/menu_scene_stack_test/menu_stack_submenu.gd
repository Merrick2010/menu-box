extends Control


##
## 场景式子菜单的展示壳。
##
## 三个演示子场景共用本脚本，只监听本层菜单页面的 session_created 信号，
## 把创建会话时收到的载荷显示在标题下方。菜单条目与动作仍由根测试场景统一声明。
##


## 最近一次创建本层会话时收到的载荷。
var _received_payload: Variant = null


## 本场景所拥有的菜单页面。
@onready var _page: MenuPage = $MenuPage

## 显示会话载荷的小标签。
@onready var _payload_label: Label = %PayloadLabel

## 由场景树声明、在多个下方槽位之间切换的卡片容器。
@onready var _center: CenterContainer = $Center


func _ready() -> void:
	_page.session_created.connect(_on_session_created)


## 按共享栈深度把本层卡片对齐到场景树中预先声明的槽位。[br]
## 根页深度为 1，第一、二、三个子菜单层依次使用左、中、右槽位。槽位位于根页内容下方，
## 彼此不重叠，也不绘制遮罩。超过三个子菜单层的递归继续使用最右槽位。
func place_at_stack_depth(p_depth: int) -> void:
	var slot: Control = get_node_or_null(
		"StackSlots/SlotDepth%d" % clampi(p_depth, 2, 4),
	) as Control
	if slot == null:
		return
	_center.anchor_left = slot.anchor_left
	_center.anchor_top = slot.anchor_top
	_center.anchor_right = slot.anchor_right
	_center.anchor_bottom = slot.anchor_bottom
	_center.offset_left = slot.offset_left
	_center.offset_top = slot.offset_top
	_center.offset_right = slot.offset_right
	_center.offset_bottom = slot.offset_bottom


## 新会话创建后记录载荷并更新场景内标签。[br]
## 复用缓存会话不会发出 session_created，因此这里保留第一次创建时的文本。
func _on_session_created(_p_session: MenuSession, p_payload: Variant) -> void:
	_received_payload = p_payload
	var payload_text: String = _format_payload(p_payload)
	_payload_label.text = "PAYLOAD · %s" % payload_text


## 把载荷格式化为适合单行显示的文本。
func _format_payload(p_payload: Variant) -> String:
	if p_payload == null:
		return "null"
	if p_payload is Dictionary or p_payload is Array:
		return JSON.stringify(p_payload)
	return str(p_payload)


## 返回本场景会话创建时收到的载荷，供自动化测试断言复用行为。
func get_received_payload() -> Variant:
	return _received_payload
