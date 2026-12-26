extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# 箱子刷新次数：每只箱子独立 n 次；刷新按钮追加在 BanButton 之后。
const FENGLIU_STAT := "fengliu_box_refresh"
const FENGLIU_BUTTON_NAME := "FengliuBoxRefreshButton"

var _fengliu_button: MyMenuButton = null
var _fengliu_stat_hash := Keys.generate_hash(FENGLIU_STAT)
var _fengliu_total := 0
var _fengliu_left := 0
var _fengliu_in_box_show := false


func show_consumable_data(consumable_data: ConsumableData) -> void:
	_fengliu_in_box_show = true
	_fengliu_total = max(int(RunData.get_player_effects(player_index).get(_fengliu_stat_hash, 0)), 0)
	_fengliu_left = _fengliu_total
	.show_consumable_data(consumable_data)
	_fengliu_in_box_show = false


func show_item(item_data: ItemParentData) -> void:
	.show_item(item_data)
	if not _fengliu_in_box_show:
		_fengliu_left = 0

	_fengliu_update_refresh_button()


func get_last_item_button() -> Button:
	if _fengliu_button != null and _fengliu_button.visible:
		return _fengliu_button
	return .get_last_item_button()


func set_left_focus_neighbour(control: Control) -> void:
	.set_left_focus_neighbour(control)
	if _fengliu_button != null:
		_fengliu_button.focus_neighbour_left = _fengliu_button.get_path_to(control) if control != null else NodePath("")


func _fengliu_update_refresh_button() -> void:
	if _fengliu_left > 0 and _items_container.visible:
		if _fengliu_button == null:
			_fengliu_button = _take_button.duplicate(Node.DUPLICATE_SCRIPTS) as MyMenuButton
			_fengliu_button.name = FENGLIU_BUTTON_NAME
			_fengliu_button.owner = null
			_fengliu_button.unique_name_in_owner = false
			_fengliu_button.visible = false
			_fengliu_button.connect("pressed", self, "_fengliu_on_refresh_pressed")
			_ban_button.get_parent().add_child(_fengliu_button)
		if not _fengliu_button.visible:
			_fengliu_button.visible = true
			_fengliu_button.activate()
		_fengliu_button.text = tr("FENGLIU_BOX_REFRESH_BUTTON") + " (" + str(_fengliu_left) + "/" + str(_fengliu_total) + ")"
		return
	if _fengliu_button != null and _fengliu_button.visible:
		if _fengliu_button.has_focus():
			get_item_focus_button().call_deferred("grab_focus")
		_fengliu_button.disable()
		_fengliu_button.visible = false


func _fengliu_on_refresh_pressed() -> void:
	if _fengliu_left <= 0 or _consumable_data == null:
		return
	_fengliu_left -= 1
	_fengliu_in_box_show = true
	show_item(ItemService.process_item_box(_consumable_data, RunData.current_wave, player_index))
	_fengliu_in_box_show = false
