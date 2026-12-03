extends "res://ui/menus/run/item_set_bar.gd"


# 运行界面物品集栏：把护盾 / 狂热做成 fengliu 更新按钮下的子开关。

func _ready() -> void :
	if _buttons.empty():
		._ready()

	for dlc_stat in ProgressData.FENGLIU_DLC_STAT_ITEM_SETS:
		if not _fengliu_has_dlc_stat_button(dlc_stat):
			_fengliu_place_dlc_stat_button(dlc_stat)


func _fengliu_has_dlc_stat_button(dlc_stat: String) -> bool:
	for i in _updates.size():
		if _updates[i] is String and _updates[i] == dlc_stat:
			return true
	return false


# 子按钮必须紧跟所属更新按钮，否则 _place_dlc_stat_link 画的连线会指错位置
func _fengliu_place_dlc_stat_button(dlc_stat: String) -> void :
	var update_id: String = ProgressData.FENGLIU_DLC_STAT_ITEM_SETS[dlc_stat]
	var update_index: = _fengliu_get_update_index(update_id)
	if update_index < 0:
		return

	_add_dlc_stat_button(dlc_stat)
	var button: Button = _buttons[_buttons.size() - 1]
	_buttons.pop_back()
	_updates.pop_back()

	# 同一更新下已有子开关时排在它们后面
	var insert_index: = update_index + 1
	while insert_index < _updates.size():
		if _updates[insert_index] is String and ProgressData.FENGLIU_DLC_STAT_ITEM_SETS.has(_updates[insert_index]) and ProgressData.FENGLIU_DLC_STAT_ITEM_SETS[_updates[insert_index]] == update_id:
			insert_index += 1
			continue
		break

	_buttons.insert(insert_index, button)
	_updates.insert(insert_index, dlc_stat)

	var previous_control: Control = _buttons[insert_index - 1]
	_buttons_container.move_child(button, previous_control.get_index() + 1)
	_apply_layout()


func _fengliu_get_update_index(update_id: String) -> int:
	for i in _updates.size():
		if _updates[i] is UpdateData and _updates[i].id == update_id:
			return i
	return - 1


# mod 属性覆盖
func _is_dlc_stat_item_set_active(dlc_stat: String) -> bool:
	if ProgressData.FENGLIU_DLC_STAT_ITEM_SETS.has(dlc_stat):
		return ProgressData.has_item_set(ProgressData.FENGLIU_DLC_STAT_ITEM_SETS[dlc_stat])
	return ._is_dlc_stat_item_set_active(dlc_stat)
