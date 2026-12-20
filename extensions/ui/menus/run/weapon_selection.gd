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
	if ItemService.fengliu_get_missing_required_item_set(element.item) != "":
		return true

	return _fengliu_is_unique_selection_capped(element.item, element.player_index)


# 随机分支先排除缺失套组与达到上限的独武，再交给父类，保留其他 mod 对 _on_element_pressed 的扩展链
func _on_element_pressed(element: InventoryElement, inventory_player_index: int) -> void:
	var picked_count_before: int = _fengliu_get_picked_weapon_count(inventory_player_index)

	if not element.is_random:
		if element.item != null and _fengliu_is_unique_selection_capped(element.item, inventory_player_index):
			return
		._on_element_pressed(element, inventory_player_index)
	else:
		var original_elements = displayed_elements[inventory_player_index]
		var filtered_elements: = []
		var has_available_element := false
		for candidate in original_elements:
			if ItemService.fengliu_get_missing_required_item_set(candidate) != "":
				continue
			if _fengliu_is_unique_selection_capped(candidate, inventory_player_index):
				continue
			filtered_elements.push_back(candidate)
			if candidate.is_locked:
				continue
			if _get_item_disabled_update(candidate) != null:
				continue
			if _get_item_disabled_dlc_stat(candidate) != "":
				continue
			has_available_element = true

		if not has_available_element:
			return

		if filtered_elements.size() == original_elements.size():
			._on_element_pressed(element, inventory_player_index)
		else:
			displayed_elements[inventory_player_index] = filtered_elements
			._on_element_pressed(element, inventory_player_index)
			displayed_elements[inventory_player_index] = original_elements

	if _fengliu_get_picked_weapon_count(inventory_player_index) > picked_count_before:
		_fengliu_refresh_unique_selection(inventory_player_index)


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

	if element != null and not element.is_random and element.item != null and not element.item.is_locked:
		var missing_required_item_set: String = ItemService.fengliu_get_missing_required_item_set(element.item)
		if missing_required_item_set != "" and _get_element_disabled_update(element) == null:
			var missing_locked_panel = locked_panels[player_index]
			missing_locked_panel.visible = element.is_special
			if missing_locked_panel.visible:
				missing_locked_panel.player_color_index = player_index if RunData.is_coop_run else - 1
				missing_locked_panel.set_description(ItemService.fengliu_get_missing_required_item_set_text(element.item, missing_required_item_set))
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


# 当前玩家本次初始武器选择已选的武器数量
func _fengliu_get_picked_weapon_count(player_index: int) -> int:
	if player_index < 0 or player_index >= _player_weapons.size():
		return 0
	return _player_weapons[player_index].size()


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
