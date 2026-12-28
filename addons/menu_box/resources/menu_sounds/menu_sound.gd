@tool
class_name MenuSound
extends Resource


##
## 菜单操作提示音资源。
##
## 四个槽位分别保存确认、取消、禁用确认和移动的 WAV。[br]
## 由 [MenuEntryStyle] 持有，展示器在操作实际生效后交给对应条目视图播放。[br]
## 移动音效使用新焦点目标的样式，在目标视图的播放器播放。悬停发声默认关闭。
##


@export_group("Feedback Sounds")
## 确认操作被接受时播放的声音。[br]
## 动作成功返回 [MenuResult.none] 留在本页时也播放，未处理的拒绝不播放。[br]
## 为 null 时静音。
@export var confirm_sound: AudioStreamWAV = null

## 取消操作被菜单接受时播放的声音。[br]
## 为 null 时静音。
@export var cancel_sound: AudioStreamWAV = null

## 对禁用条目确认或激活被拒绝时播放的声音。[br]
## 为 null 时静音。
@export var disabled_confirm_sound: AudioStreamWAV = null

## 焦点实际移到另一个条目时播放的声音。[br]
## 由目标条目的样式决定，不改变原焦点视图的播放器。为 null 时静音。
@export var move_sound: AudioStreamWAV = null

## 鼠标悬停造成焦点移动时是否也播放 [member move_sound]。[br]
## 默认 false，仅成功的移动意图发声，显式聚焦始终静音。
@export var play_move_sound_on_hover: bool = false
