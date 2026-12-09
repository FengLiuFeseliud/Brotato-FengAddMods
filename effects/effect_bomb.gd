class_name BombExplosionEffect
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：炸弹（数量 + 爆炸）
#   一件道具同时负责两件事：
#   - 数量：key = "fengliu_bomb" 的 int 槽，按 StorageMethod.SUM 累加，
#     UI 上按护甲/护盾（hit protection）的方式显示剩余枚数；
#   - 爆炸：本效果在 .tres 里通过 resource 字段传入一个爆炸资源
#     （ItemExplodingEffect，含 stats / explosion_scene / scale），apply 时
#     把它放进 "fengliu_bomb_explosion" 槽，受伤消耗时仍走原版
#     RunData.handle_explode_effect，伤害/暴击/燃烧/追踪口径与爆炸道具一致。
# ------------------------------------------------------------
# 效果值：
#   value        每件道具提供的炸弹数
#   explosion    爆炸资源（.tres，ItemExplodingEffect）
# ============================================================


export (Resource) var explosion


static func get_id() -> String:
	return "fengliu_bomb"


# 数量槽是数值，初始值 0（而不是数组）
func fengliu_get_effect_init_value():
	return 0


# 数值型效果被异变复制后，新道具会再给一串炸弹，允许复制
func fengliu_can_be_copied_by_mutation() -> bool:
	return true


func apply(player_index: int) -> void:
	var effects = RunData.get_player_effects(player_index)

	# 数量：直接累加进 int 槽（槽可能还没建，先补 0）
	if not effects.has(key_hash):
		effects[key_hash] = 0
	effects[key_hash] += int(value)

	# 爆炸：把传入的爆炸资源放进实例数组槽，供 handle_explode_effect 读取
	if explosion != null:
		var explosion_key: int = explosion.key_hash
		if not effects.has(explosion_key):
			effects[explosion_key] = []
			
		effects[explosion_key].push_back(explosion)


func unapply(player_index: int) -> void:
	var effects = RunData.get_player_effects(player_index)

	if effects.has(key_hash):
		effects[key_hash] = int(max(0, effects[key_hash] - int(value)))

	if explosion != null:
		var explosion_key: int = explosion.key_hash
		if effects.has(explosion_key) and effects[explosion_key] is Array:
			effects[explosion_key].erase(explosion)


func get_args(player_index: int) -> Array:
	var result: Array = ["[color=lime]%s[/color]" % str(value)]
	var damage_text = ""
	var scaling_text = ""

	if explosion != null and explosion.has_method("get_args"):
		var explosion_args: Array = explosion.get_args(player_index)
		if explosion_args.size() >= 3:
			damage_text = str(explosion_args[1])
			scaling_text = str(explosion_args[2])

	result.push_back(damage_text)
	result.push_back(scaling_text)
	# 第三行：灰色按键说明（单独一条翻译，方便改键位文案）
	result.push_back("[color=#9a9a9a]" + Text.text("EFFECT_BOMB_HINT") + "[/color]")
	return result
