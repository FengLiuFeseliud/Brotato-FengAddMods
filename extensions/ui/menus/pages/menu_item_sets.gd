extends "res://ui/menus/pages/menu_item_sets.gd"


var _fengliu_dlc_stat_entries: Dictionary = {}


# 物品套组页额外隐藏 ModItemData 标记、找不到 required_item_sets 对应套组数据或需求 DLC 不可用的内容
func _is_hidden_in_item_set(item) -> bool:
	return ._is_hidden_in_item_set(item) or ItemService.fengliu_is_hidden_from_codex_and_item_sets(item)


# 角色/武器/道具/进化道具统一过滤隐藏项
func _fill_inventory(inventory: InventoryContainer, label: String, elements: Array) -> void:
	var visible_elements: Array = []
	for element in elements:
		if element != null and not ItemService.fengliu_is_hidden_from_codex_and_item_sets(element):
			visible_elements.append(element)
	._fill_inventory(inventory, label, visible_elements)


func _ready() -> void :
	if update_entry_container.get_child_count() == 0:
		._ready()

	_fengliu_add_dlc_stat_entries()


func _fengliu_add_dlc_stat_entries() -> void :
	var added_per_update: Dictionary = {}
	for dlc_stat in ProgressData.FENGLIU_DLC_STAT_ITEM_SETS:
		var update_id: String = ProgressData.FENGLIU_DLC_STAT_ITEM_SETS[dlc_stat]
		if update_entry_container.get_node_or_null(dlc_stat + "_stat_row") != null:
			continue
		var dlc_entry: UpdateEntryButton = _get_entry_button(update_id)
		if dlc_entry == null:
			continue

		var row: = HBoxContainer.new()
		row.name = dlc_stat + "_stat_row"
		row.add_constant_override("separation", 0)
		row.add_child(_create_dlc_stat_connector())

		var entry = update_entry_button_scene.instance()
		entry.rect_min_size = Vector2(0, DLC_STAT_ENTRY_HEIGHT)
		row.add_child(entry)

		update_entry_container.add_child(row)
		var offset: int = added_per_update.get(update_id, 0)
		update_entry_container.move_child(row, dlc_entry.get_index() + 1 + offset)
		added_per_update[update_id] = offset + 1

		var button: Button = entry.get_node("Button")
		button.expand_icon = false
		button.icon_align = Button.ALIGN_LEFT
		button.icon = ItemService.get_stat(Keys.generate_hash("stat_" + dlc_stat)).small_icon
		button.text = ("stat_" + dlc_stat).to_upper()
		button.set_pressed(ProgressData.is_dlc_stat_selected(dlc_stat))
		button.connect("toggled", self, "_toggle_dlc_stat_button", [dlc_stat])
		_fengliu_dlc_stat_entries[dlc_stat] = entry

	_refresh_dlc_stat_entries()


# 在原版刷新之后追加本 mod
func _refresh_dlc_stat_entries() -> void :
	._refresh_dlc_stat_entries()
	
	for dlc_stat in _fengliu_dlc_stat_entries:
		var entry = _fengliu_dlc_stat_entries[dlc_stat]
		var button: Button = entry.get_node("Button")
		var update_id: String = ProgressData.FENGLIU_DLC_STAT_ITEM_SETS[dlc_stat]
		var item_set_active: bool = ProgressData.has_item_set(update_id)

		button.disabled = not item_set_active
		button.set_pressed_no_signal(ProgressData.is_dlc_stat_selected(dlc_stat))
		var is_lit: bool = button.pressed and item_set_active
		var light: TextureRect = entry.get_node("TextureRect")
		light.texture = entry.texture_on if is_lit else entry.texture_off
		light.modulate = ProgressData.settings.color_positive if is_lit else Color.white
		entry.modulate.a = 1.0 if item_set_active else 0.5
