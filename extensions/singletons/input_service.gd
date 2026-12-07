extends "res://singletons/input_service.gd"


# 炸弹键位模板（空格 / 手柄 X）。。
func _copy_device_actions() -> void :
	_fengliu_register_bomb_action_template()
	._copy_device_actions()


func _fengliu_register_bomb_action_template() -> void :
	if InputMap.has_action("fengliu_bomb"):
		return

	InputMap.add_action("fengliu_bomb", 0.5)

	var key := InputEventKey.new()
	key.physical_scancode = KEY_SPACE
	InputMap.action_add_event("fengliu_bomb", key)

	var button := InputEventJoypadButton.new()
	button.device = 0
	button.button_index = JOY_BUTTON_2
	InputMap.action_add_event("fengliu_bomb", button)
