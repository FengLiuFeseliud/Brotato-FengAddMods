extends Node2D

# 影子 Boss 的武器「持有者」代理。
# 原版/mod 武器通过 _parent 读取持有者字段，这里只提供武器实际会访问的接口。

var player_index := -1
var _current_movement := Vector2.ZERO
var cleaning_up := false
var _entity_spawner_ref = null
var current_stats = null
var dead := false
var weapons: Array = []


func get_nb_weapons() -> int:
	return weapons.size()


func get_direction() -> int:
	return 1
