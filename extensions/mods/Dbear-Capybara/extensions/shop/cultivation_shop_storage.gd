extends "res://mods-unpacked/Dbear-Capybara/extensions/shop/cultivation_shop_storage.gd"


# ============================================================
# Capybara 储物戒兼容层（FengAddMods）
# 路径约定：extensions/mods/<mod名>/<原mod路径>
#
# 在储物戒弹层关闭按钮旁加入「灵石数 + 灵石图标」兑换按钮：
# 点击消耗灵石，通过原 mod 的 stat_capybara_artifact_slots 增加一个储物戒位置。
# 仅在拥有 PouchSlotExchangeEffect 效果时显示兑换按钮。
# ============================================================

const FENGLIU_POUCH_EXCHANGE_MAX_COST: int = 2147483647
const FENGLIU_POUCH_PURCHASED_KEY: String = "fengliu_pouch_slot_purchased"
const FENGLIU_POUCH_FOOTER_NAME: String = "FengliuPouchFooter"
const FENGLIU_POUCH_EXCHANGE_BUTTON_NAME: String = "FengliuPouchExchange"
const FENGLIU_POUCH_EXCHANGE_ROW_NAME: String = "FengliuPouchExchangeCost"

var effect_fengliu_pouch_slot_exchange = Keys.generate_hash("fengliu_pouch_slot_exchange")
var _fengliu_exchange_button: Button
var _fengliu_exchange_row: HBoxContainer


# 按钮内容：左侧需要的灵石数，右侧灵石图标，字体与颜色跟随按钮状态。
class FengliuPouchExchangeCost extends HBoxContainer:
	var cost_label: Label
	var cost_icon: TextureRect

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		alignment = BoxContainer.ALIGN_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_constant_override("separation", 6)
		cost_label = Label.new()
		cost_label.name = "CostLabel"
		cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_label.valign = Label.VALIGN_CENTER
		add_child(cost_label)
		cost_icon = TextureRect.new()
		cost_icon.name = "CostIcon"
		cost_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_icon.expand = true
		cost_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cost_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(cost_icon)

	func show_cost(amount: int, font: Font, icon: Texture) -> void:
		cost_label.text = str(amount)
		if font != null and cost_label.get_font("font") != font:
			cost_label.add_font_override("font", font)
		var icon_size: float = font.get_height() if font != null else 20.0
		cost_icon.rect_min_size = Vector2(icon_size, icon_size)
		cost_icon.texture = icon
		show()

	func set_font_color(color: Color) -> void:
		if cost_label.get_color("font_color") != color:
			cost_label.add_color_override("font_color", color)


func _create_page() -> void:
	._create_page()
	if read_only:
		return
	_fengliu_install_exchange_button()


func _fengliu_install_exchange_button() -> void:
	if not is_instance_valid(close_button) or is_instance_valid(_fengliu_exchange_button):
		return
	var layout: Node = close_button.get_parent()
	if not layout is Container:
		return
	var footer := HBoxContainer.new()
	footer.name = FENGLIU_POUCH_FOOTER_NAME
	footer.alignment = BoxContainer.ALIGN_CENTER
	footer.add_constant_override("separation", 10 if RunData.is_coop_run else 12)
	_fengliu_exchange_button = Button.new()
	_fengliu_exchange_button.name = FENGLIU_POUCH_EXCHANGE_BUTTON_NAME
	_fengliu_exchange_button.theme = close_button.theme
	_fengliu_exchange_button.add_font_override("font", close_button.get_font("font"))
	_fengliu_exchange_button.focus_mode = Control.FOCUS_ALL
	_fengliu_exchange_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fengliu_exchange_button.connect("pressed", self, "_fengliu_on_exchange_pressed")
	_fengliu_exchange_row = FengliuPouchExchangeCost.new()
	_fengliu_exchange_row.name = FENGLIU_POUCH_EXCHANGE_ROW_NAME
	_fengliu_exchange_button.add_child(_fengliu_exchange_row)
	_fengliu_exchange_row.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	_fengliu_exchange_button.connect("draw", self, "_fengliu_sync_exchange_style", [_fengliu_exchange_button, _fengliu_exchange_row])
	for event in ["focus_entered", "focus_exited", "mouse_entered", "mouse_exited", "button_down", "button_up"]:
		_fengliu_exchange_button.connect(event, self, "_fengliu_sync_exchange_style", [_fengliu_exchange_button, _fengliu_exchange_row])
	# 关闭按钮与兑换按钮并排居中，兑换按钮在左。
	var close_index: int = close_button.get_index()
	layout.add_child(footer)
	layout.move_child(footer, close_index)
	layout.remove_child(close_button)
	footer.add_child(_fengliu_exchange_button)
	footer.add_child(close_button)
	_fengliu_refresh_exchange_button()


func _fengliu_purchased_count() -> int:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return 0
	if player_index >= RunData.tracked_item_effects.size():
		return 0
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	return int(max(0, int(tracked.get(Keys.generate_hash(FENGLIU_POUCH_PURCHASED_KEY), 0))))


func _fengliu_pouch_exchange_base_cost() -> int:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return 0
	var effects = RunData.get_player_effect(effect_fengliu_pouch_slot_exchange, player_index)
	var total: int = 0
	for item in effects:
		if item is Array and item.size() >= 2:
			total += int(item[1])
	return int(min(FENGLIU_POUCH_EXCHANGE_MAX_COST, max(0, total)))


func _fengliu_pouch_exchange_cost() -> int:
	var base_cost: int = _fengliu_pouch_exchange_base_cost()
	if base_cost <= 0:
		return 0
	var cost: int = base_cost * (_fengliu_purchased_count() + 1)
	return int(min(FENGLIU_POUCH_EXCHANGE_MAX_COST, cost))


func _fengliu_has_exchange_effect() -> bool:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return false
	return RunData.get_player_effect(effect_fengliu_pouch_slot_exchange, player_index).size() > 0


func _fengliu_can_exchange(cost: int) -> bool:
	if not _fengliu_has_exchange_effect():
		return false
	if _fengliu_pouch_exchange_base_cost() <= 0:
		return false
	if RunData.capybara_is_cultivation_disabled():
		return false
	return RunData.capybara_get_cultivation_currency(player_index) >= cost


func _fengliu_refresh_exchange_button() -> void:
	if not is_instance_valid(_fengliu_exchange_button):
		return
	var cost: int = _fengliu_pouch_exchange_cost()
	var can_exchange: bool = _fengliu_can_exchange(cost)
	var has_effect: bool = _fengliu_has_exchange_effect()
	var had_focus: bool = _fengliu_exchange_button.is_inside_tree() and _focused_control() == _fengliu_exchange_button
	_fengliu_exchange_button.visible = has_effect
	_fengliu_exchange_button.disabled = not can_exchange
	_fengliu_exchange_button.focus_mode = Control.FOCUS_ALL if can_exchange else Control.FOCUS_NONE
	if is_instance_valid(_fengliu_exchange_row):
		_fengliu_exchange_row.show_cost(cost, _fengliu_exchange_button.get_font("font"), Rules.SETTINGS.cultivation_currency_icon)
		var minimum_size: Vector2 = _fengliu_exchange_row.get_combined_minimum_size()
		var style: StyleBox = _fengliu_exchange_button.get_stylebox("normal")
		_fengliu_exchange_button.rect_min_size = minimum_size + (style.get_minimum_size() if style != null else Vector2.ZERO)
	_fengliu_exchange_button.update()
	if had_focus and not can_exchange and is_instance_valid(close_button):
		_focus_control(close_button)
	_queue_page_focus()


func _fengliu_sync_exchange_style(button: Button, row: HBoxContainer) -> void:
	if not is_instance_valid(button) or not is_instance_valid(row):
		return
	var color_key: String = "font_color"
	if button.disabled:
		color_key = "font_color_disabled"
	elif button.pressed:
		color_key = "font_color_pressed"
	elif button.has_focus():
		color_key = "font_color_focus"
	elif button.is_hovered():
		color_key = "font_color_hover"
	row.set_font_color(button.get_color(color_key))


func _fengliu_on_exchange_pressed() -> void:
	if not is_instance_valid(_fengliu_exchange_button) or _fengliu_exchange_button.disabled:
		return
	var cost: int = _fengliu_pouch_exchange_cost()
	if not _fengliu_can_exchange(cost):
		_fengliu_refresh_exchange_button()
		return
	var had_focus: bool = _focused_control() == _fengliu_exchange_button
	RunData.capybara_add_cultivation_currency(-cost, player_index)
	RunData.add_stat(Keys.generate_hash(Rules.POUCH_CAPACITY_STAT), 1, player_index)
	if player_index >= 0 and player_index < RunData.get_player_count():
		RunData.tracked_item_effects[player_index][Keys.generate_hash(FENGLIU_POUCH_PURCHASED_KEY)] = _fengliu_purchased_count() + 1
	_fengliu_refresh_exchange_button()
	_sync()
	if had_focus and _fengliu_exchange_button.disabled:
		_focus_control(close_button)


func _sync() -> void:
	._sync()
	if is_instance_valid(_fengliu_exchange_button):
		_fengliu_refresh_exchange_button()


func _on_currency_changed(_amount: int, index: int) -> void:
	._on_currency_changed(_amount, index)
	if index == player_index:
		_fengliu_refresh_exchange_button()


func _sync_page_focus() -> void:
	if not is_instance_valid(page) or not page.is_visible_in_tree():
		return
	var slots: Array = []
	for child in pouch._elements.get_children():
		if child is Control and not child.is_queued_for_deletion() and child.is_visible_in_tree() and child.focus_mode == Control.FOCUS_ALL:
			slots.append(child)
	var exchange_focusable: bool = is_instance_valid(_fengliu_exchange_button) and _fengliu_exchange_button.is_visible_in_tree() and _fengliu_exchange_button.focus_mode != Control.FOCUS_NONE
	var focus_order: Array = [close_button]
	if exchange_focusable:
		focus_order.append(_fengliu_exchange_button)
	focus_order += slots
	var above_close: Control = slots.back() if not slots.empty() else close_button
	var columns: int = int(max(1, pouch.reserve_column_count))
	var devour_slot = _battle_devour_slot.get_ref() if _battle_devour_slot != null else null
	for i in slots.size():
		var slot: Control = slots[i]
		var row_start: int = i - i % columns
		var row_end: int = int(min(row_start + columns, slots.size())) - 1
		_link(slot, MARGIN_LEFT, slots[i - 1] if i > row_start else slots[row_end])
		_link(slot, MARGIN_RIGHT, slots[i + 1] if i < row_end else slots[row_start])
		_link(slot, MARGIN_TOP, slots[i - columns] if i >= columns else close_button)
		var below: Control = slots[i + columns] if i + columns < slots.size() else close_button
		if slot == devour_slot and below == close_button and is_instance_valid(_battle_devour_button) and _battle_devour_button.visible:
			below = _battle_devour_button
		_link(slot, MARGIN_BOTTOM, below)
	if is_instance_valid(_battle_devour_button) and _battle_devour_button.is_visible_in_tree():
		var slot = _battle_devour_slot.get_ref() if _battle_devour_slot != null else null
		_link(_battle_devour_button, MARGIN_TOP, slot if is_instance_valid(slot) else above_close)
		_link(_battle_devour_button, MARGIN_BOTTOM, close_button)
		focus_order.append(_battle_devour_button)
		above_close = _battle_devour_button
	var horizontal_close: Control = _fengliu_exchange_button if exchange_focusable else close_button
	_link(close_button, MARGIN_LEFT, horizontal_close)
	_link(close_button, MARGIN_RIGHT, horizontal_close)
	_link(close_button, MARGIN_TOP, above_close)
	_link(close_button, MARGIN_BOTTOM, slots.front() if not slots.empty() else close_button)
	if exchange_focusable:
		_link(_fengliu_exchange_button, MARGIN_LEFT, close_button)
		_link(_fengliu_exchange_button, MARGIN_RIGHT, close_button)
		_link(_fengliu_exchange_button, MARGIN_TOP, above_close)
		_link(_fengliu_exchange_button, MARGIN_BOTTOM, slots.front() if not slots.empty() else close_button)
	for i in focus_order.size():
		var control: Control = focus_order[i]
		control.focus_next = control.get_path_to(focus_order[(i + 1) % focus_order.size()])
		control.focus_previous = control.get_path_to(focus_order[(i + focus_order.size() - 1) % focus_order.size()])
