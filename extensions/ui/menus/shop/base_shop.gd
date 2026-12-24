extends "res://ui/menus/shop/base_shop.gd"


var effect_fengliu_shop_barter_charge = Keys.generate_hash("fengliu_shop_barter_charge")
var effect_fengliu_barter_purchases = Keys.generate_hash("fengliu_barter_purchases")
var effect_fengliu_barter_same_tier = Keys.generate_hash("fengliu_barter_same_tier")


func fill_shop_items(player_locked_items: Array, player_index: int, just_entered_shop: bool = false) -> void :
	.fill_shop_items(player_locked_items, player_index, just_entered_shop)

	# 每波进店按道具数发以物换物次数
	if just_entered_shop:
		fengliu_apply_shop_barter_charge(player_index)

	# 数据层换商品：进店与刷新（重随）都按待换道具品阶对齐；卡片随后由 set_shop_items 重建
	fengliu_reroll_barter_shop_data(player_index)


# 进店以物换物：每 effect[0] 件道具换 1 次以物换物
func fengliu_apply_shop_barter_charge(p_player_index: int) -> void :
	var effects = RunData.get_player_effect(effect_fengliu_shop_barter_charge, p_player_index)
	if effects.size() == 0:
		return

	var item_count = 0
	for owned_item in RunData.get_player_items(p_player_index):
		if owned_item.get_category() != Category.CHARACTER:
			item_count += 1

	for effect in effects:
		if effect[0] <= 0:
			continue

		var charges = int(item_count / effect[0])
		if charges <= 0:
			continue

		var count = RunData.get_player_effect(effect_fengliu_barter_purchases, p_player_index)
		RunData.get_player_effects(p_player_index)[effect_fengliu_barter_purchases] = count + charges


# 以物换物：本波商店道具换成“与待换道具同品阶”的随机道具（锁定格同样替换并同步锁定记录）
func fengliu_reroll_barter_shop_data(p_player_index: int) -> void :
	if RunData.get_player_effect(effect_fengliu_barter_purchases, p_player_index) <= 0:
		return
		
	if RunData.get_player_effect(effect_fengliu_barter_same_tier, p_player_index).size() == 0:
		return

	var payments = RunData.fengliu_get_barter_candidates(p_player_index)
	if payments.empty():
		return

	var shop_data = get("_shop_items")
	if not (shop_data is Array) or p_player_index >= shop_data.size():
		return

	var entries = shop_data[p_player_index]
	var locked_items = RunData.get_player_locked_shop_items(p_player_index)

	for entry in entries:
		if entry == null or entry.empty() or entry[0] == null:
			continue
		if entry[0].get_category() != Category.ITEM:
			continue
		# 已随锁定带过来的商品只换一次，之后保持
		if entry[0].has_meta("fengliu_barter_rerolled"):
			continue

		var payment = Utils.get_rand_element(payments)
		var replacement = ItemService.get_rand_item_of_tier(payment.tier, p_player_index)
		if replacement == null or replacement.my_id_hash == entry[0].my_id_hash:
			continue

		replacement.set_meta("fengliu_barter_rerolled", true)
		replacement.set_meta("fengliu_barter_id", payment.my_id_hash)
		# 锁定格也换：同步更新 RunData 的锁定记录（get_player_locked_shop_items 为浅拷贝，内层数组共享）
		for locked_item in locked_items:
			if locked_item[0] != null and locked_item[0].my_id_hash == entry[0].my_id_hash:
				locked_item[0] = replacement
				break
		entry[0] = replacement
