extends Reference

# 把影子武器/投射物的命中来源解析回影子 Boss 实体，供击杀归属使用。

const SHADOW_ENEMY_ID := "fengliu_shadow_boss"
const SHADOW_META := "fengliu_shadow_boss"
const SHADOW_OWNER_META := "fengliu_shadow_owner"


static func resolve_shadow_enemy(source):
	var visited: Array = []
	while source != null and is_instance_valid(source) and not visited.has(source) and visited.size() < 16:
		visited.push_back(source)
		if source is Enemy:
			if str(source.get("enemy_id")) == SHADOW_ENEMY_ID or source.has_meta(SHADOW_META):
				return source
		if source.has_meta(SHADOW_OWNER_META):
			var owner = source.get_meta(SHADOW_OWNER_META)
			if owner != null and is_instance_valid(owner) and owner is Enemy:
				return owner
		if "_parent" in source and source.get("_parent") != null:
			source = source.get("_parent")
		elif source.get("from") != null:
			source = source.get("from")
		else:
			source = source.get_parent()
	return null
