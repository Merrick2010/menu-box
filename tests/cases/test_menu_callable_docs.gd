extends MenuTestCase


##
## 公开函数回调入口的 BBCode 文档约定测试。
##


## MenuContext 的文档注释源文件。
const CONTEXT_PATH: String = "res://addons/menu_box/refcounted/core/menu_context.gd"

## MenuPresenter 的文档注释源文件。
const PRESENTER_PATH: String = "res://addons/menu_box/nodes/views/menu_presenter.gd"

## 页面工厂回调的示例类型签名。
const PAGE_SIGNATURE: String = "回调接收 [code](p_context: MenuContext, p_payload: Variant)[/code]"

## 动作回调的示例类型签名。
const ACTION_SIGNATURE: String = (
	"回调接收 [code](p_context: MenuContext, p_entry: MenuEntryState)[/code]"
)

## 视图工厂回调的示例类型签名。
const VIEW_SIGNATURE: String = "以 [code](p_entry: MenuEntryState)[/code] 同步调用它"


## 读取插件源码文本，用于核对公布的文档注释内容。
func _read_source(p_path: String) -> String:
	var file: FileAccess = FileAccess.open(p_path, FileAccess.READ)
	if file == null:
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


## 四个回调入口都注明示例参数类型、参数名及返回类型。
func test_callable_docs_name_parameter_types_and_return_types() -> void:
	var context_text: String = _read_source(CONTEXT_PATH)
	var presenter_text: String = _read_source(PRESENTER_PATH)
	expect_eq(context_text.count(PAGE_SIGNATURE), 1, "页面工厂文档注明两个参数的类型")
	expect_true(
		context_text.contains("示例参数名：[code]p_context[/code] 是当前上下文，[code]p_payload[/code] 是调用方传入的载荷。"),
		"页面工厂文档给出示例参数名与含义",
	)
	expect_true(context_text.contains("回调须返回 [MenuSession]"), "页面工厂文档注明返回 MenuSession")
	expect_eq(context_text.count(ACTION_SIGNATURE), 2, "两个动作注册入口都注明回调参数类型")
	expect_true(
		context_text.contains("示例参数名：[code]p_context[/code] 是当前上下文，[code]p_entry[/code] 是本次提交的条目。"),
		"动作回调文档给出示例参数名与含义",
	)
	expect_eq(context_text.count("回调须返回 [MenuResult]"), 2, "两个动作注册入口都注明返回 MenuResult")
	expect_eq(presenter_text.count(VIEW_SIGNATURE), 1, "视图工厂文档注明回调参数类型")
	expect_true(
		presenter_text.contains("示例参数名：[code]p_entry[/code] 是待创建视图的完整条目状态"),
		"视图工厂文档给出示例参数名与含义",
	)
	expect_true(presenter_text.contains("返回类型须为 [Control]"), "视图工厂文档注明返回 Control")
