class_name MenuTestCase
extends RefCounted


##
## 菜单框架测试用例基类。
##
## 提供同步断言与失败记录，由无头测试运行器创建并执行。
##


## 当前用例记录的失败信息。
var failures: Array[String] = []

## 当前用例执行的断言数量。
var checks: int = 0


## 断言条件为真。
func expect_true(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


## 断言条件为假。
func expect_false(condition: bool, message: String) -> void:
	expect_true(not condition, message)


## 断言两个值相等。
func expect_eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s（期望：%s，实际：%s）" % [message, str(expected), str(actual)])


## 断言两个值不相等。
func expect_ne(actual: Variant, unexpected: Variant, message: String) -> void:
	checks += 1
	if actual == unexpected:
		failures.append("%s（不应等于：%s）" % [message, str(unexpected)])


## 断言对象为空。
func expect_null(actual: Variant, message: String) -> void:
	checks += 1
	if actual != null:
		failures.append("%s（期望 null，实际：%s）" % [message, str(actual)])


## 断言对象不为空。
func expect_not_null(actual: Variant, message: String) -> void:
	checks += 1
	if actual == null:
		failures.append("%s（不应为 null）" % message)


## 断言两个引用指向同一个对象。
func expect_same(actual: Object, expected: Object, message: String) -> void:
	checks += 1
	if not is_same(actual, expected):
		failures.append("%s（期望同一个对象）" % message)
