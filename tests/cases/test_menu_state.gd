extends MenuTestCase


##
## 菜单状态测试，覆盖条目校验、焦点修复与状态复制。
##


## 创建启用、可见、可聚焦的测试条目。
func _make_entry(entry_id: StringName) -> MenuEntryState:
	return MenuEntryState.new(entry_id)


## 创建带禁用、隐藏或不可聚焦标记的测试条目。
func _make_flagged_entry(
	entry_id: StringName,
	is_enabled: bool = true,
	is_visible: bool = true,
	can_focus: bool = true,
) -> MenuEntryState:
	var entry: MenuEntryState = MenuEntryState.new(entry_id)
	entry.is_enabled = is_enabled
	entry.is_visible = is_visible
	entry.can_focus = can_focus
	return entry


## 条目默认值、构造参数与公开数据均可正常使用。
func test_entry_defaults_and_data() -> void:
	var entry: MenuEntryState = MenuEntryState.new(&"volume", &"slider", 50)
	expect_eq(entry.id, &"volume", "条目保存 id")
	expect_eq(entry.kind, &"slider", "构造参数保存 kind")
	expect_eq(entry.value, 50, "构造参数保存 value")
	expect_true(entry.is_enabled, "条目默认启用")
	expect_true(entry.is_visible, "条目默认可见")
	expect_true(entry.can_focus, "条目默认可聚焦")
	expect_eq(entry.position, Vector2.ZERO, "条目默认位置为原点")
	expect_true(entry.metadata.is_empty(), "条目默认没有附加数据")
	entry.metadata[&"label"] = "音量"
	entry.position = Vector2(2, 3)
	expect_eq(entry.metadata[&"label"], "音量", "可写入带类型的附加数据")
	expect_eq(entry.position, Vector2(2, 3), "可设置逻辑位置")


## 构造状态时保留条目顺序并聚焦第一个可聚焦条目。
func test_constructor_initializes_focus() -> void:
	var first: MenuEntryState = _make_entry(&"first")
	var second: MenuEntryState = _make_entry(&"second")
	var third: MenuEntryState = _make_entry(&"third")
	var state: MenuState = MenuState.new(&"main", [first, second, third])
	expect_eq(state.page_id, &"main", "构造参数保存页面标识")
	expect_eq(state.get_entry_ids(), [&"first", &"second", &"third"], "条目顺序保持")
	expect_eq(state.focus_id, &"first", "初始焦点指向第一个条目")
	expect_same(state.get_focused_entry(), first, "可按焦点取得条目对象")


## 构造状态会拒绝重复标识与空标识。
func test_constructor_rejects_invalid_entries() -> void:
	var duplicate: MenuState = MenuState.new(&"main", [_make_entry(&"same"), _make_entry(&"same")])
	expect_true(duplicate.entries.is_empty(), "重复标识的构造输入被整体拒绝")
	expect_eq(duplicate.focus_id, &"", "无效构造输入不会产生焦点")
	var empty_id: MenuState = MenuState.new(&"main", [_make_entry(&"")])
	expect_true(empty_id.entries.is_empty(), "空标识的构造输入被整体拒绝")


## 空状态没有任何焦点且不会产生误操作。
func test_empty_state_has_no_focus() -> void:
	var state: MenuState = MenuState.new(&"empty")
	expect_eq(state.page_id, &"empty", "空状态仍保留页面标识")
	expect_true(state.entries.is_empty(), "空状态条目列表为空")
	expect_eq(state.focus_id, &"", "空状态焦点为空")
	expect_null(state.get_focused_entry(), "空状态取不到焦点条目")
	expect_false(state.has_valid_focus(), "空状态没有有效焦点")
	expect_false(state.set_focus(&"missing"), "不能聚焦不存在的条目")
	state.ensure_valid_focus()
	expect_eq(state.focus_id, &"", "空状态修复焦点后仍为空")


## 查找、索引与焦点对象查询保持一致。
func test_lookup_and_focus_object() -> void:
	var first: MenuEntryState = _make_entry(&"first")
	var second: MenuEntryState = _make_entry(&"second")
	var state: MenuState = MenuState.new(&"main", [first, second])
	state.set_focus(&"second")
	expect_eq(state.focus_id, &"second", "焦点可切换到存在的条目")
	expect_same(state.get_focused_entry(), second, "焦点对象与焦点标识一致")
	expect_null(state.find_entry(&"missing"), "查找不存在的条目返回 null")
	expect_true(state.has_valid_focus(), "正常焦点可被检测为有效")
	state.focus_id = &"missing"
	expect_false(state.has_valid_focus(), "直接破坏焦点后状态失效可被检测")
	state.ensure_valid_focus()
	expect_eq(state.focus_id, &"first", "焦点标识失效时回退到首个可聚焦条目")


## 焦点切换会拒绝隐藏、不可聚焦或未知条目。
func test_focus_validation() -> void:
	var first: MenuEntryState = _make_flagged_entry(&"first")
	var hidden: MenuEntryState = _make_flagged_entry(&"hidden", true, false, true)
	var locked: MenuEntryState = _make_flagged_entry(&"locked", true, true, false)
	var state: MenuState = MenuState.new(&"main", [first, hidden, locked])
	expect_false(state.set_focus(&"hidden"), "隐藏条目不能获得焦点")
	expect_false(state.set_focus(&"locked"), "不可聚焦条目不能获得焦点")
	expect_false(state.set_focus(&"missing"), "未知条目不能获得焦点")
	expect_eq(state.focus_id, &"first", "失败的焦点切换不改变原焦点")
	expect_true(state.set_focus(&"first"), "可聚焦条目可再次被选中")
	expect_true(state.set_focus(&""), "空标识可以显式清除焦点")
	expect_eq(state.focus_id, &"", "显式清除后焦点为空")


## 默认跳过禁用条目，允许时可聚焦禁用条目。
func test_disabled_focus_policy() -> void:
	var disabled_first: MenuEntryState = _make_flagged_entry(&"disabled_first", false)
	var disabled_second: MenuEntryState = _make_flagged_entry(&"disabled_second", false)
	var enabled: MenuEntryState = _make_flagged_entry(&"enabled")
	var strict_state: MenuState = MenuState.new(
		&"strict",
		[disabled_first, disabled_second, enabled],
	)
	expect_eq(strict_state.focus_id, &"enabled", "默认从首个启用且可聚焦条目开始")
	expect_false(strict_state.set_focus(&"disabled_first"), "默认拒绝聚焦禁用条目")
	expect_true(strict_state.set_focus(&"disabled_first", true), "允许时可聚焦禁用条目")
	var lenient_state: MenuState = MenuState.new(&"lenient")
	expect_true(
		lenient_state.replace_entries([disabled_first, disabled_second, enabled], true),
		"带允许标志替换成功",
	)
	expect_eq(lenient_state.focus_id, &"disabled_first", "允许时初始焦点可为禁用条目")
	disabled_first.is_enabled = true
	disabled_first.is_enabled = false
	lenient_state.ensure_valid_focus(-1, true)
	expect_eq(lenient_state.focus_id, &"disabled_first", "允许时会保留禁用的当前焦点")
	lenient_state.ensure_valid_focus(-1, false)
	expect_eq(lenient_state.focus_id, &"enabled", "严格模式会从禁用焦点移到启用条目")


## 焦点失效时先向列表末尾查找，再向开头查找。
func test_ensure_valid_focus_direction() -> void:
	var first: MenuEntryState = _make_entry(&"first")
	var second: MenuEntryState = _make_entry(&"second")
	var third: MenuEntryState = _make_entry(&"third")
	var state: MenuState = MenuState.new(&"main", [first, second, third])
	state.set_focus(&"second")
	second.is_enabled = false
	state.ensure_valid_focus()
	expect_eq(state.focus_id, &"third", "中间条目失效时优先选择后面的条目")
	third.is_enabled = false
	state.ensure_valid_focus()
	expect_eq(state.focus_id, &"first", "后面也不可用时回退到头部的可用条目")
	first.is_enabled = false
	state.ensure_valid_focus()
	expect_eq(state.focus_id, &"", "没有可聚焦条目时焦点清空")


## 锚点越界时能夹取到最后一个条目并从后向前修复焦点。
func test_ensure_valid_focus_clamps_anchor() -> void:
	var first: MenuEntryState = _make_entry(&"first")
	var second: MenuEntryState = _make_flagged_entry(&"second", false)
	var state: MenuState = MenuState.new(&"main", [first, second])
	state.set_focus(&"second", true)
	expect_true(state.has_valid_focus(true), "允许禁用焦点时第二个条目有效")
	state.ensure_valid_focus(99, false)
	expect_eq(state.focus_id, &"first", "越界锚点夹取到末尾后回退到前一个条目")


## 整体替换按标识保留焦点，而不是按数组下标保留。
func test_replace_entries_preserves_focus_by_id() -> void:
	var first: MenuEntryState = _make_entry(&"first")
	var second: MenuEntryState = _make_entry(&"second")
	var third: MenuEntryState = _make_entry(&"third")
	var state: MenuState = MenuState.new(&"main", [first, second, third])
	state.set_focus(&"second")
	var moved_second: Array[MenuEntryState] = [third, first, second]
	expect_true(state.replace_entries(moved_second), "重排条目替换成功")
	expect_eq(state.focus_id, &"second", "重排后焦点仍跟随原条目")
	expect_eq(state.get_entry_ids(), [&"third", &"first", &"second"], "条目新顺序生效")
	expect_true(state.replace_entries([third, first]), "移除原焦点条目的替换成功")
	expect_eq(state.focus_id, &"first", "原焦点消失后选择原索引处的后继条目")
	var replacement: MenuEntryState = _make_entry(&"replacement")
	expect_true(state.replace_entries([replacement]), "替换为单个无关条目成功")
	expect_eq(state.focus_id, &"replacement", "原索引越界时夹取后选择可用条目")


## 无效的整体替换不会改动已有状态，替换会复制外部数组。
func test_replace_entries_rejects_invalid_without_changes() -> void:
	var first: MenuEntryState = _make_entry(&"first")
	var second: MenuEntryState = _make_entry(&"second")
	var state: MenuState = MenuState.new(&"main", [first, second])
	state.set_focus(&"second")
	var duplicate: Array[MenuEntryState] = [_make_entry(&"dup"), _make_entry(&"dup")]
	expect_false(state.replace_entries(duplicate), "重复标识替换返回 false")
	expect_eq(state.get_entry_ids(), [&"first", &"second"], "失败替换不改动条目")
	expect_eq(state.focus_id, &"second", "失败替换不改动焦点")
	var with_null: Array[MenuEntryState] = [first, null]
	expect_false(state.replace_entries(with_null), "包含 null 的替换返回 false")
	var with_empty_id: Array[MenuEntryState] = [_make_entry(&"")]
	expect_false(state.replace_entries(with_empty_id), "包含空标识的替换返回 false")
	expect_eq(state.get_entry_ids(), [&"first", &"second"], "多次失败替换均不改动条目")
	var provided: Array[MenuEntryState] = [first]
	expect_true(state.replace_entries(provided), "合法替换成功")
	provided.clear()
	expect_eq(state.get_entry_ids(), [&"first"], "替换后外部数组变化不影响状态")
	expect_true(state.replace_entries([]), "空数组替换成功")
	expect_true(state.entries.is_empty(), "替换为空后没有条目")
	expect_eq(state.focus_id, &"", "替换为空后焦点清空")


## 新增条目追加到末尾，已有条目替换时保持原顺序。
func test_upsert_entry_updates_and_appends() -> void:
	var first: MenuEntryState = _make_entry(&"first")
	var second: MenuEntryState = _make_entry(&"second")
	var state: MenuState = MenuState.new(&"main", [first, second])
	state.set_focus(&"second")
	var replacement: MenuEntryState = _make_flagged_entry(&"second", false)
	expect_true(state.upsert_entry(replacement), "替换已有标识成功")
	expect_eq(state.get_entry_ids(), [&"first", &"second"], "替换已有条目保持原顺序")
	expect_same(state.find_entry(&"second"), replacement, "查找得到替换后的对象")
	expect_eq(state.focus_id, &"first", "替换后原焦点被禁用时回退到前一个条目")
	var third: MenuEntryState = _make_entry(&"third")
	expect_true(state.upsert_entry(third), "新增条目成功")
	expect_eq(state.get_entry_ids(), [&"first", &"second", &"third"], "新条目追加到末尾")
	expect_eq(state.focus_id, &"first", "新增条目不抢占有效焦点")
	expect_same(state.find_entry(&"third"), third, "可按标识查找新条目")
	expect_false(state.upsert_entry(null), "upsert null 返回 false")
	expect_false(state.upsert_entry(_make_entry(&"")), "upsert 空标识返回 false")
	expect_eq(state.entries.size(), 3, "失败的 upsert 不改变条目数量")


## 删除条目后优先选择原索引处的后继条目，再考虑前驱。
func test_remove_entry_repairs_focus() -> void:
	var first: MenuEntryState = _make_entry(&"first")
	var second: MenuEntryState = _make_entry(&"second")
	var third: MenuEntryState = _make_entry(&"third")
	var state: MenuState = MenuState.new(&"main", [first, second, third])
	state.set_focus(&"second")
	expect_false(state.remove_entry(&"missing"), "删除未知条目返回 false")
	expect_true(state.remove_entry(&"second"), "删除已有条目返回 true")
	expect_eq(state.get_entry_ids(), [&"first", &"third"], "删除后剩余条目保持顺序")
	expect_eq(state.focus_id, &"third", "删除焦点条目后选择原位置的后继条目")
	state.set_focus(&"third")
	expect_true(state.remove_entry(&"third"), "删除末尾条目成功")
	expect_eq(state.focus_id, &"first", "删除末尾焦点条目后回退到前驱")
	expect_true(state.remove_entry(&"first"), "删除最后一个条目成功")
	expect_true(state.entries.is_empty(), "全部删除后条目为空")
	expect_eq(state.focus_id, &"", "全部删除后焦点清空")


## 允许禁用焦点时，替换与 upsert 都能保留禁用条目的焦点。
func test_mutations_respect_disabled_focus_policy() -> void:
	var first: MenuEntryState = _make_flagged_entry(&"first", false)
	var second: MenuEntryState = _make_flagged_entry(&"second", false)
	var state: MenuState = MenuState.new(&"main")
	expect_true(state.replace_entries([first, second], true), "允许时替换成功")
	expect_eq(state.focus_id, &"first", "允许时聚焦首个禁用条目")
	var replacement: MenuEntryState = _make_flagged_entry(&"first", false)
	expect_true(state.upsert_entry(replacement, true), "允许时替换禁用焦点条目成功")
	expect_eq(state.focus_id, &"first", "允许时替换后仍保持禁用焦点")
	expect_true(state.remove_entry(&"first", true), "允许时移除禁用焦点条目成功")
	expect_eq(state.focus_id, &"second", "允许时后继禁用条目接管焦点")
	expect_true(state.replace_entries([_make_flagged_entry(&"only", false)], false), "严格替换成功")
	expect_eq(state.focus_id, &"", "严格模式下没有可聚焦条目时焦点为空")
