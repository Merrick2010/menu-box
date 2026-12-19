extends MenuEntryViewDefault


##
## 只接受 [code]choice[/code] 条目的测试视图。
##
## 用于验证展示器在预放视图 kind 不匹配时回退到默认视图，不包含具体游戏业务。
##


## 返回仅用于测试的视图类型标识。
func get_view_kind() -> StringName:
	return &"choice"
