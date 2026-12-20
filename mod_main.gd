extends Node

const MOD_ID = "FengAddMods"
const MOD_DIR = "res://mods-unpacked/FengLiu-FengAddMods/"
const EXTENSIONS_DIR = MOD_DIR + "extensions/"
const COMPAT_EXTENSIONS_DIR = EXTENSIONS_DIR + "mods/"


# 排除不希望自动获得 mod 初始武器的角色
const FENGLIU_INJECT_EXCLUDE_CHARACTERS := [
	# 原版角色示例（带 character_ 前缀）
	# "character_well_rounded",
	"baked_potato",
	"steve"
]

# 排除不希望自动注入到初始武器池的 mod 武器（my_id 或 weapon_id）
const FENGLIU_INJECT_EXCLUDE_WEAPONS := [
	"wood_pickaxe",
	"stone_pickaxe",
	"iron_pickaxe",
	"diamond_pickaxe"
]


# 这些扩展的原版子类（Landmine / DartTrap / Turret / BuilderTurret）
# 延迟到 _ready（autoload 已存在、主场景未加载）再安装。
const FENGLIU_LATE_EXTENSIONS := [
	"entities/structures/structure.gd",
	"entities/structures/turret/turret.gd",
]

# 这些跨 mod 兼容扩展同样延迟到 _ready 安装：避免在 ModLoader 排序阶段提前加载，
const FENGLIU_LATE_COMPAT_EXTENSIONS := [
	"mods/Dbear-Capybara/extensions/shop/cultivation_shop_storage.gd",
]


# turret.gd 扩展在 _ready 通过 take_over_path 接管后，这些早已编译好的原版炮台
# 子类（BuilderTurret 等）的 extends Turret 仍指向旧原版 Turret，不会回溯更新。
# _ready 里改用 _fengliu_load_fresh_script 从 pck 无缓存重载，让 extends Turret
# 重新解析到本 mod 的 turret.gd 扩展链。
const FENGLIU_TURRET_CHILD_SCRIPTS := [
	"res://entities/structures/turret/builder/builder_turret.gd",
	"res://entities/structures/turret/flame/flame_turret.gd",
	"res://entities/structures/turret/garden/garden.gd",
	"res://entities/structures/turret/wandering_bot/wandering_bot.gd",
]


var zone_event_service = null
# 旧基类脚本 -> 迁移目标扩展脚本（见 _install_compat_migration_hook）
var _fengliu_script_migrations := {}


func _init():
	add_translations()

	# 安装 extensions 目录下的全部覆盖脚本
	ModLoaderLog.info("add extensions...", MOD_ID)
	_install_extensions_from_dir(EXTENSIONS_DIR)


func _install_extensions_from_dir(dir_path: String) -> void:
	# 目录打不开时记录错误并放弃
	var dir := Directory.new()
	if dir.open(dir_path) != OK:
		ModLoaderLog.error("Failed to open extensions directory: %s" % dir_path, MOD_ID)
		return

	# 递归子目录，逐个安装其中的扩展脚本
	dir.list_dir_begin(true, true)
	var file_name := dir.get_next()
	while file_name != "":
		var full_path := dir_path.plus_file(file_name)
		if dir.current_is_dir():
			if dir_path == EXTENSIONS_DIR and file_name == "mods":
				_install_compat_extensions(full_path)
			else:
				_install_extensions_from_dir(full_path)
		elif file_name.get_extension() == "gd":
			# 延迟列表里的扩展留到 _ready 再装（见 FENGLIU_LATE_EXTENSIONS）
			if not _is_late_extension(full_path):
				ModLoaderMod.install_script_extension(full_path)
		file_name = dir.get_next()
	dir.list_dir_end()


# 跨 mod 兼容层：extensions/mods/<mod名>/<原mod路径>
# 仅当对应 mod 激活/可加载，且镜像基类存在时才安装。
func _install_compat_extensions(compat_dir: String) -> void:
	var dir := Directory.new()
	if dir.open(compat_dir) != OK:
		ModLoaderLog.error("Failed to open compat extensions directory: %s" % compat_dir, MOD_ID)
		return

	dir.list_dir_begin(true, true)
	var mod_id := dir.get_next()
	while mod_id != "":
		if dir.current_is_dir():
			var mod_data = ModLoaderStore.mod_data.get(mod_id)
			if mod_data == null or not mod_data.is_active or not mod_data.is_loadable:
				ModLoaderLog.info("Skip compat extensions for inactive mod: %s" % mod_id, MOD_ID)
			else:
				_install_compat_mod_extensions(compat_dir.plus_file(mod_id), mod_id)
		mod_id = dir.get_next()
	dir.list_dir_end()


func _install_compat_mod_extensions(dir_path: String, mod_id: String) -> void:
	var dir := Directory.new()
	if dir.open(dir_path) != OK:
		ModLoaderLog.error("Failed to open compat mod directory: %s" % dir_path, MOD_ID)
		return

	dir.list_dir_begin(true, true)
	var file_name := dir.get_next()
	while file_name != "":
		var full_path := dir_path.plus_file(file_name)
		if dir.current_is_dir():
			_install_compat_mod_extensions(full_path, mod_id)
		elif file_name.get_extension() == "gd" and not _is_late_compat_extension(full_path):
			var relative_path := full_path.trim_prefix(COMPAT_EXTENSIONS_DIR + mod_id + "/")
			var base_path := "res://mods-unpacked/" + mod_id + "/" + relative_path
			if _fengliu_resource_exists(base_path):
				ModLoaderMod.install_script_extension(full_path)
				ModLoaderLog.info("Installed compat extension: %s (mod %s)" % [full_path, mod_id], MOD_ID)
			else:
				ModLoaderLog.warning("Compat base not found, skip: %s -> %s" % [full_path, base_path], MOD_ID)
		file_name = dir.get_next()
	dir.list_dir_end()


# ModLoader 虚拟 zip 上 ResourceLoader.exists 不一定命中，补 File 检查兜底
func _fengliu_resource_exists(path: String) -> bool:
	if ResourceLoader.exists(path):
		return true
	var file = File.new()
	return file.file_exists(path)


func _is_late_extension(path: String) -> bool:
	return FENGLIU_LATE_EXTENSIONS.has(path.trim_prefix(EXTENSIONS_DIR))


func _is_late_compat_extension(path: String) -> bool:
	return FENGLIU_LATE_COMPAT_EXTENSIONS.has(path.trim_prefix(EXTENSIONS_DIR))


func _install_late_extensions() -> void:
	for late_path in FENGLIU_LATE_EXTENSIONS:
		ModLoaderLog.info("install late extension: %s" % late_path, MOD_ID)
		ModLoaderMod.install_script_extension(EXTENSIONS_DIR + late_path)
	for compat_rel_path in FENGLIU_LATE_COMPAT_EXTENSIONS:
		_install_late_compat_extension(compat_rel_path)


# 把 "mods/<mod_id>/<原mod内相对路径>" 解析为兼容扩展与镜像基类路径。
# 返回字典字段：valid、reason、mod_id、relative_path、extension_path、base_path。
func _fengliu_compat_paths(compat_rel_path: String) -> Dictionary:
	var result := {"valid": false, "reason": ""}
	if not compat_rel_path.begins_with("mods/"):
		result["reason"] = "invalid"
		return result
	var after_mods: String = compat_rel_path.trim_prefix("mods/")
	var slash: int = after_mods.find("/")
	if slash == -1:
		result["reason"] = "invalid"
		return result
	var mod_id: String = after_mods.substr(0, slash)
	var relative_path: String = after_mods.substr(slash + 1)
	var base_path := "res://mods-unpacked/" + mod_id + "/" + relative_path
	result["mod_id"] = mod_id
	result["relative_path"] = relative_path
	result["extension_path"] = EXTENSIONS_DIR + compat_rel_path
	result["base_path"] = base_path
	var mod_data = ModLoaderStore.mod_data.get(mod_id)
	if mod_data == null or not mod_data.is_active or not mod_data.is_loadable:
		result["reason"] = "inactive"
		return result
	if not _fengliu_resource_exists(base_path):
		result["reason"] = "missing"
		return result
	result["valid"] = true
	return result


# compat_rel_path 形如 "mods/<mod_id>/<原mod内相对路径>"
func _install_late_compat_extension(compat_rel_path: String) -> void:
	var info := _fengliu_compat_paths(compat_rel_path)
	if not info["valid"]:
		var reason: String = info["reason"]
		if reason == "inactive":
			ModLoaderLog.info("Skip late compat extensions for inactive mod: %s" % info["mod_id"], MOD_ID)
		elif reason == "missing":
			ModLoaderLog.warning("Late compat base not found, skip: %s -> %s" % [info["extension_path"], info["base_path"]], MOD_ID)
		return
	ModLoaderLog.info("Installed late compat extension: %s (mod %s)" % [info["extension_path"], info["mod_id"]], MOD_ID)
	ModLoaderMod.install_script_extension(info["extension_path"])


# 通用迁移钩子：延迟安装的兼容扩展，其原基类可能已被其它 mod preload 进常量
# （如 Dbear 的 dragon_refine_shop.gd），只接管路径缓存不会更新旧脚本创建的节点。
# 这里登记“旧基类脚本 -> 扩展链顶端脚本”，节点加入场景树时替换脚本并保留已赋值成员。
func _install_compat_migration_hook() -> void:
	_fengliu_script_migrations.clear()
	for compat_rel_path in FENGLIU_LATE_COMPAT_EXTENSIONS:
		var info := _fengliu_compat_paths(compat_rel_path)
		if not info["valid"]:
			continue
		var base_path: String = info["base_path"]
		var saved = ModLoaderStore.saved_scripts.get(base_path, [])
		if saved.size() < 2:
			continue
		var top_script: Script = saved[saved.size() - 1]
		# saved[0] 是原基类副本；saved[1..] 是各扩展脚本，记录每个扩展的直接父脚本
		for i in range(1, saved.size()):
			var entry = saved[i]
			if entry == null:
				continue
			var parent_script: Script = entry.get_base_script()
			if parent_script != null:
				_fengliu_script_migrations[parent_script] = top_script
	if _fengliu_script_migrations.empty():
		return
	var tree := get_tree()
	if tree != null and not tree.is_connected("node_added", self, "_on_fengliu_node_added"):
		tree.connect("node_added", self, "_on_fengliu_node_added")


func _on_fengliu_node_added(node: Node) -> void:
	if node == null or _fengliu_script_migrations.empty():
		return
	var base_script = node.get_script()
	if base_script == null or not _fengliu_script_migrations.has(base_script):
		return
	var extension_script: Script = _fengliu_script_migrations[base_script]
	var saved_properties := {}
	for property in node.get_property_list():
		if (int(property.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var property_name := str(property.get("name", ""))
		if property_name == "":
			continue
		saved_properties[property_name] = node.get(property_name)
	node.set_script(extension_script)
	for property_name in saved_properties:
		node.set(property_name, saved_properties[property_name])


func add_translations() -> void:
	ModLoaderLog.info("add translations...", MOD_ID)
	# 注册简体中文与英文两份翻译
	ModLoaderMod.add_translation(MOD_DIR + "translations/translations.zh_Hans_CN.translation")
	ModLoaderMod.add_translation(MOD_DIR + "translations/translations.en.translation")


func _ready()->void:
	_install_late_extensions()
	_install_compat_migration_hook()
	# 必须在 late extension 之后执行：恢复出来的 BuilderTurret 才会继承本 mod 的 turret 扩展
	_fengliu_refresh_turret_children()

	var dlc_probe_path = "res://dlcs/dlc_1/characters/builder/effects/builder_effect_1c.tres" 
	if not ResourceLoader.exists(dlc_probe_path):
		ModLoaderLog.info("DLC not load, load DLC...", MOD_ID)
		if is_instance_valid(ProgressData) and is_instance_valid(ItemService):
			ItemService.init_dlc_content()

	# 玩家效果槽里存的是效果实例的 custom_key 必须登记进原版全量序列化名单，
	# 且必须在读档之前完成（否则槽位会被原样序列化写成字典）
	_fengliu_register_effect_slot_keys()

	# 动态区域事件服务（区域内的事件，如雨）
	_init_zone_event_service()

	# 把本 mod 的武器按品阶注入到各可用角色的初始武器池（含本 mod 角色，见排除名单）。
	call_deferred("fengliu_inject_starting_weapons")


# 把初始武器注入到各可用角色的初始武器池：
#   - 本 Mod 武器：所有角色（排除名单除外），按角色原池品阶注入，带套装限制的角色只注入对应套装
#   - 原版/DLC 武器：只注入给带 fengliu_can_rand_set_weapon 的角色，且只注入该效果 key 锁定的套装
func fengliu_inject_starting_weapons() -> void:
	if not is_instance_valid(ItemService) or ItemService.characters.size() == 0 or ItemService.weapons.size() == 0:
		ModLoaderLog.warning("ItemService.characters/weapons is empty, skip starting weapon injection.", MOD_ID)
		return

	# 动态收集武器并按品阶分组：本 Mod 武器 / 原版（含 DLC）武器
	var mod_weapons_by_tier := {}
	var base_weapons_by_tier := {}
	for weapon in ItemService.weapons:
		if weapon == null or not (weapon is WeaponData):
			continue

		if weapon.resource_path.begins_with(MOD_DIR):
			# 武器排除名单：my_id 或 weapon_id 命中即跳过
			if FENGLIU_INJECT_EXCLUDE_WEAPONS.has(weapon.my_id) or FENGLIU_INJECT_EXCLUDE_WEAPONS.has(weapon.weapon_id):
				continue
			_fengliu_push_weapon_by_tier(mod_weapons_by_tier, weapon)
		elif _fengliu_is_base_weapon(weapon):
			# 诅咒武器不进入初始武器池
			if weapon.is_cursed:
				continue
			_fengliu_push_weapon_by_tier(base_weapons_by_tier, weapon)

	if mod_weapons_by_tier.size() == 0:
		ModLoaderLog.warning("No FengAddMods weapon registered in ItemService.weapons, skip injection.", MOD_ID)
		return

	# 角色与武器各预处理一次，避免在 武器×角色 循环里重复扫描效果、初始池与缩放属性
	var character_infos := _fengliu_build_character_infos()
	var mod_weapon_groups := _fengliu_build_weapon_groups(mod_weapons_by_tier)
	var base_weapon_groups := _fengliu_build_weapon_groups(base_weapons_by_tier)

	# 本 Mod 武器：所有角色（排除名单 / 武器类型冲突 / 套装限制在函数内判定）
	var reduction_counts := {}
	var mod_tier_counts := {}
	var total_mod_injected := _fengliu_inject_weapon_groups(mod_weapon_groups, character_infos, false, mod_tier_counts, reduction_counts)

	# 原版（含 DLC）武器：只注入给带 fengliu_can_rand_set_weapon 的角色，且只注入 key 套装
	var base_tier_counts := {}
	var total_base_injected := _fengliu_inject_weapon_groups(base_weapon_groups, character_infos, true, base_tier_counts, reduction_counts)

	var restricted_characters := {}
	var stat_modifiers_by_id := {}
	for info in character_infos:
		stat_modifiers_by_id[info["id"]] = info["stat_modifiers"]
		if info["restricted_sets"].size() > 0:
			restricted_characters[info["id"]] = info["restricted_sets"]

	var total_reduction_blocked := 0
	var stat_reduction_characters := {}
	for character_id in reduction_counts:
		var blocked_count: int = int(reduction_counts[character_id])
		if blocked_count <= 0:
			continue
		total_reduction_blocked += blocked_count
		stat_reduction_characters[character_id] = {"blocked": blocked_count, "stats": stat_modifiers_by_id.get(character_id, {})}

	ModLoaderLog.info("FengAddMods starting weapon injection finished, mod=%d, base=%d, total=%d, mod_tiers=%s, base_tiers=%s, weapon_reduction_blocked=%d, restricted_characters=%s, stat_reduction_characters=%s." % [total_mod_injected, total_base_injected, total_mod_injected + total_base_injected, str(mod_tier_counts), str(base_tier_counts), total_reduction_blocked, str(restricted_characters), str(stat_reduction_characters)], MOD_ID)


# 角色初始武器池只有单一品阶时返回该品阶；混阶、空池或取不到品阶时返回 0（沿用 t0 注入）
func _fengliu_get_starting_weapon_tier(character) -> int:
	if character.starting_weapons == null:
		return 0

	var single_tier := -1
	for starting_weapon in character.starting_weapons:
		if starting_weapon == null or not (starting_weapon is WeaponData):
			continue

		if single_tier == -1:
			single_tier = starting_weapon.tier

		elif single_tier != starting_weapon.tier:
			return 0

	return single_tier if single_tier >= 0 else 0


# 预处理角色：品阶、武器类型限制、套装限制、属性修正、已拥有武器 id
func _fengliu_build_character_infos() -> Array:
	var infos := []
	for character in ItemService.characters:
		if character == null:
			continue

		var sets := _fengliu_get_character_weapon_sets(character)
		var flags := _fengliu_get_character_weapon_flags(character)
		var weapon_ids := {}
		if character.starting_weapons != null:
			for starting_weapon in character.starting_weapons:
				if starting_weapon != null:
					weapon_ids[str(starting_weapon.my_id)] = true

		infos.push_back({
			"character": character,
			"id": str(character.my_id),
			"tier": _fengliu_get_starting_weapon_tier(character),
			"excluded": FENGLIU_INJECT_EXCLUDE_CHARACTERS.has(character.my_id),
			"no_weapons": flags["no_weapons"],
			"no_ranged": flags["no_ranged"],
			"no_melee": flags["no_melee"],
			"restricted_sets": sets["restricted"],
			"key_sets": sets["key_sets"],
			"stat_modifiers": _fengliu_get_character_stat_modifiers(character),
			"weapon_ids": weapon_ids
		})

	return infos


# 一次性收集角色效果里的武器套装限制与 fengliu_can_rand_set_weapon key 套装
func _fengliu_get_character_weapon_sets(character) -> Dictionary:
	var restricted := []
	var key_sets := []
	for effect in character.effects:
		if effect == null:
			continue

		if _fengliu_is_class_bonus_effect(effect):
			_fengliu_push_set_id(restricted, str(effect.set_id))
		elif _fengliu_is_can_rand_set_weapon_effect(effect):
			var set_id := _fengliu_get_can_rand_set_weapon_set_id(effect)
			_fengliu_push_set_id(restricted, set_id)
			_fengliu_push_set_id(key_sets, set_id)

	return {"restricted": restricted, "key_sets": key_sets}


# 角色效果对武器类型的禁用标记（无武器 / 无远程 / 无近战）
func _fengliu_get_character_weapon_flags(character) -> Dictionary:
	var flags := {"no_weapons": false, "no_ranged": false, "no_melee": false}
	for effect in character.effects:
		if effect == null:
			continue

		if str(effect.text_key) == "effect_no_weapons":
			flags["no_weapons"] = true

		var effect_key := str(effect.key)
		if effect_key == "no_ranged_weapons":
			flags["no_ranged"] = true
		elif effect_key == "no_melee_weapons":
			flags["no_melee"] = true

	return flags


# 判断角色是否可以接收预处理后的武器
func _fengliu_can_inject_starting_weapon(info: Dictionary, weapon_info: Dictionary, filter_sets: Array) -> bool:
	if info["excluded"] or info["no_weapons"]:
		return false

	var is_ranged: bool = weapon_info["is_ranged"]
	if is_ranged and info["no_ranged"]:
		return false
	if not is_ranged and info["no_melee"]:
		return false

	# 角色带套装限制时，只注入对应套装的武器
	if filter_sets.size() > 0:
		var weapon_sets: Dictionary = weapon_info["set_lookup"]
		var matched := false
		for set_id in filter_sets:
			if weapon_sets.has(set_id):
				matched = true
				break
		if not matched:
			return false

	return true


# 预处理武器：远程标记、套装集合、缩放属性列表
func _fengliu_build_weapon_groups(weapons_by_tier: Dictionary) -> Array:
	var groups := []
	for tier in weapons_by_tier:
		var weapons := []
		for weapon in weapons_by_tier[tier]:
			var set_lookup := {}
			if weapon.sets != null:
				for set in weapon.sets:
					if set == null or not ("my_id" in set):
						continue
					set_lookup[str(set.my_id)] = true

			weapons.push_back({
				"weapon": weapon,
				"id": str(weapon.my_id),
				"is_ranged": weapon.type == WeaponData.Type.RANGED,
				"set_lookup": set_lookup,
				"scaling_stats": _fengliu_get_weapon_scaling_stats(weapon)
			})
		groups.push_back({"tier": tier, "weapons": weapons})
	return groups


# 按品阶把武器放进对应数组
func _fengliu_push_weapon_by_tier(weapons_by_tier: Dictionary, weapon) -> void:
	if not weapons_by_tier.has(weapon.tier):
		weapons_by_tier[weapon.tier] = []

	weapons_by_tier[weapon.tier].push_back(weapon)


# 是否为原版（含 DLC）武器（mods-unpacked 下的武器不算）
func _fengliu_is_base_weapon(weapon) -> bool:
	var path: String = weapon.resource_path
	return path.begins_with("res://weapons/") or path.begins_with("res://dlcs/")


# 按品阶把预处理后的武器池注入给角色
# use_key_sets=true 时只处理带 key 套装的角色（用于「原版武器仅给 key 角色」）
func _fengliu_inject_weapon_groups(weapon_groups: Array, character_infos: Array, use_key_sets: bool, tier_counts: Dictionary, reduction_counts: Dictionary) -> int:
	var total_injected := 0
	for group in weapon_groups:
		var tier = group["tier"]
		for weapon_info in group["weapons"]:
			var weapon = weapon_info["weapon"]
			var weapon_id: String = weapon_info["id"]
			var scaling_stats: Array = weapon_info["scaling_stats"]
			for info in character_infos:
				# 只给「原初始武器池为该品阶」的角色注入
				if info["tier"] != tier:
					continue

				var filter_sets: Array
				if use_key_sets:
					filter_sets = info["key_sets"]
					if filter_sets.size() == 0:
						continue
				else:
					filter_sets = info["restricted_sets"]

				if not _fengliu_can_inject_starting_weapon(info, weapon_info, filter_sets):
					continue

				var weapon_ids: Dictionary = info["weapon_ids"]
				if weapon_ids.has(weapon_id):
					continue

				# 角色效果削弱了这把武器的缩放属性（直接负值，或「X的修改」负值且无正值修正）→ 不注入
				var stat_modifiers: Dictionary = info["stat_modifiers"]
				if _fengliu_weapon_blocked_by_stat_modifiers(scaling_stats, stat_modifiers):
					var character_id: String = info["id"]
					reduction_counts[character_id] = int(reduction_counts.get(character_id, 0)) + 1
					continue

				info["character"].starting_weapons.push_back(weapon)
				weapon_ids[weapon_id] = true
				total_injected += 1
				tier_counts[tier] = int(tier_counts.get(tier, 0)) + 1

	return total_injected


# 是否为「X的修改」效果（StatGainsModificationEffect）
func _fengliu_is_stat_gains_modification(effect) -> bool:
	if effect is StatGainsModificationEffect:
		return true
	return "stats_modified" in effect and "stat_displayed" in effect


# 收集角色的属性修正：无条件直接负值 + 「X的修改」（排除伤害 / 百分比伤害）
func _fengliu_get_character_stat_modifiers(character) -> Dictionary:
	var direct := {}
	var gains := {}
	for effect in character.effects:
		if effect == null:
			continue

		if _fengliu_is_stat_gains_modification(effect):
			# 排除「伤害的修改 / %伤害的修改」整条效果
			var displayed := str(effect.stat_displayed)
			if displayed == "stat_damage" or displayed == "stat_percent_damage":
				continue
			if effect.value == 0:
				continue
			for stat in effect.stats_modified:
				_fengliu_add_stat_modifier(gains, str(stat), effect.value)
			continue

		# 条件性效果（custom_key 非空）视为随状态变化，不参与
		if effect.custom_key != "":
			continue
		if effect.value >= 0:
			continue
		_fengliu_add_stat_modifier(direct, str(effect.key), effect.value)

	return {"direct": direct, "gains": gains}


func _fengliu_add_stat_modifier(modifiers: Dictionary, stat: String, value: int) -> void:
	if stat == "" or stat == "stat_damage" or stat == "stat_percent_damage":
		return
	modifiers[stat] = int(modifiers.get(stat, 0)) + value


# 武器缩放属性（面板「缩放」）的属性名列表
func _fengliu_get_weapon_scaling_stats(weapon) -> Array:
	var stats := []
	if weapon.stats == null or weapon.stats.scaling_stats == null:
		return stats

	for entry in weapon.stats.scaling_stats:
		if entry == null or entry.size() < 1:
			continue

		var stat = entry[0]
		var stat_name := ""
		if stat is String:
			stat_name = stat

		elif stat is int or stat is float:
			stat_name = str(Keys.hash_to_string.get(int(stat), ""))

		if stat_name != "" and not stats.has(stat_name):
			stats.push_back(stat_name)

	return stats


# 武器的缩放属性是否被角色削弱到不应注入：
#   - 直接属性负值：命中任一缩放属性即不注入
#   - 「X的修改」负值：仅当武器的所有缩放属性都没有正值修正时才不注入
#     （双倍率武器「一降一升」且没有直接负值时仍可注入）
func _fengliu_weapon_blocked_by_stat_modifiers(scaling_stats: Array, modifiers: Dictionary) -> bool:
	var direct: Dictionary = modifiers.get("direct", {})
	var gains: Dictionary = modifiers.get("gains", {})
	if direct.size() == 0 and gains.size() == 0:
		return false

	var has_gain_negative := false
	var has_gain_positive := false
	for stat_name in scaling_stats:
		if direct.has(stat_name):
			return true
		if gains.has(stat_name):
			var value: int = int(gains[stat_name])
			if value < 0:
				has_gain_negative = true
			elif value > 0:
				has_gain_positive = true

	return has_gain_negative and not has_gain_positive


# fengliu_can_rand_set_weapon 的锁定套装（运行时随机的效果优先取已抽中的 roll_set）
func _fengliu_get_can_rand_set_weapon_set_id(effect) -> String:
	var set_id := str(effect.key)
	if set_id == "" and "roll_set" in effect:
		var roll_set = effect.roll_set
		if roll_set != null and "my_id" in roll_set:
			set_id = str(roll_set.my_id)

	return set_id


func _fengliu_push_set_id(set_ids: Array, set_id: String) -> void:
	if set_id == "" or set_ids.has(set_id):
		return

	set_ids.push_back(set_id)


# 是否为 fengliu_can_rand_set_weapon（只允许指定套装的武器）
func _fengliu_is_can_rand_set_weapon_effect(effect) -> bool:
	return effect.custom_key == "fengliu_can_rand_set_weapon"


# 是否为「武器类别加成」效果（兼容 ModLoader 重载脚本后类型判断失效）
func _fengliu_is_class_bonus_effect(effect) -> bool:
	if effect is ClassBonusEffect:
		return true

	if not ("set_id" in effect):
		return false

	return effect.key == "effect_weapon_class_bonus" or effect.key == "EFFECT_WEAPON_CLASS_BONUS"


# 登记「玩家效果槽里存效果实例」的 custom_key（必须在读档之前调用）
func _fengliu_register_effect_slot_keys() -> void:
	# RunData 未就绪时只记错误，避免读档前崩溃
	if not is_instance_valid(RunData):
		ModLoaderLog.error("RunData not ready, effect slot keys not registered.", MOD_ID)
		return

	# 幂等登记：名单在 RunData 扩展里（单一来源），已有同 key 就跳过
	for slot_key in RunData.FENGLIU_EFFECT_SLOT_KEYS:
		var slot_hash: int = Keys.generate_hash(slot_key)
		if not RunData.effect_keys_full_serialization.has(slot_hash):
			RunData.effect_keys_full_serialization.push_back(slot_hash)

	ModLoaderLog.info("Registered effect slot keys, total=%d." % RunData.effect_keys_full_serialization.size(), MOD_ID)


# ── 炮台子类重接线 ────────────────────────────────────────────────────────────
# turret.gd 扩展在 _ready 接管后，已编译的原版炮台子类不会自动回溯继承；
# 只对四个炮台子类做一次无源码刷新，让它们继承最终的 turret.gd 扩展链。
var _fengliu_turret_refresh_done := false


func _fengliu_refresh_turret_children() -> void:
	if _fengliu_turret_refresh_done:
		return
	_fengliu_turret_refresh_done = true

	if not is_instance_valid(ModLoaderStore):
		ModLoaderLog.error("ModLoaderStore not ready, skip turret refresh.", MOD_ID)
		return

	for path in FENGLIU_TURRET_CHILD_SCRIPTS:
		if ModLoaderStore.saved_scripts.has(path):
			_fengliu_rebuild_script_chain(path)
		else:
			_fengliu_refresh_script_path(path)

		var current = load(path)
		if current == null or current.get_instance_base_type() == "Reference":
			ModLoaderLog.error("turret child invalid after refresh: %s" % path, MOD_ID)

	var builder_turret = load("res://entities/structures/turret/builder/builder_turret.gd")
	if builder_turret != null:
		ModLoaderLog.info("turret refresh: builder base=%s" % [builder_turret.get_instance_base_type()], MOD_ID)


func _fengliu_refresh_script_path(path: String) -> void:
	var fresh = _fengliu_load_fresh_script(path)
	if fresh == null:
		ModLoaderLog.error("turret refresh: cannot load fresh script %s" % path, MOD_ID)
		return
	fresh.take_over_path(path)
	ModLoaderLog.info("turret refresh: %s base=%s" % [path, fresh.get_instance_base_type()], MOD_ID)


# 重载原版脚本后再按原顺序重放该路径上的所有脚本扩展
func _fengliu_rebuild_script_chain(path: String) -> void:
	var extension_paths := []
	for entry in ModLoaderStore.saved_scripts.get(path, []):
		if entry == null:
			continue
		var extension_path: String = entry.get_meta("extension_script_path", "")
		if extension_path != "":
			extension_paths.push_back(extension_path)

	var fresh = _fengliu_load_fresh_script(path)
	if fresh == null:
		ModLoaderLog.error("turret refresh: cannot load fresh script %s" % path, MOD_ID)
		return

	# 先恢复原版路径，再按保存顺序重新应用扩展；apply_extension 会重新保存 base 脚本
	ModLoaderStore.saved_scripts.erase(path)
	fresh.take_over_path(path)
	for extension_path in extension_paths:
		_ModLoaderScriptExtension.apply_extension(extension_path)

	var restored = load(path)
	var restored_base := "?"
	if restored != null:
		restored_base = restored.get_instance_base_type()
	ModLoaderLog.info("turret refresh: rebuilt %s with %d extension(s), base=%s" % [path, extension_paths.size(), restored_base], MOD_ID)


# 从 pck 重新加载一份未被缓存污染的脚本；.gd 的 remap 仍命中旧缓存时退回 .gdc
func _fengliu_load_fresh_script(path: String) -> Script:
	var cached = load(path)
	var fresh = ResourceLoader.load(path, "Script", true)
	if fresh == null or fresh == cached:
		var bytecode_path := path.replace(".gd", ".gdc")
		if bytecode_path != path:
			var bytecode_script = ResourceLoader.load(bytecode_path, "Script", true)
			if bytecode_script != null:
				fresh = bytecode_script

	if fresh == null:
		return null

	# 无法绕过缓存时，只有“有源码、且不是 Reference 空脚本”的旧对象可以接受
	if cached != null and fresh == cached:
		if cached.get_source_code() != "" and cached.get_instance_base_type() != "Reference":
			return cached
		return null

	return fresh



# 动态区域事件服务：加载 zone_events/events/ 下的 .tres（雨等）
func _init_zone_event_service() -> void:
	var service_script = load("res://mods-unpacked/FengLiu-FengAddMods/zone_events/zone_event_service.gd")
	if service_script == null:
		ModLoaderLog.error("Failed to load ZoneEventService script", MOD_ID)
		return

	zone_event_service = service_script.new()
	zone_event_service.name = "ZoneEventService"
	add_child(zone_event_service)
	zone_event_service.load_events_from_dir("res://mods-unpacked/FengLiu-FengAddMods/zone_events/events/")
	ModLoaderLog.info("ZoneEventService initialized", MOD_ID)