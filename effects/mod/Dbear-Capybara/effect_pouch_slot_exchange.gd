class_name PouchSlotExchangeEffect
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：解锁储物戒灵石兑换
#   拥有本效果时，储物戒页面才显示「灵石数 + 灵石图标」兑换按钮。
#   value 为基础价格；每购买一次，下一次价格再增加一个 value。
#   即已购买 n 次时，下一次需要 value * (n + 1) 灵石。
#   运行时 custom_key：fengliu_pouch_slot_exchange
# ------------------------------------------------------------
# key 不参与逻辑。
# ============================================================


static func get_id() -> String:
	return "fengliu_pouch_slot_exchange"


func apply(player_index: int) -> void:
	RunData.get_player_effect(custom_key_hash, player_index).push_back([key_hash, value])


func unapply(player_index: int) -> void:
	RunData.get_player_effects(player_index)[custom_key_hash].erase([key_hash, value])
