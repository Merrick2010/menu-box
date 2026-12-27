extends MenuShowcaseBase


##
## 九个菜单能力演示的总入口。
##
## 九个入口卡全部声明在场景树中，鼠标点击、方向键加 Enter 或空格都能打开。[br]
## 数字键 1–9 可直接跳到对应演示，本页是项目主场景，各演示的页脚可返回这里。
##


## 九个入口按钮依次打开的场景路径，顺序与场景树中的 EntryButton1–9 一致。
const ENTRY_PATHS: Array[String] = [
	"res://scenes/examples/menu_input_demo/menu_input_demo.tscn",
	"res://scenes/examples/menu_navigation_demo/menu_navigation_demo.tscn",
	"res://scenes/examples/menu_native_demo/menu_native_demo.tscn",
	"res://scenes/examples/menu_skin_demo/menu_skin_demo.tscn",
	"res://scenes/examples/menu_nested_demo/menu_nested_demo.tscn",
	"res://scenes/examples/menu_complete_demo/menu_complete_demo.tscn",
	"res://scenes/examples/menu_embedded_demo/menu_embedded_demo.tscn",
	"res://scenes/examples/menu_save_slots_demo/menu_save_slots_demo.tscn",
	"res://scenes/examples/menu_free_placement_demo/menu_free_placement_demo.tscn",
]


## 已发出的场景切换，用于避免连点重复加载。
var _opening: bool = false


## 场景树中按入口顺序声明的九个入口按钮。
@onready var _buttons: Array[Button] = [
	$HubMargin/HubRow/HubEntries/EntryCard1/EntryButton1,
	$HubMargin/HubRow/HubEntries/EntryCard2/EntryButton2,
	$HubMargin/HubRow/HubEntries/EntryCard3/EntryButton3,
	$HubMargin/HubRow/HubEntries/EntryCard4/EntryButton4,
	$HubMargin/HubRow/HubEntries/EntryCard5/EntryButton5,
	$HubMargin/HubRow/HubEntries/EntryCard6/EntryButton6,
	$HubMargin/HubRow/HubEntries/EntryCard7/EntryButton7,
	$HubMargin/HubRow/HubEntries/EntryCard8/EntryButton8,
	$HubMargin/HubRow/HubEntries/EntryCard9/EntryButton9,
]


func _ready() -> void:
	page_title_label = $HubMargin/HubRow/HubHero/HubTitle
	for index: int in range(_buttons.size()):
		_buttons[index].pressed.connect(_on_entry_pressed.bind(ENTRY_PATHS[index]))
	_buttons[0].grab_focus.call_deferred()


## 总入口无需再用 Esc 返回自身，使焦点留在当前按钮上。
func _is_escape_handled() -> bool:
	return false


## 把数字键 1–9 映射为对应的演示入口，并消费已识别的按键。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode < KEY_1 or key.keycode > KEY_9:
		return
	get_viewport().set_input_as_handled()
	_on_entry_pressed(ENTRY_PATHS[key.keycode - KEY_1])


## 打开入口按钮绑定的演示场景，切换失败时允许再次尝试。
func _on_entry_pressed(p_path: String) -> void:
	if _opening:
		return
	_opening = true
	var error_code: Error = get_tree().change_scene_to_file(p_path)
	if error_code != OK:
		_opening = false
		push_error("无法打开演示场景：%s（错误码 %d）" % [p_path, error_code])
