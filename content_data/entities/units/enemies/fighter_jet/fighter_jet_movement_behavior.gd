extends "res://entities/units/movement_behaviors/movement_behavior.gd"

# 战斗机的移动完全由 fighter_jet.gd 的状态机决定：
# 地面休息时返回零向量，起飞/悬停/下降时飞向状态机给出的目标点。


func get_movement() -> Vector2:
	if not is_instance_valid(_parent):
		return Vector2.ZERO
	return _parent.get_flight_movement()


func get_target_position():
	if not is_instance_valid(_parent):
		return null
	return _parent.get_flight_target_position()
