extends "res://ui/menus/shop/stats_container.gd"


# 扩展初始化：额外次要属性的行由原版按 item_set 中的 StatData 资源（tres）创建
func _ready() -> void:
	if primary_stats == null:
		._ready()


# mod 属性覆盖
func _is_dlc_stat_active(stat_name: String) -> bool:
	var dlc_stat: String = stat_name.substr(5)
	if ProgressData.FENGLIU_DLC_STAT_ITEM_SETS.has(dlc_stat):
		return ProgressData.is_dlc_stat_selected(dlc_stat)
	
	return ._is_dlc_stat_active(stat_name)
