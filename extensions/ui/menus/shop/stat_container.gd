extends "res://ui/menus/shop/stat_container.gd"


const FENGLIU_FANATIC_KEY = "STAT_FENGLIU_FANATIC"
const FENGLIU_FANATIC_BAR_MAX = 100.0
const FENGLIU_FANATIC_BAR_COLOR = Color( "ffd700" )

var _fengliu_fanatic_player_index: int = 0


# 只有狂热行显示进化条容器里的单条：隐藏左条与刻度，右条铺满
func update_player_stat(player_index: int) -> void :
	_fengliu_fanatic_player_index = player_index
	.update_player_stat(player_index)
	if key == FENGLIU_FANATIC_KEY:
		call_deferred("_fengliu_fanatic_apply_bar")


func _fengliu_fanatic_apply_bar() -> void :
	if not is_inside_tree():
		return
	if key != FENGLIU_FANATIC_KEY:
		return
	if not is_instance_valid(_dual_container) or not is_instance_valid(_bar_left) or not is_instance_valid(_bar_right):
		return
	if _fengliu_fanatic_player_index < 0 or _fengliu_fanatic_player_index >= RunData.players_data.size():
		return

	var value: float = clamp( float( Utils.get_stat( key_hash, _fengliu_fanatic_player_index ) ), 0.0, FENGLIU_FANATIC_BAR_MAX )

	_dual_container.visible = true
	_bar_left.visible = false
	var notch = get_node_or_null("VBoxContainer/dual_container/vbox_container/TextureRect")
	if notch != null:
		notch.visible = false
	_bar_right.max_value = FENGLIU_FANATIC_BAR_MAX
	_bar_right.value = value
	_bar_right.modulate = color_override if color_override != Color.black else FENGLIU_FANATIC_BAR_COLOR
