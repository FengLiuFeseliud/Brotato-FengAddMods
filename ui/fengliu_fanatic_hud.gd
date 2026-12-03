extends Control


# 狂热值小条：沿用经验条的三张贴图，边框用图片区域裁切拼四条，黑框始终 1:1 的 5px

const BAR_HEIGHT: = 23.0
# 黑框外沿与经验条外沿对齐
const BAR_SIDE_INSET: = 0.0
# 顶部压住经验条底框的重叠量，含 2px 透明边，只让两条黑框并成一条
const BAR_OVERLAP: = 8.0
# 贴图最外保留区：2px 透明边 + 5px 黑框 + 1px 抗锯齿
const BAR_PATCH: = 8
const BAR_FILL_COLOR: = Color("ffd700")


var _fanatic_hash: int = 0
var _bars: Dictionary = {}


# 根节点铺满屏幕，必须忽略鼠标，避免挡住升级界面等下层 UI
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# 注入狂热属性哈希
func setup(fanatic_hash: int) -> void:
	_fanatic_hash = fanatic_hash


# 狂热开关开启 = fengliu 更新没被关掉，且狂热子开关没被关掉
func _is_fanatic_enabled() -> bool:
	return ProgressData != null \
		and ProgressData.has_item_set("fengliu") \
		and ProgressData.is_dlc_stat_selected("fengliu_fanatic")


# 按玩家 UI 列表刷新每条小条
func refresh(player_ui_list: Array) -> void:
	# 开关关闭时整条隐藏：属性被清成 0 后不该还留一条空条
	if not _is_fanatic_enabled():
		_hide_all_bars()
		return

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

		var bar: Control = _bars.get(idx)
		if bar == null or not is_instance_valid(bar):
			bar = _create_bar(xp_bar)
			_bars[idx] = bar

		var bar_width: float = max(0.0, xp_size.x - BAR_SIDE_INSET * 2.0)
		bar.rect_size = Vector2(bar_width, BAR_HEIGHT)
		# 顶边压住经验条底框，消除接缝
		bar.rect_global_position = xp_bar.rect_global_position + Vector2(
			BAR_SIDE_INSET,
			xp_size.y - BAR_OVERLAP
		)

		_layout_bar(bar, bar_width, BAR_HEIGHT)
		var ratio: float = clamp(
			float(Utils.get_stat(_fanatic_hash, idx)),
			0.0,
			100.0
		) / 100.0
		_set_fill_width(bar, bar_width, ratio)
		bar.show()


# 用经验条的三张贴图生成：底、填充、四条边框
func _create_bar(xp_bar: TextureProgress) -> Control:
	var bar: = Control.new()
	bar.name = "FengliuFanaticBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg: = TextureRect.new()
	bg.name = "Bg"
	bg.texture = xp_bar.texture_under
	bg.expand = true
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(bg)

	var fill: = TextureRect.new()
	fill.name = "Fill"
	# 裁剪掉填充贴图四周的透明边（实测不透明区 x=5..314、y=4..43），否则 100% 时左右会各留约 5px 空白
	var fill_atlas: = AtlasTexture.new()
	fill_atlas.atlas = xp_bar.texture_progress
	fill_atlas.region = Rect2(5, 4, 310, 40)
	fill.texture = fill_atlas
	fill.expand = true
	fill.stretch_mode = TextureRect.STRETCH_SCALE
	fill.modulate = BAR_FILL_COLOR
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(fill)

	_add_frame_part(bar, "FrameTop", xp_bar.texture_over, Rect2(0, 0, 320, BAR_PATCH))
	_add_frame_part(bar, "FrameBottom", xp_bar.texture_over, Rect2(0, 48 - BAR_PATCH, 320, BAR_PATCH))
	_add_frame_part(bar, "FrameLeft", xp_bar.texture_over, Rect2(0, BAR_PATCH, BAR_PATCH, 48 - BAR_PATCH * 2))
	_add_frame_part(bar, "FrameRight", xp_bar.texture_over, Rect2(320 - BAR_PATCH, BAR_PATCH, BAR_PATCH, 48 - BAR_PATCH * 2))

	add_child(bar)
	return bar


func _add_frame_part(bar: Control, part_name: String, texture: Texture, region: Rect2) -> void:
	var atlas: = AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = region

	var part: = TextureRect.new()
	part.name = part_name
	part.texture = atlas
	part.expand = true
	part.stretch_mode = TextureRect.STRETCH_SCALE
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(part)


# 边框四条贴边铺，中间留给填充
func _layout_bar(bar: Control, width: float, height: float) -> void:
	var bg: TextureRect = bar.get_node("Bg")
	bg.rect_position = Vector2.ZERO
	bg.rect_size = Vector2(width, height)

	var top: TextureRect = bar.get_node("FrameTop")
	top.rect_position = Vector2.ZERO
	top.rect_size = Vector2(width, BAR_PATCH)

	var bottom: TextureRect = bar.get_node("FrameBottom")
	bottom.rect_position = Vector2(0, height - BAR_PATCH)
	bottom.rect_size = Vector2(width, BAR_PATCH)

	var left: TextureRect = bar.get_node("FrameLeft")
	left.rect_position = Vector2(0, BAR_PATCH)
	left.rect_size = Vector2(BAR_PATCH, max(0.0, height - BAR_PATCH * 2.0))

	var right: TextureRect = bar.get_node("FrameRight")
	right.rect_position = Vector2(width - BAR_PATCH, BAR_PATCH)
	right.rect_size = Vector2(BAR_PATCH, max(0.0, height - BAR_PATCH * 2.0))


func _set_fill_width(bar: Control, width: float, ratio: float) -> void:
	var fill: TextureRect = bar.get_node("Fill")
	fill.rect_position = Vector2(BAR_PATCH, BAR_PATCH)
	fill.rect_size = Vector2(
		max(0.0, (width - BAR_PATCH * 2.0) * ratio),
		max(1.0, BAR_HEIGHT - BAR_PATCH * 2.0)
	)


func _hide_bar(player_index: int) -> void:
	var bar = _bars.get(player_index)
	if bar != null and is_instance_valid(bar):
		bar.hide()


func _hide_all_bars() -> void:
	for player_index in _bars.keys():
		var bar = _bars[player_index]
		if bar != null and is_instance_valid(bar):
			bar.hide()


func _exit_tree() -> void:
	for player_index in _bars.keys():
		var bar = _bars[player_index]
		if bar != null and is_instance_valid(bar):
			bar.queue_free()
	_bars.clear()
