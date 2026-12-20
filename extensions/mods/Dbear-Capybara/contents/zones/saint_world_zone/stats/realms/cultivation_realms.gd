extends "res://mods-unpacked/Dbear-Capybara/contents/zones/saint_world_zone/stats/realms/cultivation_realms.gd"


# ============================================================
# 兼容扩展：最高境界提升时按效果增加属性
#   原版 record() 只负责把最高境界写进存档，没有可挂载的突破事件钩子。
#   此处覆写 record()，在最高境界提升后，若玩家持有对应 FengLiu 效果，
#   按效果里的 key（增加的属性）与 value（每次突破增加量）、
#   结合本次提升的境界数量增加对应属性。
# ------------------------------------------------------------
# 由 FengLiu-FengAddMods 随兼容扩展自动安装。
# ============================================================


const FENGLIU_REALM_BREAKTHROUGH_EFFECT_KEY = "fengliu_realm_breakthrough_stat_gain"
const FENGLIU_HIGHEST_KEY = "capybara_realm_highest"


static func record(player: int) -> int:
	var highest_key: int = Keys.generate_hash(FENGLIU_HIGHEST_KEY)
	var previous: int = 0
	if player >= 0 and player < RunData.get_player_count():
		var data: Dictionary = RunData.tracked_item_effects[player]
		previous = int(max(0, data.get(highest_key, 0)))
	var current: int = int(.record(player))
	var gained: int = int(current - previous)
	if gained > 0:
		_fengliu_apply_breakthrough_stat_gain(player, gained)
	return current


static func _fengliu_apply_breakthrough_stat_gain(player: int, gained: int) -> void:
	if player < 0 or player >= RunData.get_player_count():
		return
	var effect_key: int = Keys.generate_hash(FENGLIU_REALM_BREAKTHROUGH_EFFECT_KEY)
	var effect_items: Array = RunData.get_player_effect(effect_key, player)
	for effect_item in effect_items:
		if not (effect_item is Array) or effect_item.size() < 2:
			continue
		var stat_hash: int = int(effect_item[0])
		var amount: int = int(effect_item[1]) * gained
		if amount == 0:
			continue
		RunData.add_stat(stat_hash, amount, player)
