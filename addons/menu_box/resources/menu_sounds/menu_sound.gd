@tool
class_name MenuSound
extends Resource


##
## 菜单操作提示音资源。
##
## 三个槽位分别保存确认、取消和禁用确认的 WAV。[br]
## 由 [MenuEntryStyle] 持有，展示器在确认意图实际生效后交给对应条目视图播放。
##


@export_group("Feedback Sounds")
## 确认操作被接受时播放的声音。[br]
## 为 null 时静音。
@export var confirm_sound: AudioStreamWAV = null

## 取消操作被菜单接受时播放的声音。[br]
## 为 null 时静音。
@export var cancel_sound: AudioStreamWAV = null

## 对禁用条目确认或激活被拒绝时播放的声音。[br]
## 为 null 时静音。
@export var disabled_confirm_sound: AudioStreamWAV = null
