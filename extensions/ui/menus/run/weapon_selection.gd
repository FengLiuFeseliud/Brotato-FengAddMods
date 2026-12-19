extends "res://ui/menus/run/weapon_selection.gd"


func _ready() -> void:
	._ready()
	_fengliu_set_item_set_bar_requirements()


# 初始武器界面的道具套组/属性条：包含角色配置的所有复数需求
func _fengliu_set_item_set_bar_requirements() -> void:
	var required_by: = {}
	var required_by_dlc_stat: = {}
	for player_index in RunData.get_player_count():
		var character = RunData.get_player_character(player_index)
		if character == null:
			continue

		var character_name: String = tr(character.name)
		for required_item_set in ItemService.fengliu_get_required_item_sets(character):
			if not required_by.has(required_item_set):
				required_by[required_item_set] = []
			required_by[required_item_set].push_back(character_name)

		for required_dlc_stat in ItemService.fengliu_get_required_dlc_stats(character):
			if not required_by_dlc_stat.has(required_dlc_stat):
				required_by_dlc_stat[required_dlc_stat] = []
			required_by_dlc_stat[required_dlc_stat].push_back(character_name)

	_item_set_bar.set_required_item_sets(required_by, required_by_dlc_stat)


func _get_item_disabled_update(item: ItemParentData) -> UpdateData:
	var required_update = ItemService.fengliu_get_disabled_required_update(item)
	if required_update != null:
		return required_update
	return ._get_item_disabled_update(item)


func _get_item_disabled_dlc_stat(item: ItemParentData) -> String:
	return ItemService.get_disabled_required_dlc_stat(item)


func _is_element_disabled(element: InventoryElement) -> bool:
	if ._is_element_disabled(element):
		return true

	if element == null or element.is_random or element.item == null:
		return false
	if element.item.is_locked:
		return false

	return _fengliu_is_unique_selection_capped(element.item, element.player_index)


func _on_element_pressed(element: InventoryElement, inventory_player_index: int) -> void:
	if _has_player_selected[inventory_player_index]:
		return

	var picked = null

	if element.is_random:
		var available_elements: = []
		for candidate in displayed_elements[inventory_player_index]:
			if candidate.is_locked:
				continue
			if _get_item_disabled_update(candidate) != null:
				continue
			if _get_item_disabled_dlc_stat(candidate) != "":
				continue
			if _fengliu_is_unique_selection_capped(candidate, inventory_player_index):
				continue
			available_elements.push_back(candidate)
		if available_elements.empty():
			return
		picked = Utils.get_rand_element(available_elements)
	else:
		if element.is_special:
			return
		if _fengliu_is_unique_selection_capped(element.item, inventory_player_index):
			return
		picked = element.item

	_player_weapons[inventory_player_index].push_back(picked)
	_picked_elements[inventory_player_index].push_back(element)

	var required_pick_count: int = _get_required_pick_count(inventory_player_index)

	if required_pick_count > 1:
		_update_pick_count_label(element, inventory_player_index)

	_fengliu_refresh_unique_selection(inventory_player_index)

	if _player_weapons[inventory_player_index].size() >= required_pick_count:
		_set_selected_element(inventory_player_index)


func _remove_last_pick(player_index: int) -> bool:
	var removed: bool = ._remove_last_pick(player_index)
	if removed:
		_fengliu_refresh_unique_selection(player_index)
	return removed


# 每次选完/回退后，重新按当前已选数量刷新禁用状态与说明面板
func _fengliu_refresh_unique_selection(player_index: int) -> void:
	_refresh_item_set_requirements()

	if player_index < 0 or player_index >= _latest_focused_element.size():
		return
	var element = _latest_focused_element[player_index]
	if not is_instance_valid(element):
		return

	var panels: = _get_panels()
	if player_index < panels.size():
		panels[player_index].visible = element.is_random or not element.is_special
	_update_locked_panel(element, player_index)


# 达到上限时锁定面板显示独武类别说明，避免落到原版「未设置挑战」的占位文本
func _update_locked_panel(element: InventoryElement, player_index: int) -> void:
	var locked_panels: = _get_locked_panels()
	if player_index < 0 or player_index >= locked_panels.size():
		return

	if element == null or element.is_random or not _fengliu_is_unique_selection_capped(element.item, element.player_index):
		._update_locked_panel(element, player_index)
		return

	var locked_panel = locked_panels[player_index]
	locked_panel.visible = element.is_special
	if not locked_panel.visible:
		return

	locked_panel.player_color_index = player_index if RunData.is_coop_run else - 1
	locked_panel.set_description(Text.text("WEAPON_CLASS_FENGLIU_UNIQUE_DESCRIPTION"))


# 本次初始武器选择中，该玩家已选的同 weapon_id + 同品阶副本数
func _fengliu_count_picked_unique_copies(weapon, player_index: int) -> int:
	var count := 0
	if player_index < 0 or player_index >= _player_weapons.size():
		return count

	for picked in _player_weapons[player_index]:
		if picked == null or not (picked is WeaponData):
			continue
		if picked.weapon_id == weapon.weapon_id and picked.tier == weapon.tier:
			count += 1

	return count


# 独武是否已达到本次可选的持有上限
func _fengliu_is_unique_selection_capped(item, player_index: int) -> bool:
	if item == null or not (item is WeaponData):
		return false
	if not ItemService.fengliu_is_unique_weapon(item):
		return false

	var max_copies: int = ItemService.fengliu_get_unique_weapon_max_copies(player_index)
	if max_copies <= 0:
		return false

	return _fengliu_count_picked_unique_copies(item, player_index) >= max_copies
