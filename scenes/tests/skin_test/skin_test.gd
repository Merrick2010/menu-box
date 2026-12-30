extends Control


##
## 皮肤与提示音的手动验证场景。
##


## 当前测试菜单的控制器。
@onready var menu_controller: MenuController = $MenuController


func _ready() -> void:
	menu_controller.context.register_page_action(
		&"root",
		&"a",
		func(_a: Variant, _b: Variant) -> MenuResult:
			print(10)
			return MenuResult.none()
	)
