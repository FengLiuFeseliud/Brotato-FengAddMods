extends "res://ui/menus/shop/stat_container.gd"


const FENGLIU_FANATIC_KEY = "STAT_FENGLIU_FANATIC"
const FENGLIU_FANATIC_BAR_MAX = 100.0
const FENGLIU_FANATIC_BAR_COLOR = Color( "ffd700" )

var _fengliu_fanatic_bar_style: StyleBoxFlat = null


# 属性行刷新后，为狂热补一条 0~100 的进度条
func update_player_stat(player_index: int) -> void:
	.update_player_stat(player_index)
	if key == FENGLIU_FANATIC_KEY:
		_fengliu_update_fanatic_bar(player_index)


# 复用进化的双条容器，只保留右侧条并拉伸为整行
func _fengliu_update_fanatic_bar(player_index: int) -> void:
	if not is_instance_valid(_bar_right) or not is_instance_valid(_bar_left):
		return

	# 左条与中间刻度只服务进化，这里隐藏
	_bar_left.visible = false
	var notch := get_node_or_null("VBoxContainer/dual_container/vbox_container/TextureRect")
	if notch != null:
		notch.visible = false

	# 数值限制在 0~100，避免越界
	var fanatic_value: float = clamp( float( Utils.get_stat( key_hash, player_index ) ), 0.0, FENGLIU_FANATIC_BAR_MAX )
	_dual_container.visible = true
	_bar_right.max_value = FENGLIU_FANATIC_BAR_MAX
	_bar_right.value = fanatic_value
	_bar_right.modulate = Color.white

	# 进度条颜色沿用属性颜色，未配置时用金色
	if _fengliu_fanatic_bar_style == null:
		_fengliu_fanatic_bar_style = StyleBoxFlat.new()
		_bar_right.add_stylebox_override("fg", _fengliu_fanatic_bar_style)
	var bar_color: Color = color_override if color_override != Color.black else FENGLIU_FANATIC_BAR_COLOR
	_fengliu_fanatic_bar_style.bg_color = bar_color
