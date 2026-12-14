extends MovementBehavior

# 影子 Boss 的追击移动行为：朝最近的存活玩家移动。


func get_movement() -> Vector2:
	if _parent == null or not is_instance_valid(_parent):
		return Vector2.ZERO
	return _parent.fengliu_get_chase_direction()
