class_name BarterPurchases
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_null_effect.gd"


# ============================================================
# 效果：以物换物（用已有道具代替材料付款）
#   使后续 value 次道具购买改为消耗 1 件已有的随机道具，不消耗材料。
#   商店价格显示换成那件将被消耗的道具图标。
#   运行时 custom_key：fengliu_barter_purchases
# ------------------------------------------------------------
# 效果值：
#   value  新增的以物换物购买次数（可叠加）
# ============================================================


static func get_id() -> String:
	return "fengliu_barter_purchases"


func fengliu_get_effect_init_value():
	return 0


func apply(player_index: int) -> void:
	var count = RunData.get_player_effect(custom_key_hash, player_index)
	count += value
	# 写回累计后的次数，供商店购买流程读取
	RunData.get_player_effects(player_index)[custom_key_hash] = count


func unapply(player_index: int) -> void:
	# 移除效果来源时按本次提供的次数扣减（避免道具被卖掉后次数还在）
	var count = RunData.get_player_effect(custom_key_hash, player_index)
	if count <= 0:
		return

	RunData.get_player_effects(player_index)[custom_key_hash] = max(0, count - value)


func get_args(player_index: int) -> Array:
	# 返回数组按顺序填充描述文本 {0}~{1} 占位符：
	#   [0] = 本次新增的以物换物次数
	#   [1] = 当前累计以物换物次数
	var count = RunData.get_player_effect(custom_key_hash, player_index)

	return [
		"[color=lime]%s[/color]" % value,
		str(count)
	]
