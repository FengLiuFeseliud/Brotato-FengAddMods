extends "res://ui/menus/shop/item_popup.gd"


# 商店商品与背包/物品栏悬浮弹窗：隐藏效果/属性描述
func display_item_data(item_data: ItemParentData, attachment: Control, is_inventory_element: = false) -> void:
	.display_item_data(item_data, attachment, is_inventory_element)
	_fengliu_refresh_item_description_hidden()


# 升级预览/恢复原物品时会重新 set_data 并重新定位，这里在定位后再次应用隐藏状态
func set_pos_from(control: Control, panel: Node) -> void:
	.set_pos_from(control, panel)
	_fengliu_refresh_item_description_hidden()


func _fengliu_refresh_item_description_hidden() -> void:
	if _panel == null:
		return

	var description = _panel._item_description
	if description != null and description.has_method("fengliu_set_item_description_hidden"):
		description.fengliu_set_item_description_hidden(true)
