extends MenuTestCase


##
## 多级可见式菜单演示的端到端测试。
##
## 直接挂载真实演示场景，通过共享路由与栈驱动焦点、确认和取消，验证固定节点树预览、
## 动态装备内容、精灵图焦点标记、父层暂停可见以及无 PackedScene 的临时强化层。
##


## 待测试的演示场景。
const TEST_SCENE: PackedScene = preload(
	"res://scenes/examples/menu_persistent_demo/menu_persistent_demo.tscn"
)

## 初始由赤焰剑士预览装备时的状态摘要。
const STATUS_PREVIEW_EMBER: String = (
	"共享栈 1 层｜顶层：角色选择｜焦点：焰刃 · 赤焰剑士｜"
	+ "装备栏：常驻预览 · 可见但不接收输入"
)

## 装备栏获得焦点时的状态摘要。
const STATUS_EQUIPMENT_ACTIVE: String = (
	"共享栈 2 层｜顶层：装备栏｜焦点：霜羽长弓｜"
	+ "装备栏：获得焦点 · 角色选择已暂停"
)

## 临时强化层覆盖装备栏时的三层状态摘要。
const STATUS_UPGRADE_ACTIVE: String = (
	"共享栈 3 层｜顶层：强化预览｜焦点：确认强化｜"
	+ "装备栏：暂停但可见 · 强化层临时覆盖"
)

## 返回霜华游侠角色页并恢复预览时的状态摘要。
const STATUS_PREVIEW_ARIA: String = (
	"共享栈 1 层｜顶层：角色选择｜焦点：霜羽 · 霜华游侠｜"
	+ "装备栏：常驻预览 · 可见但不接收输入"
)


## 挂载真实演示场景，让控件树与菜单会话完成初始化。
func _mount_scene() -> MenuPersistentDemo:
	var scene: MenuPersistentDemo = TEST_SCENE.instantiate() as MenuPersistentDemo
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(scene)
	return scene


## 从测试根移除并释放演示场景。
func _unmount_scene(p_scene: MenuPersistentDemo) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if p_scene.get_parent() == tree.root:
		tree.root.remove_child(p_scene)
	p_scene.free()


## 读取默认条目视图的私有值文本，用于确认数据变化已经反映到界面。
func _get_value_text(p_view: Control) -> String:
	var label: Label = p_view.get("_value_label") as Label
	return label.text


## 读取默认条目视图的私有标题文本。
func _get_name_text(p_view: Control) -> String:
	var label: Label = p_view.get("_name_label") as Label
	return label.text


## 返回默认条目视图的焦点纹理控件。
func _get_focus_icon(p_view: Control) -> TextureRect:
	return p_view.get("_focus_icon") as TextureRect


## 读取固定根上预放的展示器。
func _get_equipment_presenter(p_root: Control) -> MenuPresenter:
	return p_root.get_node("EquipmentPresenter") as MenuPresenter


## 通过共享路由器发送一次单位移动意图。
func _move(p_router: MenuInputRouter, p_direction: Vector2i) -> void:
	expect_true(
		p_router.route_intent(MenuIntent.move(p_direction)),
		"路由器应接受移动意图",
	)


## 通过共享路由器发送一次确认意图。
func _confirm(p_router: MenuInputRouter) -> void:
	expect_true(p_router.route_intent(MenuIntent.confirm()), "路由器应接受确认意图")


## 初始只有角色页活动，但固定装备栏已经作为可见预览渲染，且高亮使用菱形纹理。
func test_initial_fixed_preview_uses_texture_marker() -> void:
	var demo: MenuPersistentDemo = _mount_scene()
	var controller: MenuController = demo.get_controller_for_test()
	var host: MenuSceneHost = demo.get_scene_host_for_test()
	var stack: MenuStack = controller.stack
	var party_session: MenuSession = stack.get_active_session()
	var equipment_session: MenuSession = host.get_layer_session(&"equipment")
	var equipment_root: Control = demo.get_equipment_root_for_test()
	expect_eq(stack.get_depth(), 1, "初始只压入角色页")
	expect_eq(party_session.state.page_id, &"party", "初始活动页是角色选择")
	expect_eq(party_session.state.focus_id, &"hero_ember", "初始聚焦第一个角色")
	expect_not_null(equipment_session, "常驻装备栏已经建立预览会话")
	expect_ne(party_session, equipment_session, "预览会话不属于共享栈的活动层")
	expect_eq(host.get_layer_count(&"equipment"), 1, "装备栏只登记一个固定节点层")
	expect_same(host.get_layer_root(equipment_session), equipment_root, "预览层复用传入的固定根")
	expect_same(equipment_root.get_parent(), host, "固定根由宿主接管并留在场景树中")
	expect_true(equipment_root.visible, "没有焦点的常驻装备栏仍然可见")
	expect_eq(equipment_root.process_mode, Node.PROCESS_MODE_DISABLED, "预览期间不做处理")
	expect_true(demo._base_layer.visible, "角色页在底层可见")
	expect_eq(equipment_session.state.focus_id, &"weapon", "装备栏预先聚焦首个槽位")
	expect_eq(
		str((equipment_session.state.find_entry(&"weapon") as MenuEntryState).metadata[&"label"]),
		"赤焰长剑",
		"预览数据来自当前首个角色",
	)
	var skin: MenuSkin = demo.get_party_skin_for_test()
	var style: MenuEntryStyle = skin.default_style
	expect_same(style.focus_icon, MenuPersistentDemo.DIAMOND_TEXTURE, "皮肤使用独立菱形纹理")
	expect_eq(style.focus_icon_size, Vector2(28.0, 28.0), "纹理标记使用配置的显示尺寸")
	var party_view: Control = demo._base_presenter.get_view(&"hero_ember")
	expect_not_null(party_view, "聚焦角色已经创建默认条目视图")
	var icon: TextureRect = _get_focus_icon(party_view)
	expect_not_null(icon, "默认条目视图提供 TextureRect")
	expect_same(icon.texture, style.focus_icon, "聚焦角色显示菱形纹理")
	expect_true(icon.visible, "聚焦角色的纹理节点显示")
	expect_eq(icon.modulate.a, 1.0, "聚焦角色的纹理完全不透明")
	expect_eq(icon.custom_minimum_size, Vector2(28.0, 28.0), "图标按皮肤尺寸占位")
	expect_false((party_view.get("_arrow_label") as Label).visible, "显示纹理时不叠出文字标记")
	var weapon_view: Control = demo._equipment_root.get_node("EquipmentPresenter").get_view(&"weapon")
	expect_not_null(weapon_view, "预览装备值已经渲染为条目视图")
	expect_eq(_get_name_text(weapon_view), "赤焰长剑", "预览标题已显示")
	expect_eq(_get_value_text(weapon_view), "攻击 +18", "预览数值已显示")
	expect_eq(demo.get_status_text_for_test(), STATUS_PREVIEW_EMBER, "初始状态摘要准确")
	expect_eq(demo.get_result_text_for_test(), "最近返回：尚无。", "初始没有返回记录")
	_unmount_scene(demo)


## 方向键与鼠标悬停都切换角色预览，只改数据与显示，不重建装备栏或条目视图。
func test_highlight_switches_equipment_and_reuses_views() -> void:
	var demo: MenuPersistentDemo = _mount_scene()
	var controller: MenuController = demo.get_controller_for_test()
	var host: MenuSceneHost = demo.get_scene_host_for_test()
	var router: MenuInputRouter = demo.get_router_for_test()
	router.mouse_input_enabled = true
	var stack: MenuStack = controller.stack
	var party_session: MenuSession = stack.get_active_session()
	var equipment_session: MenuSession = host.get_layer_session(&"equipment")
	var equipment_root: Control = demo.get_equipment_root_for_test()
	var equipment_page: MenuPage = equipment_root.get_node("EquipmentPage") as MenuPage
	var equipment_presenter: MenuPresenter = _get_equipment_presenter(equipment_root)
	var ember_view: Control = demo._base_presenter.get_view(&"hero_ember")
	var aria_view: Control = demo._base_presenter.get_view(&"hero_aria")
	var weapon_view: Control = equipment_presenter.get_view(&"weapon")
	var armor_view: Control = equipment_presenter.get_view(&"armor")
	expect_eq(demo._equipment_rows.get_child_count(), 4, "装备栏初始有四个条目视图")
	_move(router, Vector2i.DOWN)
	expect_eq(party_session.state.focus_id, &"hero_aria", "下移聚焦第二个角色")
	expect_same(stack.get_active_session(), party_session, "预览不压入新的会话")
	expect_eq(stack.get_depth(), 1, "移动不改变栈深度")
	expect_eq(demo.get_pending_upgrade_title_for_test(), "", "移动预览本身不写入强化暂存")
	expect_same(host.get_layer_session(&"equipment"), equipment_session, "仍使用同一预览会话")
	expect_same(demo.get_equipment_root_for_test(), equipment_root, "根节点引用不变")
	expect_same(equipment_root.get_node("EquipmentPage"), equipment_page, "页面节点不变")
	expect_same(equipment_presenter.get_view(&"weapon"), weapon_view, "武器视图节点不变")
	expect_same(equipment_presenter.get_view(&"armor"), armor_view, "护甲视图节点不变")
	expect_eq(demo._equipment_rows.get_child_count(), 4, "切换角色不会追加或销毁视图")
	expect_eq(_get_name_text(weapon_view), "霜羽长弓", "武器标题切到霜羽的装备")
	expect_eq(_get_value_text(weapon_view), "攻击 +15", "武器数值切到霜羽的装备")
	expect_eq(_get_name_text(armor_view), "夜露披风", "护甲标题同步")
	expect_eq(_get_value_text(armor_view), "闪避 +12%", "护甲数值同步")
	var title_label: Label = equipment_root.get_node(
		"EquipmentPanel/EquipmentMargin/EquipmentColumn/EquipmentTitle"
	) as Label
	expect_eq(title_label.text, "霜羽的装备", "右侧装备栏标题同步")
	expect_eq(_get_focus_icon(ember_view).modulate.a, 0.0, "旧角色焦点图标淡出")
	expect_eq(_get_focus_icon(aria_view).modulate.a, 1.0, "新角色焦点图标点亮")
	expect_eq(
		equipment_session.state.find_entry(&"weapon").value,
		{"hero_id": &"hero_aria", "text": "攻击 +15"},
		"会话值记录新角色装备",
	)
	_move(router, Vector2i.DOWN)
	expect_eq(party_session.state.focus_id, &"hero_sage", "再下移聚焦第三个角色")
	expect_eq(_get_name_text(weapon_view), "星辉法杖", "同一视图显示岚心的武器")
	expect_eq(_get_value_text(weapon_view), "法术 +22", "同一视图显示岚心的数值")
	expect_eq(_get_value_text(armor_view), "护盾 +16", "同一护甲视图更新为岚心数值")
	expect_true(router.focus_entry(&"hero_aria"), "鼠标输入开启时悬停入口应被接受")
	expect_eq(party_session.state.focus_id, &"hero_aria", "鼠标悬停直接聚焦对应角色")
	expect_eq(stack.get_depth(), 1, "悬停不会确认角色")
	expect_eq(_get_name_text(weapon_view), "霜羽长弓", "悬停同步霜羽装备预览")
	expect_eq(demo._equipment_rows.get_child_count(), 4, "混合输入之后仍只有四行")
	expect_same(equipment_presenter.get_view(&"weapon"), weapon_view, "混合输入之后仍是原视图")
	_unmount_scene(demo)


## 确认角色后焦点交给固定装备栏，角色菜单保留视图但暂停，底层不再接收处理。
func test_confirm_focuses_persistent_equipment_and_pauses_party() -> void:
	var demo: MenuPersistentDemo = _mount_scene()
	var controller: MenuController = demo.get_controller_for_test()
	var host: MenuSceneHost = demo.get_scene_host_for_test()
	var router: MenuInputRouter = demo.get_router_for_test()
	var stack: MenuStack = controller.stack
	var party_session: MenuSession = stack.get_active_session()
	var equipment_session: MenuSession = host.get_layer_session(&"equipment")
	var equipment_root: Control = demo.get_equipment_root_for_test()
	var weapon_view: Control = _get_equipment_presenter(equipment_root).get_view(&"weapon")
	var hero_view: Control = demo._base_presenter.get_view(&"hero_aria")
	_move(router, Vector2i.DOWN)
	_confirm(router)
	expect_eq(stack.get_depth(), 2, "确认角色压入装备栏")
	expect_eq(stack.get_active_session().state.page_id, &"equipment", "装备栏成为活动页面")
	expect_same(stack.get_active_session(), equipment_session, "活动页就是先前创建的预览会话")
	expect_same(host.get_layer_root(equipment_session), equipment_root, "进入后仍是同一固定根节点")
	expect_true(equipment_root.visible, "获得焦点的装备栏可见")
	expect_ne(equipment_root.process_mode, Node.PROCESS_MODE_DISABLED, "装备栏恢复处理")
	expect_true(demo._base_layer.visible, "角色页不因失去焦点而隐藏")
	expect_eq(demo._base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "角色页暂停处理")
	expect_same(stack.get_sessions()[0], party_session, "角色会话保留在栈底")
	expect_eq(party_session.state.focus_id, &"hero_aria", "离开角色页之后保留它的焦点")
	expect_eq(equipment_session.state.focus_id, &"weapon", "进入装备栏后聚焦首个槽位")
	expect_same(_get_equipment_presenter(equipment_root).get_view(&"weapon"), weapon_view, "装备视图没有被重建")
	expect_same(demo._base_presenter.get_view(&"hero_aria"), hero_view, "角色视图没有被重建")
	expect_true(
		_get_equipment_presenter(equipment_root).is_pinned_to(equipment_session),
		"装备展示器现绑定活动会话",
	)
	expect_eq(demo.get_status_text_for_test(), STATUS_EQUIPMENT_ACTIVE, "装备栏活动时状态摘要准确")
	expect_eq(_get_value_text(weapon_view), "攻击 +15", "进入装备栏后显示已高亮角色的装备")
	var dim: ColorRect = host.get_node("MenuSceneParentDimOverlay") as ColorRect
	expect_not_null(dim, "场景宿主保留内置父层遮罩节点")
	expect_false(dim.visible, "演示关闭父层遮罩，角色与装备栏保持正常亮度")
	expect_true(is_zero_approx(dim.color.a), "暗化透明度为零")
	expect_true(is_zero_approx(host.parent_dim_opacity), "演示配置的父层暗化为零")
	expect_true(equipment_root.is_visible_in_tree(), "进入强化子页前装备栏在树上可见")
	expect_true(demo._base_layer.is_visible_in_tree(), "底层角色页始终可见且不压暗")
	var blocker: Control = host.get_input_blocker()
	expect_not_null(blocker, "场景式装备栏有输入拦截层")
	expect_true(blocker.visible, "活动装备栏期间拦截器开启")
	_unmount_scene(demo)


## 临时强化层确认与取消都只弹出自己，每次进入实例化新场景，返回数据刷新装备层和角色页记录。
func test_factory_layers_return_results_and_rebuild_each_time() -> void:
	var demo: MenuPersistentDemo = _mount_scene()
	var controller: MenuController = demo.get_controller_for_test()
	var host: MenuSceneHost = demo.get_scene_host_for_test()
	var router: MenuInputRouter = demo.get_router_for_test()
	var stack: MenuStack = controller.stack
	var equipment_root: Control = demo.get_equipment_root_for_test()
	_move(router, Vector2i.DOWN)
	_confirm(router)
	var equipment_session: MenuSession = stack.get_active_session()
	expect_eq(equipment_session.state.page_id, &"equipment", "先进入装备栏")
	_move(router, Vector2i.DOWN)
	expect_eq(equipment_session.state.focus_id, &"armor", "选择护甲槽位")
	expect_eq(host.get_layer_count(&"upgrade_preview"), 0, "打开之前没有强化层")
	_confirm(router)
	expect_eq(stack.get_depth(), 3, "确认槽位压入临时强化层")
	var first_session: MenuSession = stack.get_active_session()
	expect_eq(first_session.state.page_id, &"upgrade_preview", "活动页为强化预览")
	expect_eq(host.get_layer_count(&"upgrade_preview"), 1, "只有一个临时强化层")
	var first_root: Control = host.get_layer_root(first_session)
	expect_not_null(first_root, "临时强化层的控件根已进入宿主")
	expect_eq(first_root.name, &"UpgradeFactoryRoot", "根节点沿用演示的命名约定")
	expect_false(first_root.scene_file_path.is_empty(), "临时层根来自静态 PackedScene 实例")
	expect_not_null(first_root.get_node_or_null("UpgradeCenter"), "静态声明的子树已经存在")
	var first_page: MenuPage = first_root.get_node("UpgradePage") as MenuPage
	expect_eq(first_page.page_id, first_session.state.page_id, "运行时创建的页面绑定到临时会话")
	expect_same(first_root.get_parent(), host, "临时根由宿主托管")
	expect_eq(demo.get_pending_upgrade_title_for_test(), "夜露披风", "工厂标题使用当前角色已选中的槽位名")
	expect_true(equipment_root.visible, "被临时层覆盖的常驻装备栏仍可见")
	expect_eq(equipment_root.process_mode, Node.PROCESS_MODE_DISABLED, "被覆盖的装备栏暂停处理")
	expect_true(demo._base_layer.visible, "最底层角色页仍可见")
	expect_eq(demo._base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "最底层角色页仍暂停")
	expect_eq(demo.get_status_text_for_test(), STATUS_UPGRADE_ACTIVE, "三层可见时状态摘要准确")
	var upgrade_presenter: MenuPresenter = first_root.get_node("UpgradePresenter") as MenuPresenter
	expect_true(upgrade_presenter.is_pinned_to(first_session), "临时层的展示器绑定自己的会话")
	_confirm(router)
	expect_eq(stack.get_depth(), 2, "确认强化只弹出临时层")
	expect_same(stack.get_active_session(), equipment_session, "返回原装备栏会话")
	expect_eq(equipment_session.state.focus_id, &"armor", "返回后装备栏焦点保留")
	expect_eq(
		equipment_session.state.find_entry(&"armor").metadata[&"value_text"],
		"闪避 +12%",
		"取消或确认预览不改写装备数据",
	)
	expect_eq(host.get_layer_count(&"upgrade_preview"), 0, "一次性工厂层弹出后不留在池中")
	expect_eq(demo._upgrade_count, 1, "确认强化计数递增")
	expect_eq(demo.get_result_text_for_test(), "最近返回：强化预览 → 装备栏｜已强化 夜露披风，演示累计 1 次", "确认返回结果写入记录")
	expect_true(equipment_root.visible, "返回后固定装备栏仍可见")
	expect_ne(equipment_root.process_mode, Node.PROCESS_MODE_DISABLED, "返回后装备栏恢复处理")
	expect_true(demo._base_layer.visible, "返回装备栏不恢复最底层处理")
	expect_eq(demo._base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "角色页仍暂停")
	_confirm(router)
	expect_eq(stack.get_depth(), 3, "再次确认槽位再次压入临时层")
	var second_session: MenuSession = stack.get_active_session()
	expect_ne(second_session, first_session, "每次打开强化预览使用全新会话")
	var second_root: Control = host.get_layer_root(second_session)
	expect_not_null(second_root, "第二次进入同样实例化新根")
	expect_ne(second_root, first_root, "每次压栈重新实例化节点树")
	var second_page: MenuPage = second_root.get_node("UpgradePage") as MenuPage
	expect_ne(second_page, first_page, "页面也不是旧实例")
	expect_eq(second_root.name, &"UpgradeFactoryRoot", "新根使用同样的结构约定")
	_move(router, Vector2i.DOWN)
	expect_eq(second_session.state.focus_id, &"upgrade_cancel", "移动到暂不强化")
	_confirm(router)
	expect_eq(stack.get_depth(), 2, "取消强化同样只弹出临时层")
	expect_same(stack.get_active_session(), equipment_session, "取消后回到原装备栏")
	expect_eq(demo._upgrade_count, 1, "取消不会增加强化次数")
	expect_eq(demo.get_result_text_for_test(), "最近返回：强化预览 → 装备栏｜取消强化 夜露披风，未修改装备", "取消消息也通过返回数据写入记录")
	expect_true(first_root != null and second_root != null, "两次进入的强化层根均已实际实例化")
	expect_eq(host.get_layer_count(&"upgrade_preview"), 0, "取消的一次性层也已释放")
	_unmount_scene(demo)


## 离开装备栏带着数据回到角色页并恢复处理。[br]
## 再次进入复用固定根、预览会话和栏内焦点。
func test_leave_and_reenter_preserve_fixed_layer_state() -> void:
	var demo: MenuPersistentDemo = _mount_scene()
	var controller: MenuController = demo.get_controller_for_test()
	var host: MenuSceneHost = demo.get_scene_host_for_test()
	var router: MenuInputRouter = demo.get_router_for_test()
	var stack: MenuStack = controller.stack
	var party_session: MenuSession = stack.get_active_session()
	var equipment_root: Control = demo.get_equipment_root_for_test()
	var equipment_session: MenuSession = host.get_layer_session(&"equipment")
	_move(router, Vector2i.DOWN)
	_confirm(router)
	expect_eq(equipment_session.state.focus_id, &"weapon", "首次进入聚焦首个槽位")
	_move(router, Vector2i.UP)
	expect_eq(equipment_session.state.focus_id, &"leave_equipment", "上移环回离开选项")
	_confirm(router)
	expect_eq(stack.get_depth(), 1, "离开装备栏弹回角色页")
	expect_same(stack.get_active_session(), party_session, "角色页仍使用原会话")
	expect_eq(party_session.state.focus_id, &"hero_aria", "回到角色页仍高亮先前选中的角色")
	expect_true(demo._base_layer.visible, "返回后角色页可见")
	expect_ne(demo._base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "返回后角色页恢复处理")
	expect_true(equipment_root.visible, "退出焦点后装备栏仍作为预览可见")
	expect_eq(equipment_root.process_mode, Node.PROCESS_MODE_DISABLED, "退出焦点后装备栏预览暂停处理")
	expect_eq(host.get_layer_count(&"equipment"), 1, "常驻装备栏没有被销毁")
	expect_eq(demo.get_result_text_for_test(), "最近返回：装备栏 → 角色选择｜离开装备栏，回到霜羽的角色选择", "离开返回消息记录当前角色")
	expect_eq(demo.get_status_text_for_test(), STATUS_PREVIEW_ARIA, "返回角色页后状态摘要恢复预览")
	var weapon_view: Control = _get_equipment_presenter(equipment_root).get_view(&"weapon")
	expect_eq(_get_name_text(weapon_view), "霜羽长弓", "返回后装备栏保留已预览角色的内容")
	_confirm(router)
	expect_eq(stack.get_depth(), 2, "再次确认角色重新进入装备栏")
	expect_same(stack.get_active_session(), equipment_session, "再次进入复用了装备栏预览会话")
	expect_same(host.get_layer_root(stack.get_active_session()), equipment_root, "再次进入仍是同一个固定根")
	expect_eq(host.get_layer_count(&"equipment"), 1, "复用没有复制第二个装备栏")
	expect_eq(equipment_session.state.focus_id, &"leave_equipment", "栏内焦点也保留在离开选项")
	expect_true(equipment_root.visible, "重新进入后固定根可见")
	expect_ne(equipment_root.process_mode, Node.PROCESS_MODE_DISABLED, "重新进入后固定根恢复处理")
	expect_eq(demo._base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "重新进入后角色页再次暂停")
	expect_eq(demo.get_pending_upgrade_title_for_test(), "", "未确认任何槽位时强化暂存标题保持为空")
	var armor_view: Control = _get_equipment_presenter(equipment_root).get_view(&"armor")
	expect_eq(_get_value_text(armor_view), "闪避 +12%", "再次进入仍显示先前角色的装备")
	_unmount_scene(demo)
