extends Control


# 狂热值小条：贴着经验条下方（黑条底边），只显示进度不显示数值

const BAR_HEIGHT: = 7.0
# 左右各内缩，避开经验条的圆角边框
const BAR_SIDE_INSET: = 6.0
# 向上压住经验条底边，消除接缝留白
const BAR_OVERLAP: = 2.0
const BAR_BG_COLOR: = Color(0, 0, 0, 0.55)
const BAR_FILL_COLOR: = Color("ffd700")


var _fanatic_hash: int = 0
var _bars: Dictionary = {}


# 注入狂热属性哈希
func setup(fanatic_hash: int) -> void:
	_fanatic_hash = fanatic_hash


# 按玩家 UI 列表刷新每条小条
func refresh(player_ui_list: Array) -> void:
	for idx in player_ui_list.size():
		var player_ui = player_ui_list[idx]
		if player_ui == null or not is_instance_valid(player_ui):
			_hide_bar(idx)
			continue

		var xp_bar = player_ui.xp_bar
		if xp_bar == null or not is_instance_valid(xp_bar) or not xp_bar.visible:
			_hide_bar(idx)
			continue

		var xp_size: Vector2 = xp_bar.rect_size
		if xp_size.x <= 0.0 or xp_size.y <= 0.0:
			_hide_bar(idx)
			continue

		var bar: ProgressBar = _bars.get(idx)
		if bar == null:
			bar = _create_bar()
			_bars[idx] = bar

		bar.rect_size = Vector2(
			max(0.0, xp_size.x - BAR_SIDE_INSET * 2.0),
			BAR_HEIGHT
		)
		# 贴着经验条底边（黑条），略向上压住边框消除接缝
		bar.rect_global_position = xp_bar.rect_global_position + Vector2(
			BAR_SIDE_INSET,
			xp_size.y - BAR_OVERLAP
		)
		bar.value = clamp(
			float(Utils.get_stat(_fanatic_hash, idx)),
			0.0,
			100.0
		)
		_set_fill_color(bar)
		bar.show()


# 创建一条不带文字的小进度条
func _create_bar() -> ProgressBar:
	var bar: = ProgressBar.new()
	bar.name = "FengliuFanaticBar"
	bar.max_value = 100.0
	bar.step = 1.0
	bar.percent_visible = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background: = StyleBoxFlat.new()
	background.bg_color = BAR_BG_COLOR
	bar.add_stylebox_override("bg", background)

	var fill: = StyleBoxFlat.new()
	fill.bg_color = BAR_FILL_COLOR
	bar.add_stylebox_override("fg", fill)

	add_child(bar)
	return bar


# 填充色跟随狂热属性颜色，未配置时用金色
func _set_fill_color(bar: ProgressBar) -> void:
	var stat = ItemService.get_stat(_fanatic_hash)
	var color: Color = BAR_FILL_COLOR
	if stat != null and stat.color_override != Color.black:
		color = stat.color_override

	var fill = bar.get_stylebox("fg")
	if fill is StyleBoxFlat and fill.bg_color != color:
		fill.bg_color = color


func _hide_bar(player_index: int) -> void:
	var bar = _bars.get(player_index)
	if bar != null and is_instance_valid(bar):
		bar.hide()


func _exit_tree() -> void:
	for player_index in _bars.keys():
		var bar = _bars[player_index]
		if bar != null and is_instance_valid(bar):
			bar.queue_free()
	_bars.clear()
