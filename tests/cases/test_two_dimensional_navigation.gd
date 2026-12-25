extends MenuTestCase


##
## 二维分块翻页与摄像机滚动策略测试。[br]
## 覆盖原始网格、显示区域、奇偶居中、边界解除固定及真实网格展示器。
##


## 生成连续命名的条目，并按原始行列写入等大小矩形。[br]
## [param p_columns] 与 [param p_rows] 是原始网格尺寸。返回先行后列的状态。
func _grid_state(p_columns: int, p_rows: int) -> MenuState:
	var entries: Array[MenuEntryState] = []
	for row: int in range(p_rows):
		for column: int in range(p_columns):
			var entry: MenuEntryState = MenuEntryState.new(
				StringName("e%d" % (row * p_columns + column)),
			)
			entry.view_rect = Rect2(column * 100.0, row * 60.0, 90.0, 50.0)
			entries.append(entry)
	var state: MenuState = MenuState.new(&"grid_test", entries)
	expect_true(state.set_focus(&"e0", true), "二维测试应能聚焦首项")
	return state


## 返回策略在给定起点和方向的候选标识。[br]
## [param p_policy] 是待查询策略，[param p_state] 是状态，无候选时返回空标识。
func _candidate(
	p_policy: NavigationPolicy,
	p_state: MenuState,
	p_from_id: StringName,
	p_direction: Vector2i,
) -> StringName:
	p_state.set_focus(p_from_id, true)
	var from_entry: MenuEntryState = p_state.find_entry(p_from_id)
	var candidate: MenuEntryState = p_policy.find_candidate(p_state, from_entry, p_direction)
	return candidate.id if candidate != null else &""


## 断言分页在六列五行原始网格中的二维区块行为。[br]
## 显示区为两行三列，末区块只有一行。验证四邻接、不绕回及越界保持。
func test_paged_grid_traverses_four_way_blocks_and_stops_at_bounds() -> void:
	var state: MenuState = _grid_state(6, 5)
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.viewport_rows = 2
	policy.viewport_columns = 3
	expect_true(policy.has_grid_viewport(), "两个显示区尺寸都为正时启用二维分页")
	expect_eq(policy.get_window_origin(state), Vector2i.ZERO, "初始区块从左上开始")
	expect_eq(policy.get_page_count(state), 6, "六列五行按两行三列共六个区块")
	expect_eq(
		policy.get_presented_entry_ids(state),
		[&"e0", &"e1", &"e2", &"e6", &"e7", &"e8"] as Array[StringName],
		"首区块按原始坐标取两行三列",
	)
	expect_eq(_candidate(policy, state, &"e2", Vector2i.RIGHT), &"e5", "越过右边界进入右区块")
	expect_eq(_candidate(policy, state, &"e5", Vector2i.RIGHT), &"", "末端右区块不再右移")
	expect_eq(_candidate(policy, state, &"e3", Vector2i.LEFT), &"e0", "越过左边界进入左区块相对格")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.LEFT), &"", "首区块不向左绕回")
	expect_eq(_candidate(policy, state, &"e6", Vector2i.DOWN), &"e18", "向下保持相对行进入下方区块")
	expect_eq(_candidate(policy, state, &"e12", Vector2i.UP), &"e0", "向上保持相对行进入上方区块")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.UP), &"", "首区块不向上绕回")
	expect_eq(_candidate(policy, state, &"e3", Vector2i.UP), &"", "上边界右侧区块不跨行补位")
	expect_eq(_candidate(policy, state, &"e27", Vector2i.DOWN), &"", "末端区块末行下移无候选")
	expect_eq(_candidate(policy, state, &"e29", Vector2i.RIGHT), &"", "最末区块右下角不右移")
	expect_eq(_candidate(policy, state, &"e29", Vector2i.DOWN), &"", "最末区块右下角不下移")
	state.set_focus(&"e21", true)
	expect_eq(policy.get_window_origin(state), Vector2i(3, 2), "第四行左侧仍属于倒数第二行区块")
	expect_eq(
		policy.get_presented_entry_ids(state),
		[&"e15", &"e16", &"e17", &"e21", &"e22", &"e23"] as Array[StringName],
		"焦点所在区块完整展示两行三列",
	)
	state.set_focus(&"e29", true)
	expect_eq(policy.get_window_start(state), 27, "最末区块窗口起点对应左上条目全局索引")
	expect_eq(policy.get_page_index(state), 5, "最末区块按行优先编号为第六块")
	state.set_focus(&"e27", true)
	expect_eq(_candidate(policy, state, &"e27", Vector2i.UP), &"e15", "末区块向上进入上方区块相对格")
	expect_eq(_candidate(policy, state, &"e27", Vector2i.LEFT), &"e24", "末区块左边界保持相对行")


## 验证滚动摄像机在奇数与偶数尺寸下的轴向居中、逐行移动及首尾解除固定。[br]
## 使用五列六行原始网格，分别检查两行三列和三行两列显示区。
func test_scrolling_grid_camera_centers_odd_and_even_and_clamps_edges() -> void:
	var state: MenuState = _grid_state(5, 6)
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.viewport_rows = 2
	policy.viewport_columns = 3
	expect_eq(policy.get_window_origin(state), Vector2i.ZERO, "首项处摄像机贴左上边")
	expect_eq(
		policy.get_presented_entry_ids(state),
		[&"e0", &"e1", &"e2", &"e5", &"e6", &"e7"] as Array[StringName],
		"首屏窗口不超过指定显示区",
	)
	state.set_focus(&"e1", true)
	expect_eq(policy.get_window_origin(state), Vector2i.ZERO, "焦点到左中三分之一仍可贴左")
	state.set_focus(&"e2", true)
	expect_eq(policy.get_window_origin(state), Vector2i(1, 0), "奇数三列的中点右移前焦点位于中列")
	state.set_focus(&"e3", true)
	expect_eq(policy.get_window_origin(state), Vector2i(2, 0), "摄像机水平滚动一列，不整页跳")
	state.set_focus(&"e8", true)
	expect_eq(policy.get_window_origin(state), Vector2i(2, 1), "向下跨行后轴向独立跟随")
	state.set_focus(&"e16", true)
	expect_eq(policy.get_window_origin(state), Vector2i(0, 3), "接近底部前仍按焦点所在轴计算窗口")
	expect_eq(_candidate(policy, state, &"e16", Vector2i.DOWN), &"e21", "向下逐行移动")
	expect_eq(_candidate(policy, state, &"e21", Vector2i.DOWN), &"e26", "贴底后焦点仍可继续向末行解除固定")
	expect_eq(policy.get_window_origin(state), Vector2i(0, 4), "末屏窗口贴住原始底边")
	expect_eq(_candidate(policy, state, &"e26", Vector2i.DOWN), &"", "真实末行下移不移动")
	expect_eq(_candidate(policy, state, &"e16", Vector2i.RIGHT), &"e17", "二维滚动保留横向邻接")
	expect_eq(_candidate(policy, state, &"e19", Vector2i.RIGHT), &"", "最右列不绕回")
	policy.viewport_rows = 3
	policy.viewport_columns = 2
	policy.invalidate_layout_cache(state)
	state.set_focus(&"e0", true)
	expect_eq(policy.get_window_origin(state), Vector2i.ZERO, "偶数行列时摄像机可从左上开始")
	state.set_focus(&"e7", true)
	expect_eq(policy.get_window_origin(state), Vector2i(2, 0), "偶数两列取左中点所在列")
	state.set_focus(&"e12", true)
	expect_eq(policy.get_window_origin(state), Vector2i(2, 1), "奇数三行取真正中行")
	state.set_focus(&"e13", true)
	expect_eq(policy.get_window_origin(state), Vector2i(3, 1), "右移一列摄像机逐列跟随")
	state.set_focus(&"e18", true)
	expect_eq(policy.get_window_origin(state), Vector2i(3, 2), "向下行时垂直轴独立跟随")
	state.set_focus(&"e23", true)
	expect_eq(policy.get_window_origin(state), Vector2i(3, 3), "底部窗口贴末边且焦点解除固定")
	expect_eq(
		policy.get_presented_entry_ids(state),
		[&"e18", &"e19", &"e23", &"e24", &"e28", &"e29"] as Array[StringName],
		"两列三行末屏包含末行并保持原始行列",
	)
	expect_eq(policy.get_window_start(state), 18, "窗口起点为实际左上条目索引")
	expect_eq(_candidate(policy, state, &"e23", Vector2i.DOWN), &"e28", "贴底后焦点向末行解除固定")
	expect_eq(_candidate(policy, state, &"e26", Vector2i.DOWN), &"", "两列三行模式到真实末行后停止")


## 把真实菜单、网格与窗口策略挂入根窗口，等待测量和首屏完成。[br]
## 返回包含根节点、控制器、展示器、路由器、会话与作者列数的夹具。
func _mount_grid(
	p_policy: WindowNavigationPolicy,
	p_columns: int,
	p_rows: int,
	p_authored_columns: int,
) -> Dictionary[StringName, Variant]:
	var root: Control = Control.new()
	root.size = Vector2(1800.0, 1200.0)
	var grid: GridContainer = GridContainer.new()
	grid.columns = p_authored_columns
	var controller: MenuController = MenuController.new()
	controller.auto_setup = false
	root.add_child(controller)
	_place_presenter(controller, grid)
	var router: MenuInputRouter = MenuInputRouter.new()
	router.move_left_key = KEY_LEFT
	router.move_right_key = KEY_RIGHT
	router.move_up_key = KEY_UP
	router.move_down_key = KEY_DOWN
	controller.add_child(router)
	var page: MenuPage = MenuPage.new()
	page.page_id = &"two_d_page"
	page.navigation_policy = p_policy
	for row: int in range(p_rows):
		for column: int in range(p_columns):
			var entry: MenuEntry = MenuEntry.new()
			entry.entry_id = StringName("e%d" % (row * p_columns + column))
			entry.label = String(entry.entry_id)
			page.add_child(entry)
	controller.add_child(page)
	controller.router = router
	controller.initial_page_id = page.page_id
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	expect_true(controller.setup(), "二维展示器夹具应完成装配")
	await _wait_frames()
	return {
		&"root": root,
		&"controller": controller,
		&"grid": grid,
		&"router": router,
		&"policy": p_policy,
		&"authored": p_authored_columns,
	}


## 将独立展示器与网格挂到控制器上。[br]
## [param p_controller] 是控制器，[param p_grid] 是待测网格容器。不启用自动装配。
func _place_presenter(p_controller: MenuController, p_grid: GridContainer) -> void:
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.view_container = p_grid
	presenter.add_child(p_grid)
	p_controller.add_child(presenter)
	p_controller.presenter = presenter


## 等待几帧，让真实容器的排序、测量和窗口初始化完成。[br]
## 不修改任何状态、策略或视图。
func _wait_frames() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _index: int in range(6):
		await tree.process_frame


## 读取展示器中当前可见的真实视图顺序。[br]
## [param p_grid] 是展示器容器，返回当前可见条目的标识。
func _visible_ids(p_grid: GridContainer) -> Array[StringName]:
	var result: Array[StringName] = []
	for child: Node in p_grid.get_children():
		var view: MenuEntryView = child as MenuEntryView
		if view != null and view.visible:
			result.append(view.get_entry_id())
	return result


## 通过真实路由器按下方向键并等待重排。[br]
## [param p_fixture] 是挂载返回的夹具，[param p_key] 是待发送按键。
func _press(p_fixture: Dictionary[StringName, Variant], p_key: Key) -> void:
	var router: MenuInputRouter = p_fixture[&"router"] as MenuInputRouter
	var event: InputEventKey = InputEventKey.new()
	event.keycode = p_key
	event.pressed = true
	expect_true(router.route_event(event), "路由器应接收按键 %s" % p_key)
	await _wait_frames()


## 验证真实网格会按分页显示区重排，移动时切到相邻区块，离开后恢复作者列数。[br]
## 使用原始六列四行、两行三列显示区，真实按下右、下、左、上方向键。
func test_presenter_paged_grid_reflows_and_restores_authored_columns() -> void:
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.viewport_rows = 2
	policy.viewport_columns = 3
	var fixture: Dictionary[StringName, Variant] = await _mount_grid(policy, 6, 4, 6)
	var grid: GridContainer = fixture[&"grid"] as GridContainer
	var controller: MenuController = fixture[&"controller"] as MenuController
	expect_eq(grid.columns, 3, "运行时网格采用显示区列数")
	expect_eq(
		_visible_ids(grid),
		[&"e0", &"e1", &"e2", &"e6", &"e7", &"e8"] as Array[StringName],
		"真实网格首区块按两行三列排列",
	)
	await _press(fixture, KEY_RIGHT)
	await _press(fixture, KEY_RIGHT)
	var session: MenuSession = controller.stack.get_active_session()
	expect_eq(session.state.focus_id, &"e2", "首区块内焦点到达右上格")
	await _press(fixture, KEY_RIGHT)
	expect_eq(session.state.focus_id, &"e5", "右边界外转移至右区块")
	expect_eq(
		_visible_ids(grid),
		[&"e3", &"e4", &"e5", &"e9", &"e10", &"e11"] as Array[StringName],
		"右区块的真实视图保持完整两行三列",
	)
	await _press(fixture, KEY_RIGHT)
	expect_eq(session.state.focus_id, &"e5", "最右区块继续右移无反应")
	await _press(fixture, KEY_LEFT)
	await _press(fixture, KEY_LEFT)
	await _press(fixture, KEY_LEFT)
	expect_eq(session.state.focus_id, &"e0", "越过左边界返回左区块同一相对行列")
	await _press(fixture, KEY_DOWN)
	expect_eq(session.state.focus_id, &"e6", "返回原区块后向下仍在区块内")
	await _press(fixture, KEY_DOWN)
	expect_eq(session.state.focus_id, &"e18", "越过下边界按相对行进入下方区块")
	expect_eq(
		_visible_ids(grid),
		[&"e12", &"e13", &"e14", &"e18", &"e19", &"e20"] as Array[StringName],
		"下方区块真实视图不混入旧区块",
	)
	var presenter: MenuPresenter = controller.presenter as MenuPresenter
	presenter.unbind()
	expect_eq(grid.columns, 6, "离开二维分页后恢复作者列数")
	(fixture[&"root"] as Control).free()


## 验证运行时主动改过列数后，解绑仍以最后一次作者设置为准。[br]
## 展示器临时改为三列，作者改成四列，没有策略切换时也保留四列，不回写旧值六列。
func test_presenter_keeps_runtime_author_columns_on_grid_exit() -> void:
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.viewport_rows = 2
	policy.viewport_columns = 3
	var fixture: Dictionary[StringName, Variant] = await _mount_grid(policy, 6, 4, 6)
	var grid: GridContainer = fixture[&"grid"] as GridContainer
	var controller: MenuController = fixture[&"controller"] as MenuController
	expect_eq(grid.columns, 3, "二维滚动开始时由显示区临时接管列数。")
	grid.columns = 4
	var presenter: MenuPresenter = controller.presenter as MenuPresenter
	presenter.unbind()
	expect_eq(grid.columns, 4, "解绑应保留作者在运行时主动选择的新列数。")
	(fixture[&"root"] as Control).free()


## 验证真实网格摄像机的列数映射、滚动显示及退出恢复。[br]
## 原始五列六行，三行三列显示区，使用真实路由器逐格检查。
func test_presenter_scrolling_grid_reflows_to_camera_window() -> void:
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.viewport_rows = 3
	policy.viewport_columns = 3
	var fixture: Dictionary[StringName, Variant] = await _mount_grid(policy, 5, 6, 5)
	var grid: GridContainer = fixture[&"grid"] as GridContainer
	var controller: MenuController = fixture[&"controller"] as MenuController
	expect_eq(grid.columns, 3, "滚动摄像机同样为网格提供显示区列数")
	expect_eq(_visible_ids(grid).size(), 9, "三行三列摄像机首屏只展示九项")
	await _press(fixture, KEY_RIGHT)
	var session: MenuSession = controller.stack.get_active_session()
	expect_eq(session.state.focus_id, &"e1", "向右到中列前方仍贴左")
	await _press(fixture, KEY_RIGHT)
	expect_eq(session.state.focus_id, &"e2", "向右到达摄像机横向中点")
	await _press(fixture, KEY_RIGHT)
	expect_eq(session.state.focus_id, &"e3", "继续右移焦点仍居摄像机中列")
	expect_eq(
		_visible_ids(grid),
		[&"e2", &"e3", &"e4", &"e7", &"e8", &"e9", &"e12", &"e13", &"e14"] as Array[StringName],
		"摄像机每次水平移动一列显示真实相邻九项",
	)
	await _press(fixture, KEY_DOWN)
	await _press(fixture, KEY_DOWN)
	await _press(fixture, KEY_DOWN)
	expect_eq(session.state.focus_id, &"e18", "从首行向下逐行到第四行")
	expect_eq(
		_visible_ids(grid),
		[&"e12", &"e13", &"e14", &"e17", &"e18", &"e19", &"e22", &"e23", &"e24"] as Array[StringName],
		"接近底部时窗口仍按焦点轴向前进",
	)
	await _press(fixture, KEY_DOWN)
	await _press(fixture, KEY_DOWN)
	expect_eq(session.state.focus_id, &"e28", "摄像机贴底后焦点逐行解除固定到末行")
	expect_eq(
		_visible_ids(grid),
		[&"e17", &"e18", &"e19", &"e22", &"e23", &"e24", &"e27", &"e28", &"e29"] as Array[StringName],
		"贴底后三行窗口包含真实末行",
	)
	await _press(fixture, KEY_DOWN)
	expect_eq(session.state.focus_id, &"e28", "摄像机贴底后到最末行下移无反应")
	var presenter: MenuPresenter = controller.presenter as MenuPresenter
	presenter.unbind()
	(fixture[&"root"] as Control).free()
