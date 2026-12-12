extends "res://mods-unpacked/FengLiu-FengAddMods/weapons/melee/melee_weapon.gd"


# ============================================================
# 刀叉
#   - 命中时由效果（effect_weapon_hit_weaken_clip）按剩余血量百分比削弱敌人全属性并裁切贴图
#   - 每次攻击结束轮换一套材质外观（共 2 套）
#   - 挥/刺交替由原版 alternate_attack_type 处理，这里不介入
# ============================================================

const MATERIAL_SCENES := [
	"res://mods-unpacked/FengLiu-FengAddMods/content_data/weapons/melee/knife_fork/materials/m1/knife_fork_m1.tscn",
	"res://mods-unpacked/FengLiu-FengAddMods/content_data/weapons/melee/knife_fork/materials/m2/knife_fork_m2.tscn",
]

var _material_index := 0
var _was_shooting := false
var _material_scenes := []


func _ready() -> void :
	._ready()
	_fengliu_cache_materials()
	_fengliu_apply_material(_material_index)


func set_shooting(value: bool) -> void :
	.set_shooting(value)

	if _was_shooting and not value:
		call_deferred("_fengliu_rotate_material")

	_was_shooting = value


func _fengliu_rotate_material() -> void :
	if MATERIAL_SCENES.empty():
		return

	_material_index = (_material_index + 1) % MATERIAL_SCENES.size()
	_fengliu_apply_material(_material_index)


func _fengliu_cache_materials() -> void :
	_material_scenes.clear()

	for path in MATERIAL_SCENES:
		if not ResourceLoader.exists(path):
			continue

		_material_scenes.append(load(path))


func _fengliu_apply_material(index: int) -> void :
	if index < 0 or index >= _material_scenes.size():
		return

	var material_instance = _material_scenes[index].instance()
	if material_instance == null:
		return

	var material_sprite = material_instance.get_node_or_null("Sprite")
	var weapon_sprite = get_node_or_null("Sprite")

	if material_sprite == null or weapon_sprite == null:
		material_instance.free()
		return

	weapon_sprite.texture = material_sprite.texture
	weapon_sprite.offset = material_sprite.offset
	weapon_sprite.scale = material_sprite.scale
	material_instance.free()
