extends "res://ui/menus/pages/menu_codex.gd"


var _fengliu_visible_item_count: int = 0
var _fengliu_visible_item_unlocked: int = 0
var _fengliu_visible_weapon_count: int = 0
var _fengliu_visible_weapon_unlocked: int = 0


# 基类建完列表后再做一次过滤，避免复制原版列表构建逻辑
func _pop():
	._pop()
	_fengliu_hide_unavailable_items()


# 跳过 hide_in_codex、找不到 required_item_sets 对应套组数据或需求 DLC 不可用的内容
func _fengliu_hide_unavailable_items() -> void:
	_fengliu_filter_inventory(inventory_items, true)
	_fengliu_filter_inventory(inventory_weapons, false)


func _fengliu_filter_inventory(inventory: Inventory, is_items: bool) -> void:
	var visible_elements: = []
	for child in inventory.get_children():
		var item = child.item
		if item != null and not ItemService.fengliu_is_hidden_from_codex_and_item_sets(item):
			visible_elements.append(item)

	var unlocked_count: int = 0
	for item in visible_elements:
		if ProgressData.items_bought.has(item.my_id_hash):
			unlocked_count += 1

	if is_items:
		_fengliu_visible_item_count = visible_elements.size()
		_fengliu_visible_item_unlocked = unlocked_count
	else:
		_fengliu_visible_weapon_count = visible_elements.size()
		_fengliu_visible_weapon_unlocked = unlocked_count

	# 没有需要隐藏的内容时不重建，保持基类结果
	if visible_elements.size() == inventory.get_child_count():
		return

	inventory.set_elements(visible_elements)
	if inventory.get_child_count() > 0:
		inventory.on_element_focused(inventory.get_child(0))


# 基类分子统计含隐藏项，这里只统计可见项，避免百分比溢出或提前到 100%
func _on_but_tab_items_pressed():
	if inventory_items.get_child_count() > 0:
		._on_but_tab_items_pressed()

	if _fengliu_visible_item_count <= 0:
		_update_progress_bar(0.0)
		return
	_update_progress_bar(float(_fengliu_visible_item_unlocked) / float(_fengliu_visible_item_count))


func _on_but_tab_weapons_pressed():
	if inventory_weapons.get_child_count() > 0:
		._on_but_tab_weapons_pressed()

	if _fengliu_visible_weapon_count <= 0:
		_update_progress_bar(0.0)
		return
		
	_update_progress_bar(float(_fengliu_visible_weapon_unlocked) / float(_fengliu_visible_weapon_count))
