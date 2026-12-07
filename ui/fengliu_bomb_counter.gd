extends HBoxContainer


# ============================================================
# 玩家 HUD 上的炸弹计数（复制自原版 ui_hit_protection.tscn 的结构）
#   显示当前剩余炸弹数，0 枚时隐藏；图标换成炸弹图标。
# ============================================================


const BOMB_ICON_PATH = "res://mods-unpacked/FengLiu-FengAddMods/ui/bomb_ui.png"


var player_index: int = 0

var _label: Label = null


func _ready() -> void:
	_label = get_node_or_null("HitProtectionLabel") as Label
	var icon := get_node_or_null("Icon") as TextureRect
	if icon != null:
		# 按水熊虫（hit protection）图标的 64x64 显示尺寸等比显示
		icon.expand = true
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.rect_min_size = Vector2(64, 64)
		icon.texture = _fengliu_load_icon()
	if _label != null:
		_label.text = "0"
	visible = false


# 读取炸弹图标：优先走资源的 import 映射，失败时直接解码 png 原始字节。
# （debug 运行下新增的 png 有时还没被编辑器导入，load() 会拿到 null）
func _fengliu_load_icon() -> Texture:
	var texture: Texture = load(BOMB_ICON_PATH)
	if texture != null:
		return texture
	var file := File.new()
	if file.open(BOMB_ICON_PATH, File.READ) != OK:
		push_warning("FengAddMods: 无法打开炸弹图标 " + BOMB_ICON_PATH)
		return null
	var bytes := file.get_buffer(file.get_len())
	file.close()
	var image := Image.new()
	if image.load_png_from_buffer(bytes) != OK:
		push_warning("FengAddMods: 无法解码炸弹图标 " + BOMB_ICON_PATH)
		return null
	var image_texture := ImageTexture.new()
	image_texture.create_from_image(image)
	return image_texture


func _process(_delta: float) -> void:
	var main = Utils.get_scene_node()
	if main == null:
		return
	var players: Array = main.get("_players")
	if players == null or player_index >= players.size():
		visible = false
		return
	var player = players[player_index]
	if player == null or not is_instance_valid(player) or not player.has_method("fengliu_get_bomb_count"):
		visible = false
		return
	var count: int = player.fengliu_get_bomb_count()
	var is_dead: bool = player.get("dead") == true
	visible = count > 0 and not is_dead
	if _label != null:
		_label.text = str(count)
