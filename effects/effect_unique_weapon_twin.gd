class_name UniqueWeaponTwinEffect
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：双生（独特武器同家族同品阶持有上限 = value）
#   原版独武规则：同家族同品阶只允许一把，再购买强制合成。
#   本效果把上限直接改成 value
# ------------------------------------------------------------
# 效果值：
#   value   同家族同品阶的持有上限
# ============================================================


static func get_id() -> String:
	return "fengliu_unique_weapon_twin"


func apply(player_index: int) -> void:
	if custom_key_hash == Keys.empty_hash:
		_generate_hashes()

	RunData.get_player_effect(custom_key_hash, player_index).push_back([key_hash, value])


func unapply(player_index: int) -> void:
	if custom_key_hash == Keys.empty_hash:
		_generate_hashes()

	RunData.get_player_effect(custom_key_hash, player_index).erase([key_hash, value])


func get_args(_player_index: int) -> Array:
	var cap: int = value
	if cap < 1:
		cap = 1
	return [str(cap)]
