class_name FengliuWeaponHitWeakenClipEffect
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_null_effect.gd"


# ============================================================
# 效果：武器命中削弱目标全属性 裁切目标
# ------------------------------------------------------------
#   命中后按目标剩余血量百分比削弱其数值属性，并从上到下裁切材质，
#   碰撞随之缩小
# ------------------------------------------------------------
# 效果值：
#   weaken_stats       是否按剩余血量百分比削弱目标全属性
#   clip_sprite        是否从上到下裁切目标材质（含碰撞同步缩小）
#   exclude_health     是否跳过 max_health（不削最大生命值）
#   max_clip_ratio     裁切总比例上限
#   min_visible_ratio  材质与碰撞的最小缩放比例（默认 20%）
# 运行时 custom_key：fengliu_weapon_hit_weaken_clip
# ============================================================

export (bool) var weaken_stats = true # 是否削弱目标属性
export (bool) var clip_sprite = true # 是否裁切目标材质
export (bool) var exclude_health = true # 是否跳过 max_health（不削最大生命值）
export (float) var max_clip_ratio = 1.0 # 裁切总比例上限（会被 min_visible_ratio 再限制）
export (float) var min_visible_ratio = 0.2 # 材质与碰撞的最小缩放比例（20%）


static func get_id() -> String:
	return "fengliu_weapon_hit_weaken_clip"


func get_args(player_index: int) -> Array:
	return []
