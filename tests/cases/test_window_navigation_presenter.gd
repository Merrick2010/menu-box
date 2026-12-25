extends MenuTestCase


##
## 分页与滚动导航策略的真实展示器集成测试。[br]
## 使用真实容器、控制器、路由器与窗口策略，验证重排、翻页、滚动及视图复用。
##


## 把真实控制器、菜单页、路由器和指定容器装配到根窗口中并等待首次布局。
func _mount(
	p_container: Container,
	p_policy: WindowNavigationPolicy,
	p_count: int,
) -> Dictionary[StringName, Variant]:
	var root: Control = Control.new()
	root.size = Vector2(1800.0, 1200.0)
	var controller: MenuController = MenuController.new()
	controller.auto_setup = false
	root.add_child(controller)
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.view_container = p_container
	presenter.add_child(p_container)
	controller.add_child(presenter)
	var router: MenuInputRouter = MenuInputRouter.new()
	router.move_left_key = KEY_LEFT
	router.move_right_key = KEY_RIGHT
	router.move_up_key = KEY_UP
	router.move_down_key = KEY_DOWN
	controller.add_child(router)
	var page: MenuPage = MenuPage.new()
	page.page_id = &"window_page"
	page.navigation_policy = p_policy
	for index: int in range(p_count):
		var entry_id: StringName = _entry_id(index)
		var menu_entry: MenuEntry = MenuEntry.new()
		menu_entry.entry_id = entry_id
		menu_entry.label = String(entry_id)
		page.add_child(menu_entry)
	controller.add_child(page)
	controller.presenter = presenter
	controller.router = router
	controller.initial_page_id = page.page_id
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	expect_true(controller.setup(), "窗口导航夹具应完成装配")
	var session: MenuSession = controller.stack.get_active_session()
	expect_not_null(session, "窗口导航夹具应有活动会话")
	expect_same(session.policy, p_policy, "窗口导航夹具应使用页面指定策略")
	await _settle()
	return {
		&"root": root,
		&"controller": controller,
		&"presenter": presenter,
		&"router": router,
		&"session": session,
		&"container": p_container,
		&"policy": p_policy,
	}


## 返回连续编号的条目标识。
func _entry_id(p_index: int) -> StringName:
	return StringName("e%d" % p_index)


## 等待容器重排和窗口的延迟初始化完成。
func _settle() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _index: int in range(4):
		await tree.process_frame


## 经真实路由器发送一次按下事件。
func _press(p_fixture: Dictionary[StringName, Variant], p_key: Key) -> void:
	var router: MenuInputRouter = p_fixture[&"router"] as MenuInputRouter
	var event: InputEventKey = InputEventKey.new()
	event.keycode = p_key
	event.pressed = true
	expect_true(router.route_event(event), "路由器应接收按键 %s" % p_key)


## 返回容器中当前可见的视图标识，按真实子节点顺序排列。
func _visible_ids(p_fixture: Dictionary[StringName, Variant]) -> Array[StringName]:
	var container: Control = p_fixture[&"container"] as Control
	var ids: Array[StringName] = []
	for child: Node in container.get_children():
		var view: MenuEntryViewDefault = child as MenuEntryViewDefault
		if view != null and view.visible:
			ids.append(view.get_entry_id())
	return ids


## 取得全部视图，核对每个条目的实例在导航期间保持稳定。
func _views(p_presenter: MenuPresenter, p_count: int) -> Array[MenuEntryView]:
	var result: Array[MenuEntryView] = []
	for index: int in range(p_count):
		var view: MenuEntryView = p_presenter.get_view(_entry_id(index))
		expect_not_null(view, "条目 %d 应有视图" % index)
		result.append(view)
	return result


## 断言当前可见条目、窗口起点和焦点同时符合预期。
func _expect_window(
	p_fixture: Dictionary[StringName, Variant],
	p_start: int,
	p_count: int,
	p_focus: int,
	p_message: String,
) -> void:
	var ids: Array[StringName] = []
	for index: int in range(p_start, p_start + p_count):
		ids.append(_entry_id(index))
	var session: MenuSession = p_fixture[&"session"] as MenuSession
	var policy: WindowNavigationPolicy = p_fixture[&"policy"] as WindowNavigationPolicy
	expect_eq(_visible_ids(p_fixture), ids, "%s：可见条目正确" % p_message)
	expect_eq(session.state.focus_id, _entry_id(p_focus), "%s：焦点正确" % p_message)
	expect_eq(policy.get_window_start(session.state), p_start, "%s：窗口起点正确" % p_message)


## 解绑展示器并释放夹具根节点。
func _free(p_fixture: Dictionary[StringName, Variant]) -> void:
	var presenter: MenuPresenter = p_fixture[&"presenter"] as MenuPresenter
	var root: Control = p_fixture[&"root"] as Control
	presenter.unbind()
	root.free()


## 验证竖直分页的边界、首页回绕、末页短页与视图复用。
func test_paged_vertical_window_turns_pages_without_rebuilding_views() -> void:
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.page_size = 3
	var container: VBoxContainer = VBoxContainer.new()
	var fixture: Dictionary[StringName, Variant] = await _mount(container, policy, 7)
	var presenter: MenuPresenter = fixture[&"presenter"] as MenuPresenter
	var views: Array[MenuEntryView] = _views(presenter, 7)
	_expect_window(fixture, 0, 3, 0, "竖直首屏")
	_press(fixture, KEY_UP)
	_expect_window(fixture, 0, 3, 0, "竖直首页首项上移无效")
	for index: int in range(1, 7):
		_press(fixture, KEY_DOWN)
		var start: int = floori(float(index) / 3.0) * 3
		_expect_window(fixture, start, mini(7 - start, 3), index, "竖直下移到条目 %d" % index)
	for _index: int in range(6):
		_press(fixture, KEY_UP)
	_expect_window(fixture, 0, 3, 0, "竖直回首页")
	for index: int in range(7):
		expect_same(presenter.get_view(_entry_id(index)), views[index], "竖直翻页复用视图 %d" % index)
	_free(fixture)


## 验证水平分页只沿左右方向前进、后退和跨页。
func test_paged_horizontal_window_uses_left_and_right() -> void:
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.page_size = 2
	var container: HBoxContainer = HBoxContainer.new()
	container.custom_minimum_size = Vector2(1800.0, 0.0)
	var fixture: Dictionary[StringName, Variant] = await _mount(container, policy, 5)
	_expect_window(fixture, 0, 2, 0, "横向首屏")
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 0, 2, 0, "单行横向下移无效")
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 0, 2, 0, "首屏首项左移无效")
	for index: int in range(1, 5):
		_press(fixture, KEY_RIGHT)
		var start: int = mini(index - index % 2, 4)
		_expect_window(fixture, start, mini(5 - start, 2), index, "横向右移到条目 %d" % index)
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 4, 1, 4, "横向末页短页右移无效")
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 2, 2, 3, "横向末页左移返回上一页末项")
	_press(fixture, KEY_LEFT)
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 0, 2, 1, "横向回到首页第二项")
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 0, 2, 0, "横向回到首页")
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 0, 2, 0, "横向首页首项左移无效")
	_free(fixture)


## 验证每页四项按三列重排，只使用页内实际行列并在整页末端翻页。
func test_paged_grid_reflows_each_page_and_turns_on_both_axes() -> void:
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.page_size = 4
	var container: GridContainer = GridContainer.new()
	container.columns = 3
	container.add_theme_constant_override(&"h_separation", 12)
	container.add_theme_constant_override(&"v_separation", 10)
	var fixture: Dictionary[StringName, Variant] = await _mount(container, policy, 11)
	var presenter: MenuPresenter = fixture[&"presenter"] as MenuPresenter
	var session: MenuSession = fixture[&"session"] as MenuSession
	_expect_window(fixture, 0, 4, 0, "网格第一页")
	expect_eq(policy.get_page_count(session.state), 3, "十一项每页四项应为三页")
	var views: Array[MenuEntryView] = _views(presenter, 11)
	var v0: Control = views[0] as Control
	var v1: Control = views[1] as Control
	var v2: Control = views[2] as Control
	var v3: Control = views[3] as Control
	expect_true(v1.position.x > v0.position.x and v1.position.y == v0.position.y, "第二项与首项同行")
	expect_true(v2.position.x > v1.position.x and v2.position.y == v0.position.y, "第三项与首项同行")
	expect_eq(v3.position.x, v0.position.x, "第四项换到下一行首列")
	expect_true(v3.position.y >= v1.position.y + v1.size.y, "第四项不与首行重叠")
	_press(fixture, KEY_RIGHT)
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 0, 4, 2, "第一页右移到行尾")
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 0, 4, 2, "第一页行尾不自动换行也不翻页")
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 0, 4, 2, "页内后续项未处理时下移不移动")
	_press(fixture, KEY_LEFT)
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 0, 4, 0, "第一页回到首项")
	_press(fixture, KEY_UP)
	_expect_window(fixture, 0, 4, 0, "全局首项上移无效")
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 0, 4, 3, "从首行首列下移到同页第二行首列")
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 4, 4, 4, "第一页末项右移翻到第二页开头")
	await _settle()
	var v4: Control = views[4] as Control
	var v5: Control = views[5] as Control
	var v6: Control = views[6] as Control
	var v7: Control = views[7] as Control
	expect_eq(v4.position, v0.position, "第二页首项复用第一页首项的位置")
	expect_true(v5.position.x > v4.position.x and v6.position.x > v5.position.x, "第二页首行按声明顺序排列")
	expect_eq(
		[v5.position.y, v6.position.y],
		[v4.position.y, v4.position.y],
		"第二页前三项同行"
	)
	expect_eq(v7.position.x, v4.position.x, "第二页第四项换行到首列")
	expect_true(v7.position.y >= v5.position.y + v5.size.y, "第二页第四项不与首行重叠")
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 4, 4, 5, "第二页右移到第二项")
	_press(fixture, KEY_RIGHT)
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 4, 4, 6, "第二页行尾保持当前页")
	_press(fixture, KEY_LEFT)
	_press(fixture, KEY_LEFT)
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 4, 4, 7, "第二页首列下移到第二行")
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 8, 3, 8, "第二页末项下移翻到下一短页开头")
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 8, 3, 9, "短末页首行右移到第二项")
	await _settle()
	var v8: Control = views[8] as Control
	var v9: Control = views[9] as Control
	var v10: Control = views[10] as Control
	expect_eq(
		[v8.position.y, v9.position.y, v10.position.y],
		[v8.position.y, v8.position.y, v8.position.y],
		"短末页三项同行"
	)
	expect_true(v8.position.x < v9.position.x and v9.position.x < v10.position.x, "短末页按声明顺序横向排列")
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 8, 3, 10, "末页右移到全局末项")
	_press(fixture, KEY_RIGHT)
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 8, 3, 10, "全局末项右移和下移均无效")
	_press(fixture, KEY_LEFT)
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 8, 3, 8, "回到短末页开头")
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 4, 4, 7, "短末页开头左移返回上一页末项")
	_press(fixture, KEY_UP)
	_expect_window(fixture, 4, 4, 4, "第二页第二行首列上移到同列首行")
	_press(fixture, KEY_UP)
	_expect_window(fixture, 0, 4, 3, "第二页首项上移返回第一页末项")
	await _settle()
	expect_eq(v3.position.x, v0.position.x, "返回第一页后第四项仍位于首列")
	expect_true(v3.position.y >= v1.position.y + v1.size.y, "返回第一页后第四项不覆盖首行")
	expect_eq(
		[v1.position.y, v2.position.y],
		[v0.position.y, v0.position.y],
		"返回第一页后前三项仍同行"
	)
	_press(fixture, KEY_UP)
	_expect_window(fixture, 0, 4, 0, "第一页第二行首列上移回到首项")
	for index: int in range(11):
		expect_same(presenter.get_view(_entry_id(index)), views[index], "网格分页复用视图 %d" % index)
	_free(fixture)


## 验证五项滚动窗口的中心槽为三，并在到达上、下边界时解除固定。
func test_scrolling_vertical_odd_window_centers_then_releases_at_edges() -> void:
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 5
	var container: VBoxContainer = VBoxContainer.new()
	container.custom_minimum_size = Vector2(520.0, 0.0)
	var fixture: Dictionary[StringName, Variant] = await _mount(container, policy, 10)
	var presenter: MenuPresenter = fixture[&"presenter"] as MenuPresenter
	expect_eq(ceili(float(policy.page_size) / 2.0), 3, "五项窗口的中心槽从一计为三")
	_expect_window(fixture, 0, 5, 0, "奇数窗口初始贴顶")
	var views: Array[MenuEntryView] = _views(presenter, 10)
	for index: int in range(1, 10):
		_press(fixture, KEY_DOWN)
		_expect_window(fixture, clampi(index - 2, 0, 5), 5, index, "竖直下移焦点至 %d" % index)
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 5, 5, 9, "到底后焦点固定在末槽且不再滚动")
	for index: int in range(8, -1, -1):
		_press(fixture, KEY_UP)
		_expect_window(fixture, clampi(index - 2, 0, 5), 5, index, "竖直上移焦点至 %d" % index)
	_press(fixture, KEY_UP)
	_expect_window(fixture, 0, 5, 0, "到顶后焦点固定在首槽且窗口不动")
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 0, 5, 0, "单列滚动竖排右移无反应")
	for index: int in range(10):
		expect_same(presenter.get_view(_entry_id(index)), views[index], "滚动不替换视图 %d" % index)
	_free(fixture)


## 验证四项偶数窗口的中心槽为二，并检查中心附近的双向渐进滚动。
func test_scrolling_vertical_even_window_uses_ceiling_center() -> void:
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 4
	var container: VBoxContainer = VBoxContainer.new()
	container.custom_minimum_size = Vector2(520.0, 0.0)
	var fixture: Dictionary[StringName, Variant] = await _mount(container, policy, 8)
	expect_eq(ceili(float(policy.page_size) / 2.0), 2, "四项窗口的中心槽为二")
	_expect_window(fixture, 0, 4, 0, "偶数窗口初始贴顶")
	for index: int in range(1, 8):
		_press(fixture, KEY_DOWN)
		_expect_window(fixture, clampi(index - 1, 0, 4), 4, index, "偶数窗口下移到焦点 %d" % index)
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 4, 4, 7, "偶数窗口末尾焦点停在最后一槽")
	for index: int in range(6, -1, -1):
		_press(fixture, KEY_UP)
		_expect_window(fixture, clampi(index - 1, 0, 4), 4, index, "偶数窗口上移到焦点 %d" % index)
	_press(fixture, KEY_UP)
	_expect_window(fixture, 0, 4, 0, "偶数窗口到顶后焦点停在首槽")
	_free(fixture)


## 验证三项水平滚动窗口只沿左右方向渐进前进、后退及贴边。
func test_scrolling_horizontal_window_uses_horizontal_sequence() -> void:
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 3
	var container: HBoxContainer = HBoxContainer.new()
	container.custom_minimum_size = Vector2(1800.0, 0.0)
	var fixture: Dictionary[StringName, Variant] = await _mount(container, policy, 8)
	expect_eq(ceili(float(policy.page_size) / 2.0), 2, "三项横向窗口中心槽为二")
	_expect_window(fixture, 0, 3, 0, "横向窗口初始贴左")
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 0, 3, 0, "单行横排下移无反应")
	for index: int in range(1, 8):
		_press(fixture, KEY_RIGHT)
		_expect_window(fixture, clampi(index - 1, 0, 5), 3, index, "横向右移到焦点 %d" % index)
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 5, 3, 7, "横向到右端后焦点停在末槽")
	_press(fixture, KEY_UP)
	_expect_window(fixture, 5, 3, 7, "单行横排上移无反应")
	for index: int in range(6, -1, -1):
		_press(fixture, KEY_LEFT)
		_expect_window(fixture, clampi(index - 1, 0, 5), 3, index, "横向左移到焦点 %d" % index)
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 0, 3, 0, "横向到左端后窗口不再滚动")
	_free(fixture)


## 验证二维滚动沿完整网格找邻项，并把连续窗口按三列重新排列。
func test_scrolling_grid_keeps_directional_neighbors_and_reflows_window() -> void:
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 5
	var container: GridContainer = GridContainer.new()
	container.columns = 3
	container.add_theme_constant_override(&"h_separation", 12)
	container.add_theme_constant_override(&"v_separation", 10)
	var fixture: Dictionary[StringName, Variant] = await _mount(container, policy, 12)
	var presenter: MenuPresenter = fixture[&"presenter"] as MenuPresenter
	_expect_window(fixture, 0, 5, 0, "网格滚动初始窗口")
	var views: Array[MenuEntryView] = _views(presenter, 12)
	var v: Array[Control] = []
	for item: MenuEntryView in views:
		v.append(item as Control)
	expect_eq(
		[v[0].position.y, v[1].position.y, v[2].position.y],
		[v[0].position.y, v[0].position.y, v[0].position.y],
		"首屏前三项排满首行"
	)
	expect_eq(
		[v[3].position.x, v[4].position.x],
		[v[0].position.x, v[1].position.x],
		"首屏后两项换行并对齐"
	)
	expect_true(v[3].position.y >= v[1].position.y + v[1].size.y, "首屏第二行不与首行重叠")
	_press(fixture, KEY_RIGHT)
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 0, 5, 2, "网格首行右移到第三项")
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 0, 5, 2, "首行末尾右移保持在当前行尾")
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 3, 5, 5, "向下滚动到完整邻接关系的第六项")
	await _settle()
	expect_eq(
		[v[3].position.y, v[4].position.y, v[5].position.y],
		[v[3].position.y, v[3].position.y, v[3].position.y],
		"滚动后第三至第五项重排到首行"
	)
	expect_true(
		v[3].position.x < v[4].position.x and v[4].position.x < v[5].position.x,
		"新窗口首行按原顺序铺满三列"
	)
	expect_eq(
		[v[6].position.x, v[7].position.x],
		[v[3].position.x, v[4].position.x],
		"第六第七项对齐重排第二行前两列"
	)
	expect_eq(v[6].position.y, v[7].position.y, "重排第二行两项同高")
	expect_true(v[6].position.y >= v[3].position.y + v[3].size.y, "重排第二行不与首行重叠")
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 6, 5, 8, "滚到中部后焦点位于中心槽")
	await _settle()
	expect_eq(
		[v[6].position.y, v[7].position.y, v[8].position.y],
		[v[6].position.y, v[6].position.y, v[6].position.y],
		"焦点第八项处于重排首行第三列"
	)
	expect_true(v[8].position.x > v[7].position.x, "第八项位于重排首行最右列")
	expect_eq(
		[v[9].position.x, v[10].position.x],
		[v[6].position.x, v[7].position.x],
		"第九第十项位于重排第二行前两列"
	)
	expect_eq(v[9].position.y, v[10].position.y, "第九第十项在第二行同高")
	expect_true(v[9].position.y >= v[6].position.y + v[6].size.y, "第九项不与重排首行重叠")
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 7, 5, 11, "到末项时窗口贴底且焦点离开中心槽")
	await _settle()
	expect_eq(
		[v[7].position.y, v[8].position.y, v[9].position.y],
		[v[7].position.y, v[7].position.y, v[7].position.y],
		"滚到底后第七至第九项排在重排首行"
	)
	expect_eq(
		[v[10].position.y, v[11].position.y],
		[v[10].position.y, v[10].position.y],
		"末两项重排到窗口末行"
	)
	expect_eq(
		[v[10].position.x, v[11].position.x],
		[v[7].position.x, v[8].position.x],
		"末两项对齐窗口末行前两列"
	)
	expect_true(v[11].position.y >= v[8].position.y + v[8].size.y, "末项位于重排首行下方")
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 7, 5, 11, "末项继续下移无反应")
	_press(fixture, KEY_UP)
	_expect_window(fixture, 6, 5, 8, "离开底部后回到中心槽并反向滚动")
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 5, 5, 7, "离开中心后仍按完整网格左移一项")
	await _settle()
	expect_eq(
		[v[5].position.y, v[6].position.y, v[7].position.y],
		[v[5].position.y, v[5].position.y, v[5].position.y],
		"新窗口第五至第七项重排到首行"
	)
	expect_true(
		v[8].position.y > v[5].position.y and v[9].position.y == v[8].position.y,
		"新窗口第八第九项重排到第二行"
	)
	expect_eq(
		[v[8].position.x, v[9].position.x],
		[v[5].position.x, v[6].position.x],
		"新窗口第八第九项对齐第二行前两列"
	)
	_press(fixture, KEY_UP)
	_expect_window(fixture, 2, 5, 4, "网格上移进入上一逻辑行")
	_press(fixture, KEY_RIGHT)
	_expect_window(fixture, 3, 5, 5, "网格右移保持完整布局邻接关系")
	_press(fixture, KEY_LEFT)
	_press(fixture, KEY_LEFT)
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 1, 5, 3, "连续左移到原布局行首后停在当前项")
	_press(fixture, KEY_UP)
	_expect_window(fixture, 0, 5, 0, "从原布局第二行首列上移回到顶部窗口")
	await _settle()
	expect_eq(
		[v[0].position.y, v[1].position.y, v[2].position.y],
		[v[0].position.y, v[0].position.y, v[0].position.y],
		"返回顶部后前三项恢复首行排列"
	)
	expect_eq(
		[v[3].position.x, v[4].position.x],
		[v[0].position.x, v[1].position.x],
		"返回顶部后后两项恢复第二行对齐"
	)
	_press(fixture, KEY_UP)
	_expect_window(fixture, 0, 5, 0, "首项上移无反应")
	_press(fixture, KEY_LEFT)
	_expect_window(fixture, 0, 5, 0, "首项左移无反应")
	for index: int in range(12):
		expect_same(presenter.get_view(_entry_id(index)), views[index], "网格滚动复用视图 %d" % index)
	_free(fixture)


## 验证切换窗口策略后立即按新布局呈现，不复用旧策略缓存的视图坐标。
func test_switching_from_paged_to_scrolling_rebuilds_layout_before_reordering() -> void:
	var paged: PagedNavigationPolicy = PagedNavigationPolicy.new()
	paged.page_size = 3
	var container: VBoxContainer = VBoxContainer.new()
	var fixture: Dictionary[StringName, Variant] = await _mount(container, paged, 7)
	var presenter: MenuPresenter = fixture[&"presenter"] as MenuPresenter
	var session: MenuSession = fixture[&"session"] as MenuSession
	_expect_window(fixture, 0, 3, 0, "切换策略前为三页分页")
	var scrolling: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	scrolling.page_size = 5
	session.policy = scrolling
	fixture[&"policy"] = scrolling
	presenter.refresh()
	await _settle()
	_expect_window(fixture, 0, 5, 0, "分页切到五项滚动后的首屏")
	_press(fixture, KEY_DOWN)
	_press(fixture, KEY_DOWN)
	_expect_window(fixture, 0, 5, 2, "新布局后的方向输入按真实滚动窗口居中")
	session.policy = paged
	fixture[&"policy"] = paged
	presenter.refresh()
	await _settle()
	_expect_window(fixture, 0, 3, 2, "从滚动切回分页时复用当前焦点并重建分页布局")
	_free(fixture)
