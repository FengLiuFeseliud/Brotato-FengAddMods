extends "res://ui/menus/pages/killed_by_container.gd"

const FENGLIU_SHADOW_ITEM_PATH := "res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/units/bosses/shadow/shadow_item.tres"


func _display(args = Utils.default_die_args) -> void :
	var from = args.from
	if from is Enemy and from.has_meta("fengliu_shadow_boss"):
		var shadow_item = load(FENGLIU_SHADOW_ITEM_PATH)
		if shadow_item != null:
			icon_panel._update_stylebox(false, 0, from._is_meca, from._is_mutant)
			icon.texture = shadow_item.icon
			label.text = tr(shadow_item.name)
			return
	._display(args)
