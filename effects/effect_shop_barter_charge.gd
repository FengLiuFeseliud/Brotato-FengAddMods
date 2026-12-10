class_name ShopBarterCharge
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：进店补给以物换物（按持有道具数量）
#   每次进入商店时，每拥有 value 件道具，获得 1 次以物换物的购买次数。
#   运行时 custom_key：fengliu_shop_barter_charge
# ------------------------------------------------------------
# 效果值：
#   value  每多少件已有道具换 1 次以物换物
# ============================================================


static func get_id() -> String:
	return "fengliu_shop_barter_charge"


func fengliu_get_effect_init_value():
	return []


func apply(player_index: int) -> void:
	# 每个来源各记一项，进店结算时逐项按自己的 value 计算
	RunData.get_player_effect(custom_key_hash, player_index).push_back([value])


func unapply(player_index: int) -> void:
	RunData.get_player_effect(custom_key_hash, player_index).erase([value])


func get_args(player_index: int) -> Array:
	# 返回数组按顺序填充描述文本 {0}~{1} 占位符：
	#   [0] = 每多少件道具换 1 次
	#   [1] = 当前累计的以物换物次数
	var count = RunData.get_player_effect(Keys.generate_hash("fengliu_barter_purchases"), player_index)

	return [
		"[color=lime]%s[/color]" % value,
		str(count)
	]
