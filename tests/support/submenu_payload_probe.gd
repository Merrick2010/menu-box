extends Control


##
## 场景式菜单测试根脚本。
##
## 记录页面首次创建会话时收到的载荷。
##


## 最近一次新会话收到的载荷。
var received_payload: Variant = null


func _ready() -> void:
	var page: MenuPage = get_node_or_null("Page") as MenuPage
	if page != null:
		page.session_created.connect(_on_session_created)


## 记录页面新建会话时收到的载荷。[br]
## [param _p_session] 新建的菜单会话，本测试不读取。[br]
## [param p_payload] 页面创建会话时转发的原始载荷。
func _on_session_created(_p_session: MenuSession, p_payload: Variant) -> void:
	received_payload = p_payload


## 返回最近一次新会话收到的载荷。
func get_received_payload() -> Variant:
	return received_payload
