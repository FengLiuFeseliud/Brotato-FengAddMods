extends "res://ui/menus/shop/shop_items_container.gd"

var effect_fengliu_stats_stop = Keys.generate_hash("fengliu_stats_stop")
var effect_fengliu_stats_buy_item = Keys.generate_hash("fengliu_stats_buy_item")
var effect_fengliu_temporary_stats_stop = Keys.generate_hash("fengliu_temporary_stats_stop")
var effect_fengliu_item_bought_spawn_boss = Keys.generate_hash("fengliu_item_bought_spawn_boss")
var effect_fengliu_barter_purchases = Keys.generate_hash("fengliu_barter_purchases")


# 替代材料支付方式（fengliu_resolve_substitute_payment 的返回值）
const FENGLIU_PAY_NONE = 0          # 不接管，走原版金币流程
const FENGLIU_PAY_GOLD = 1          # 已扣金币（调用方需把价格归零）
const FENGLIU_PAY_STATS = 2         # 已扣属性（调用方需把价格归零）
const FENGLIU_PAY_BY_CURRENCY = 3   # RunData.remove_currency 会扣属性（不要归零）


func set_shop_items(items_data: Array) -> void :
	items_data = fengliu_apply_shop_modifications(items_data)

	# 以物换物：重随 / 裁剪之后再对齐一次，保证被效果替换过的商品品阶仍匹配待换道具
	var shop = fengliu_get_shop_node()
	if shop != null and shop.has_method("fengliu_reroll_barter_shop_data"):
		shop.fengliu_reroll_barter_shop_data(player_index)

	.set_shop_items(items_data)

	# 以物换物：商品已由 base_shop 数据层换成待换道具同品阶，这里只刷新每格价格栏
	fengliu_refresh_barter_payments()


# 以物换物：逐格刷新待换道具与价格栏（商品品阶已在数据层对齐）
func fengliu_refresh_barter_payments() -> void :
	if RunData.get_player_effect(effect_fengliu_barter_purchases, player_index) <= 0:
		return

	for i in _shop_items.size():
		var shop_item = get_shop_item_node(i)
		if shop_item == null or shop_item.item_data == null or not shop_item.active:
			continue
		shop_item._fengliu_refresh_pay_display()


# 随机一件指定品阶的普通道具
func fengliu_pick_same_tier_item(tier: int, exclude_hashes: Array = []):
	for _i in 16:
		var candidate = ItemService.get_rand_item_of_tier(tier, player_index)
		if candidate == null:
			continue
		if candidate.get_category() != Category.ITEM or candidate.is_meca:
			continue
		if exclude_hashes.has(candidate.my_id_hash):
			continue
		return candidate
	return null


# 以物换物：商品品阶跟待换道具不一致时，换成该品阶的另一件随机道具（同一件商品只换一次）
func fengliu_align_barter_item(shop_item) -> void :
	var item = shop_item.item_data
	if item == null or item.get_category() != Category.ITEM:
		return
	if not shop_item.fengliu_is_barter_same_tier_active():
		return

	var payment = shop_item.fengliu_get_barter_item()
	if payment == null or item.tier == payment.tier:
		return

	var replacement = fengliu_pick_same_tier_item(payment.tier, [item.my_id_hash])
	if replacement == null:
		return

	replacement.set_meta("fengliu_barter_rerolled", true)
	replacement.set_meta("fengliu_barter_id", payment.my_id_hash)
	fengliu_replace_shop_entry(item, replacement)
	shop_item.set_shop_item(replacement)


# 把数据表里某件商品换成另一件（索引不变，购买时原版按新 id 正常结算）
func fengliu_replace_shop_entry(old_item, new_item) -> void :
	if old_item == null or new_item == null:
		return

	var shop = fengliu_get_shop_node()
	if shop == null:
		return

	var shop_data = shop.get("_shop_items")
	if not (shop_data is Array) or player_index >= shop_data.size():
		return

	for entry in shop_data[player_index]:
		if entry != null and entry.size() > 0 and entry[0] != null and entry[0].my_id == old_item.my_id:
			entry[0] = new_item
			return


# 向上找到 BaseShop 节点（数量裁剪需要同步它内部的 _shop_items 数据表）
func fengliu_get_shop_node() -> Node:
	var node := get_parent()
	while node != null:
		if node.has_method("get_player_shop_items"):
			return node
		node = node.get_parent()
	return null


# 商店数据统一加工：格子数量 → 预报/套装武器重随 → 缺格加价
func fengliu_apply_shop_modifications(items_data: Array) -> Array:
	# 数量裁剪
	var result: Array = ItemService.fengliu_trim_shop_item_count(items_data, player_index)
	if result.size() != items_data.size():
		fengliu_sync_shop_data(result)

	# 预报 / 套装武器重随
	ItemService.fengliu_roll_shop_rerolls(result, player_index)

	# 缺格加价
	ItemService.fengliu_apply_shop_item_count_price(result, player_index)

	return result


# 把裁剪后的数据写回 BaseShop 内部表，保证锁格 / 重随 / 购买与显示一致
func fengliu_sync_shop_data(items_data: Array) -> void :
	var shop = fengliu_get_shop_node()
	if shop == null:
		return

	var shop_data = shop.get("_shop_items")
	if shop_data is Array and player_index < shop_data.size():
		shop_data[player_index] = items_data


func on_shop_item_buy_button_pressed(shop_item) -> void :
	if shop_item == null or shop_item.item_data == null:
		return
	if _is_delay_active:
		return

	var category = shop_item.item_data.get_category()

	if category == Category.CHARACTER and RunData.fengliu_shop_character_is_enabled(player_index):
		fengliu_buy_shop_character(shop_item, shop_item.fengliu_get_barter_item())
		return


	if category == Category.WEAPON and not _can_weapon_be_bought(shop_item):
		return

	if shop_item.item_data.is_meca and shop_item.effect_choice_selected < 0:
		give_focus_to_mecha_choice(shop_item)
		return

	# 以物换物：本次购买改为消耗一件已有的随机道具，不扣金币
	var barter_item = shop_item.fengliu_get_barter_item()

	var payment: int = FENGLIU_PAY_NONE
	var original_value: int = shop_item.value

	if barter_item != null:
		shop_item.value = 0
		emit_signal("shop_item_bought", shop_item)
		shop_item.deactivate()
		update_buttons_color()
		_is_delay_active = true
		_buy_delay_timer.start()
		
	else:
		payment = fengliu_resolve_substitute_payment(shop_item)
		if payment == FENGLIU_PAY_GOLD or payment == FENGLIU_PAY_STATS:
			shop_item.value = 0
		.on_shop_item_buy_button_pressed(shop_item)

	shop_item.value = original_value

	if shop_item.active or not _is_delay_active:
		return

	if payment == FENGLIU_PAY_STATS or payment == FENGLIU_PAY_BY_CURRENCY:
		fengliu_grant_stats_buy_item()
	# 买指定道具刷精英按本次实际买到的道具判定
	fengliu_handle_item_bought_spawn_elite(shop_item)
	if barter_item != null:
		fengliu_consume_barter_item(barter_item)
	else:
		fengliu_handle_temporary_stats_stop()


func fengliu_resolve_substitute_payment(shop_item) -> int:
	var effects = RunData.get_player_effect(effect_fengliu_stats_stop, player_index)
	# 无替代材料效果：交给原版金币逻辑
	if effects.size() == 0:
		return FENGLIU_PAY_NONE

	var effect = effects[0]

	# 临时停表：remove_currency 会扣最高主属性，这里不插手
	var temp_stop_count = RunData.get_player_effect(effect_fengliu_temporary_stats_stop, player_index)
	if temp_stop_count > 0:
		return FENGLIU_PAY_BY_CURRENCY

	# alternative_coins == false：remove_currency 内部直接扣属性
	if not effect[2]:
		return FENGLIU_PAY_BY_CURRENCY

	# alternative_coins == true：金币足够则照常用金币
	if RunData.get_player_gold(player_index) >= shop_item.value:
		RunData.remove_gold(shop_item.value, player_index)
		return FENGLIU_PAY_GOLD

	# 金币不足则按汇率扣替代材料（属性）
	if RunData.get_player_currency(player_index) < shop_item.value:
		return FENGLIU_PAY_NONE

	var cost: int = int(ceil(shop_item.value / float(effect[1])))
	var current_stat: int = int(RunData.fengliu_stats_stop_amount(effect[0], player_index))

	if current_stat - cost < 0:
		return FENGLIU_PAY_NONE

	RunData.fengliu_stats_stop_remove(effect[0], cost, player_index)
	return FENGLIU_PAY_STATS


func fengliu_grant_stats_buy_item() -> void :
	for add_effect in RunData.get_player_effect(effect_fengliu_stats_buy_item, player_index):
		RunData.add_stat(add_effect[0], add_effect[1], player_index)


# 是否买得起
func fengliu_can_afford(shop_item) -> bool:
	if RunData.get_player_gold(player_index) >= shop_item.value:
		return true
	return RunData.get_player_currency(player_index) >= shop_item.value


# 买角色：金币 / 替代材料 / 以物换物（barter_item 非空时扣掉那件已有道具，不再扣货币）
func fengliu_buy_shop_character(shop_item: ShopItem, barter_item = null) -> void :
	if barter_item == null and not fengliu_can_afford(shop_item):
		emit_signal("shop_item_insufficient_currency", shop_item)
		return

	fengliu_remove_shop_entry(shop_item)

	if barter_item != null:
		shop_item.value = 0
	else:
		# 金币或替代材料任一足够即可购买（alternative_coins == true 的角色金币优先）
		var payment: int = fengliu_resolve_substitute_payment(shop_item)
		var charge_value: int = 0 if (payment == FENGLIU_PAY_GOLD or payment == FENGLIU_PAY_STATS) else shop_item.value
		RunData.remove_currency(charge_value, player_index)

	RunData.fengliu_add_pending_shop_character(shop_item.item_data, player_index)

	# 立即刷新背包，让待生效角色当场可见
	var shop = fengliu_get_shop_node()
	if shop != null and shop.has_method("_get_gear_container"):
		shop._get_gear_container(player_index).set_items_data(RunData.get_player_items(player_index))

	shop_item.deactivate()
	if barter_item != null:
		fengliu_consume_barter_item(barter_item)
	update_buttons_color()
	_is_delay_active = true
	_buy_delay_timer.start()


# 从 BaseShop 的数据表里移除本格，避免刷新后重复出现
func fengliu_remove_shop_entry(shop_item: ShopItem) -> void :
	if shop_item == null or shop_item.item_data == null:
		return

	fengliu_take_shop_entry(shop_item.item_data)


# 从数据表里按商品 id 摘出条目，返回 [索引, 条目]（找不到返回空数组）
func fengliu_take_shop_entry(item_data) -> Array:
	if item_data == null:
		return []

	var shop = fengliu_get_shop_node()
	if shop == null:
		return []

	var shop_data = shop.get("_shop_items")
	if not (shop_data is Array) or player_index >= shop_data.size():
		return []

	var entries = shop_data[player_index]
	for i in entries.size():
		var entry = entries[i]
		if entry != null and entry.size() > 0 and entry[0] != null and entry[0].my_id == item_data.my_id:
			entries.remove(i)
			return [i, entry]

	return []


# 买指定道具刷精英（原 base_shop.fengliu_add_item_bought_elite）
func fengliu_handle_item_bought_spawn_elite(shop_item: ShopItem) -> void :
	for effect in RunData.get_player_effect(effect_fengliu_item_bought_spawn_boss, player_index):
		# 只处理配置了本道具的条目
		if shop_item.item_data.my_id_hash != effect[0]:
			continue

		var chance := 0.0
		# effect[2] 为每持有该道具的额外概率
		if effect[2] == 0:
			chance = effect[1]
		else:
			chance = (effect[1] + RunData.fengliu_get_item_count(effect[0], player_index) * (effect[2] / 100.0)) / 100.0

		if not Utils.get_chance_success(chance):
			continue

		# 显示精英图标（原 base_shop.fengliu_add_icon_elite 的飘字效果）
		fengliu_add_icon_elite(shop_item)

		var rand_elite_id = ItemService.get_random_elite_id_hash_from_zone(ZoneService.current_zone.my_id)
		# 加入下一波精英
		RunData.get_player_effects(player_index)[Keys.extra_enemies_next_wave_hash].append(["res://zones/common/elite/group_elite.tres", 1, rand_elite_id])


# 显示精英图标飘字（商店节点上的 FloatingTextManagerShop）
func fengliu_add_icon_elite(shop_item) -> void :
	var shop = fengliu_get_shop_node()
	if shop == null or shop_item == null:
		return

	var floating_text_manager = shop.get("_floating_text_manager")
	if floating_text_manager == null or not floating_text_manager.has_method("display_shop_icon"):
		return

	var icon = ItemService.get_element(ItemService.icons, Keys.icon_elite_hash).icon
	var popup_pos = shop_item._steal_button.rect_global_position
	var direction: Vector2
	if RunData.is_coop_run:
		popup_pos.x -= 35
		direction = Vector2(0, - 30)
	else:
		popup_pos.x += shop_item._steal_button.rect_size.x / 2.0
		direction = Vector2(25, - 100)

	floating_text_manager.display_shop_icon(icon, popup_pos, direction)


# 临时停表：商店购买后按效果加属性并递减计数
func fengliu_handle_temporary_stats_stop() -> void :
	var temp_stop_count = RunData.get_player_effect(effect_fengliu_temporary_stats_stop, player_index)
	if temp_stop_count <= 0:
		return

	for add_effect in RunData.get_player_effect(effect_fengliu_stats_buy_item, player_index):
		RunData.add_stat(add_effect[0], add_effect[1], player_index)

	var player_effects = RunData.get_player_effects(player_index)
	player_effects[effect_fengliu_temporary_stats_stop] -= 1

	# 代付计数归零时刷新按钮显示
	if temp_stop_count - 1 <= 0:
		var shop = fengliu_get_shop_node()
		if shop != null and shop.has_method("_get_shop_items_container"):
			var items_container = shop._get_shop_items_container(player_index)
			if items_container != null:
				for child in items_container.get_children():
					if child is ShopItem and child.active and child.has_method("_fengliu_refresh_pay_display"):
						child._fengliu_refresh_pay_display()


# 以物换物：扣掉作为货币的道具、递减次数，并刷新商店显示
func fengliu_consume_barter_item(barter_item) -> void :
	if barter_item == null:
		return

	# 扣道具（会一并移除它自己提供的效果）
	RunData.remove_item(barter_item, player_index)

	# 递减剩余次数
	var count = RunData.get_player_effect(effect_fengliu_barter_purchases, player_index)
	RunData.get_player_effects(player_index)[effect_fengliu_barter_purchases] = max(0, count - 1)

	var shop = fengliu_get_shop_node()
	if shop != null and shop.has_method("_get_gear_container"):
		shop._get_gear_container(player_index).set_items_data(RunData.get_player_items(player_index))

	# 扣掉的道具可能带属性 / 生命 / 护甲等加成，重算并刷新商店侧显示（对齐原版拆卸后的刷新流程）
	if shop != null and shop.has_method("_update_stats"):
		shop._update_stats(player_index)

	# 剩余格子：每买一次都按新的道具池重挑待换道具，商品品阶跟着对齐
	fengliu_reroll_barter_payments()
	update_buttons_color()


# 以物换物：买完后未锁定格重挑待换道具（商品品阶随后对齐）
func fengliu_reroll_barter_payments() -> void :
	var locked_count = RunData.get_player_locked_shop_items(player_index).size()

	for i in _shop_items.size():
		if i < locked_count:
			continue
		var shop_item = get_shop_item_node(i)
		if shop_item == null or shop_item.item_data == null or not shop_item.active:
			continue
		shop_item.fengliu_set_barter_id(0)
		shop_item._fengliu_refresh_pay_display()
		fengliu_align_barter_item(shop_item)
