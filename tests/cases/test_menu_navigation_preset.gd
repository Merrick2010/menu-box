extends MenuTestCase


##
## 用户可配置的导航预设测试。[br]
## 覆盖各模式的策略创建、字段映射、随附的 .tres 资源以及 MenuPage 的优先级和缓存。
##


## 返回页面预设使用的分页类型，便于校验 MenuPage 没有拿错策略。
func _expect_paged_policy(p_policy: NavigationPolicy, p_message: String) -> PagedNavigationPolicy:
	expect_true(p_policy is PagedNavigationPolicy, p_message)
	return p_policy as PagedNavigationPolicy


## 创建一个含两个条目的菜单页，调用方负责释放。
func _make_page(p_preset: MenuNavigationPreset, p_policy: NavigationPolicy) -> MenuPage:
	var page: MenuPage = MenuPage.new()
	page.page_id = &"preset_page"
	page.navigation_policy = p_policy
	page.navigation_preset = p_preset
	for id: StringName in [&"first", &"second"]:
		var entry: MenuEntry = MenuEntry.new()
		entry.name = id
		entry.entry_id = id
		entry.label = String(id)
		page.add_child(entry)
	return page


## 默认资源选择自动布局，每种可读模式都创建匹配的内置策略。
func test_modes_create_matching_policies() -> void:
	var preset: MenuNavigationPreset = MenuNavigationPreset.new()
	expect_true(preset.mode == MenuNavigationPreset.Mode.AUTO, "新预设默认自动适配布局")
	expect_true(preset.create_policy() is LayoutNavigationPolicy, "默认模式创建布局策略")
	preset.mode = MenuNavigationPreset.Mode.LINEAR
	expect_true(preset.create_policy() is LinearNavigationPolicy, "列表模式创建线性策略")
	preset.mode = MenuNavigationPreset.Mode.GRID
	expect_true(preset.create_policy() is GridNavigationPolicy, "网格模式创建网格策略")
	preset.mode = MenuNavigationPreset.Mode.SPATIAL
	expect_true(preset.create_policy() is SpatialNavigationPolicy, "自由空间模式创建空间策略")
	preset.mode = MenuNavigationPreset.Mode.PAGED
	expect_true(preset.create_policy() is PagedNavigationPolicy, "分页模式创建分页策略")
	preset.mode = MenuNavigationPreset.Mode.SCROLLING
	expect_true(preset.create_policy() is ScrollingNavigationPolicy, "滚动模式创建滚动策略")


## 常用选项正确写入策略，分页与窗口尺寸被规范化且不回写资源。
func test_common_options_map_to_policy_without_sharing_state() -> void:
	var preset: MenuNavigationPreset = MenuNavigationPreset.new()
	preset.mode = MenuNavigationPreset.Mode.LINEAR
	preset.list_direction = LinearNavigationPolicy.LayoutAxis.HORIZONTAL
	preset.wrap_navigation = false
	preset.can_focus_disabled = true
	var linear: LinearNavigationPolicy = preset.create_policy() as LinearNavigationPolicy
	expect_true(
		linear.layout_axis == LinearNavigationPolicy.LayoutAxis.HORIZONTAL,
		"列表方向映射到线性策略",
	)
	expect_false(linear.wrap_navigation, "关闭回绕映射到线性策略")
	expect_true(linear.can_focus_disabled, "禁用聚焦选项映射到线性策略")
	preset.mode = MenuNavigationPreset.Mode.AUTO
	var layout: LayoutNavigationPolicy = preset.create_policy() as LayoutNavigationPolicy
	expect_false(layout.wrap_navigation, "关闭回绕映射到自动布局策略")
	expect_true(layout.can_focus_disabled, "禁用聚焦选项映射到自动布局策略")
	preset.mode = MenuNavigationPreset.Mode.GRID
	var grid: GridNavigationPolicy = preset.create_policy() as GridNavigationPolicy
	expect_false(grid.wrap_navigation, "关闭回绕映射到网格策略")
	expect_true(grid.can_focus_disabled, "禁用聚焦选项映射到网格策略")
	preset.mode = MenuNavigationPreset.Mode.SPATIAL
	var spatial: SpatialNavigationPolicy = preset.create_policy() as SpatialNavigationPolicy
	expect_true(spatial.can_focus_disabled, "禁用聚焦选项映射到自由空间策略")
	preset.mode = MenuNavigationPreset.Mode.PAGED
	preset.page_size = 0
	preset.viewport_rows = -3
	preset.viewport_columns = 4
	var paged: PagedNavigationPolicy = preset.create_policy() as PagedNavigationPolicy
	expect_eq(paged.page_size, 1, "分页容量至少为 1")
	expect_eq(paged.viewport_rows, 0, "非正的行数使二维显示区失效")
	expect_eq(paged.viewport_columns, 0, "另一维也归零，安全回退一维窗口")
	expect_eq(preset.page_size, 0, "创建策略不改写资源中的原始配置")
	preset.viewport_rows = 2
	preset.viewport_columns = 3
	preset.page_size = 7
	paged = preset.create_policy() as PagedNavigationPolicy
	expect_eq(paged.viewport_rows, 2, "正的行列启用二维分页")
	expect_eq(paged.viewport_columns, 3, "列数写入二维分页")
	expect_eq(paged.page_size, 7, "同时保留页容量供切回一维使用")
	expect_true(paged.can_focus_disabled, "禁用聚焦选项映射到分页策略")
	preset.mode = MenuNavigationPreset.Mode.SCROLLING
	var first: ScrollingNavigationPolicy = preset.create_policy() as ScrollingNavigationPolicy
	expect_eq(first.viewport_rows, 2, "滚动窗口复制行数")
	expect_eq(first.viewport_columns, 3, "滚动窗口复制列数")
	expect_eq(first.page_size, 7, "滚动窗口复制一维页容量")
	first.page_size = 99
	var second: ScrollingNavigationPolicy = preset.create_policy() as ScrollingNavigationPolicy
	expect_eq(second.page_size, 7, "每次创建的策略相互独立")
	expect_ne(first, second, "连续调用不会共享同一个策略实例")


## 随附预设可以直接加载，且每种模式都带有开箱可用的示例值。
func test_shipped_presets_load_with_expected_modes_and_values() -> void:
	var base_path: String = "res://addons/menu_box/resources/navigations/navigation_presets/"
	var expected_modes: Dictionary[String, MenuNavigationPreset.Mode] = {
		"auto_layout": MenuNavigationPreset.Mode.AUTO,
		"vertical_list": MenuNavigationPreset.Mode.LINEAR,
		"horizontal_list": MenuNavigationPreset.Mode.LINEAR,
		"wrapping_grid": MenuNavigationPreset.Mode.GRID,
		"free_space": MenuNavigationPreset.Mode.SPATIAL,
		"paged_list": MenuNavigationPreset.Mode.PAGED,
		"paged_grid": MenuNavigationPreset.Mode.PAGED,
		"scrolling_list": MenuNavigationPreset.Mode.SCROLLING,
		"scrolling_grid": MenuNavigationPreset.Mode.SCROLLING,
	}
	for file_name: String in expected_modes:
		var resource: Resource = load(base_path + file_name + ".tres")
		expect_true(resource is MenuNavigationPreset, "随附预设可加载：%s" % file_name)
		if not resource is MenuNavigationPreset:
			continue
		var preset: MenuNavigationPreset = resource as MenuNavigationPreset
		expect_true(preset.mode == expected_modes[file_name], "%s 的模式正确" % file_name)
		expect_not_null(preset.create_policy(), "%s 可以创建可用策略" % file_name)
		expect_false(preset.resource_name.is_empty(), "%s 在检查器中有易读名称" % file_name)
	var horizontal: MenuNavigationPreset = load(
		base_path + "horizontal_list.tres",
	) as MenuNavigationPreset
	expect_true(
		horizontal.list_direction == LinearNavigationPolicy.LayoutAxis.HORIZONTAL,
		"横向列表预设选择左右移动",
	)
	var paged_grid: MenuNavigationPreset = load(
		base_path + "paged_grid.tres",
	) as MenuNavigationPreset
	expect_eq(paged_grid.viewport_rows, 2, "二维分页预设填好两行")
	expect_eq(paged_grid.viewport_columns, 3, "二维分页预设填好三列")
	var scrolling_list: MenuNavigationPreset = load(
		base_path + "scrolling_list.tres",
	) as MenuNavigationPreset
	expect_true(scrolling_list.create_policy() is ScrollingNavigationPolicy, "滚动列表预设创建滚动策略")
	expect_eq(scrolling_list.page_size, 5, "滚动列表预设一屏五项")


## 页面优先使用预设，每次新建都取得独立策略。没有预设时完整保留旧 API。
func test_menu_page_prefers_preset_and_preserves_explicit_policy_fallback() -> void:
	var preset: MenuNavigationPreset = MenuNavigationPreset.new()
	preset.mode = MenuNavigationPreset.Mode.PAGED
	preset.viewport_rows = 2
	preset.viewport_columns = 3
	var explicit: LinearNavigationPolicy = LinearNavigationPolicy.new()
	var page: MenuPage = _make_page(preset, explicit)
	var created: Array[MenuSession] = []
	page.session_created.connect(
		func(p_session: MenuSession, _p_payload: Variant) -> void:
			created.append(p_session)
	)
	var session: MenuSession = page.create_session(null, &"first")
	expect_true(session.policy is PagedNavigationPolicy, "赋了预设时优先使用预设策略")
	var first_policy: PagedNavigationPolicy = _expect_paged_policy(
		session.policy,
		"运行时策略是分页类型",
	)
	expect_eq(first_policy.viewport_rows, 2, "运行时策略带预设行数")
	expect_eq(first_policy.viewport_columns, 3, "运行时策略带预设列数")
	expect_ne(session.policy, explicit, "预设有效时显式策略被忽略")
	expect_eq(created.size(), 1, "使用预设仍正常发出会话创建信号")
	expect_same(page.create_session(null), session, "复用仍返回同一缓存会话")
	expect_same(session.policy, first_policy, "命中缓存不重新创建策略")
	page.invalidate()
	var second: MenuSession = page.create_session(null)
	expect_ne(second, session, "失效后创建新会话")
	expect_ne(second.policy, first_policy, "新会话取得独立的预设策略")
	var preview_a: MenuSession = page.create_preview_session()
	var preview_b: MenuSession = page.create_preview_session()
	expect_true(preview_a.policy is PagedNavigationPolicy, "预览也优先使用预设")
	expect_ne(preview_a.policy, second.policy, "预览不共享运行时策略")
	expect_ne(preview_a.policy, preview_b.policy, "每次预览使用独立策略")
	expect_eq(preview_a.state.entries.size(), 2, "预览照常收集页面条目")
	page.navigation_preset = null
	page.invalidate()
	var fallback: MenuSession = page.create_session(null)
	expect_same(fallback.policy, explicit, "清空预设后沿用原有显式策略实例")
	var fallback_preview: MenuSession = page.create_preview_session()
	expect_same(fallback_preview.policy, explicit, "清空预设后的预览也沿用显式策略")
	page.navigation_policy = null
	page.invalidate()
	var automatic: MenuSession = page.create_session(null)
	expect_true(automatic.policy is LayoutNavigationPolicy, "两种配置都为空时回退自动布局")
	expect_true(page.create_preview_session().policy is LayoutNavigationPolicy, "预览同样回退自动布局")
	page.free()


## 已建会话保留原策略，预设修改只影响重建或之后新建的会话。
func test_preset_changes_are_read_only_for_existing_sessions() -> void:
	var preset: MenuNavigationPreset = MenuNavigationPreset.new()
	preset.mode = MenuNavigationPreset.Mode.PAGED
	preset.page_size = 4
	var page: MenuPage = _make_page(preset, null)
	var old_session: MenuSession = page.create_session(null)
	var old_policy: PagedNavigationPolicy = _expect_paged_policy(old_session.policy, "初建为分页策略")
	expect_eq(old_policy.page_size, 4, "初建策略读取原页容量")
	preset.mode = MenuNavigationPreset.Mode.SCROLLING
	preset.page_size = 8
	expect_same(page.create_session(null), old_session, "复用中的旧会话不被预设改动替换")
	expect_eq(old_policy.page_size, 4, "旧会话的策略也不被回写")
	page.invalidate()
	var new_session: MenuSession = page.create_session(null)
	expect_true(new_session.policy is ScrollingNavigationPolicy, "重建后读取最新滚动模式")
	var new_policy: ScrollingNavigationPolicy = new_session.policy as ScrollingNavigationPolicy
	expect_eq(new_policy.page_size, 8, "重建后读取最新页容量")
	var preview: MenuSession = page.create_preview_session()
	expect_true(preview.policy is ScrollingNavigationPolicy, "下一次预览也读取最新模式")
	page.free()
