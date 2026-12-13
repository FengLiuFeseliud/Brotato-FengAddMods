extends Node
class_name FengliuTerrainManager

# 狂热地形管理：从 terrain/*.tres 抽取地形，先规划再生成石头，并处理中空刷怪
# 规划阶段同时决定传送门位置，保证传送门落在地形空处

const TERRAIN_DIR := "res://mods-unpacked/FengLiu-FengAddMods/terrain/"
const TERRAIN_DATA = preload("res://mods-unpacked/FengLiu-FengAddMods/terrain/terrain_data.gd")
const FORMATION = preload("res://mods-unpacked/FengLiu-FengAddMods/terrain/terrain_formation.gd")
const HOLE_DEFAULT_RADIUS := 130.0
const HOLE_HALF_CELL_PAD := 1.0
const PORTAL_HOLE_CLEARANCE := 90.0
const PORTAL_PLAN_ATTEMPTS := 16
const PORTAL_CANDIDATE_ATTEMPTS := 24
const HOLLOW_BLOCK_RADIUS := 54.0
const HOLLOW_PUSH := 120.0
const FREE_RADII := [96.0, 160.0, 224.0, 288.0]
const GROUP_SPACING := 280.0
const GROUP_SPACING_ATTEMPTS := 600
# 石头之间不留额外间隔：只要贴图（72x72，与 cell 等宽）不重叠即可
const ROCK_SPACING_FACTOR := 1.0

var container: Node = null
var current_terrain = null
var terrains: Array = []
var rocks: Array = []
var hollow_centers: Array = []
var hole_circles: Array = []

# 已规划但尚未落地的石头与中空中心
var planned_terrain = null
var planned_rocks: Array = []
var planned_hollows: Array = []


func setup(p_container: Node) -> void:
	container = p_container
	load_terrains()


# 扫描 terrain 目录下的地形数据
func load_terrains() -> void:
	terrains.clear()
	var dir := Directory.new()
	if dir.open(TERRAIN_DIR) != OK:
		return
	dir.list_dir_begin(true, true)
	var file := dir.get_next()
	while file != "":
		if not dir.current_is_dir() and file.ends_with(".tres"):
			var resource = load(TERRAIN_DIR + file)
			if resource != null and resource.get_script() == TERRAIN_DATA:
				terrains.append(resource)
		file = dir.get_next()
	dir.list_dir_end()


# 规划当前区域的狂热地形，并返回一个避开所有石头与坑洞的传送门位置
# 返回 (-1, -1) 表示没有可用位置，调用方自行回退
func plan_for_zone(zone) -> Vector2:
	_clear_plan()
	if container == null or zone == null or terrains.empty():
		return Vector2(-1.0, -1.0)

	collect_hole_circles()
	var terrain = _pick_terrain()
	if terrain == null or terrain.rock_scene == null:
		return Vector2(-1.0, -1.0)

	var map_px := Vector2(zone.width * Utils.TILE_SIZE, zone.height * Utils.TILE_SIZE)
	var best_position := Vector2(-1.0, -1.0)
	var best_missing: int = 1 << 30

	# 传送门先占位，再让阵型避开它；必出阵放不下时换一个传送门位置重试
	for _attempt in PORTAL_PLAN_ATTEMPTS:
		var candidate := _pick_portal_candidate(map_px)
		if candidate.x < 0.0:
			continue

		var result: Dictionary = _plan_layout(terrain, map_px, candidate)
		var missing: int = int(result["missing"])
		if missing < best_missing:
			best_missing = missing
			best_position = candidate
			planned_terrain = terrain
			planned_rocks = result["rocks"]
			planned_hollows = result["hollows"]
		if best_missing == 0:
			break

	return best_position


# 已知传送门位置时规划地形（调用方按此签名传入）
func spawn_for_zone(zone, portal_pos: Vector2) -> void:
	_clear_plan()
	if container == null or zone == null or terrains.empty():
		return

	collect_hole_circles()
	var terrain = _pick_terrain()
	if terrain == null or terrain.rock_scene == null:
		return

	var map_px := Vector2(zone.width * Utils.TILE_SIZE, zone.height * Utils.TILE_SIZE)
	var result: Dictionary = _plan_layout(terrain, map_px, portal_pos)
	planned_terrain = terrain
	planned_rocks = result["rocks"]
	planned_hollows = result["hollows"]
	spawn_planned()


# 把规划好的石头真正放进场景
func spawn_planned() -> void:
	clear()
	if planned_rocks.empty() or planned_terrain == null or container == null:
		return

	current_terrain = planned_terrain
	for entry in planned_rocks:
		var rock = planned_terrain.rock_scene.instance()
		container.add_child(rock)
		rock.global_position = entry["pos"]
		var sprite = rock.get_node_or_null("Sprite")
		if sprite != null:
			sprite.rotation_degrees = entry["rot"]
		rocks.append(rock)

	hollow_centers = planned_hollows.duplicate()


# 清掉已落地的石头与中空缓存（规划数据保留，供 spawn_planned 使用）
func clear() -> void:
	for rock in rocks:
		if rock != null and is_instance_valid(rock):
			if rock.get_parent() != null:
				rock.get_parent().remove_child(rock)
			rock.queue_free()
	rocks.clear()
	hollow_centers.clear()
	hole_circles.clear()
	current_terrain = null


func _clear_plan() -> void:
	planned_terrain = null
	planned_rocks.clear()
	planned_hollows.clear()


# 落点是否压到坑洞（供传送门选取使用）
func hits_hole_for_portal(pos: Vector2) -> bool:
	if hole_circles.empty():
		collect_hole_circles()
	for hole in hole_circles:
		if pos.distance_to(hole["pos"]) < hole["radius"] + PORTAL_HOLE_CLEARANCE:
			return true
	return false


# 中空内部与石头上不刷怪：就近推到空位
func on_monster_spawned(monster) -> void:
	if monster == null or not is_instance_valid(monster):
		return
	for center in hollow_centers:
		if monster.global_position.distance_to(center) < HOLLOW_BLOCK_RADIUS:
			var offset: Vector2 = monster.global_position - center
			if offset.length() < 1.0:
				offset = Vector2(0.0, -1.0)
			monster.global_position = center + offset.normalized() * HOLLOW_PUSH
			break
	if _is_spawn_position_free(monster.global_position):
		return
	var origin: Vector2 = monster.global_position
	for radius in FREE_RADII:
		for step in 16:
			var angle: float = TAU * step / 16.0
			var candidate: Vector2 = origin + Vector2(cos(angle), sin(angle)) * radius
			if _is_spawn_position_free(candidate):
				monster.global_position = candidate
				return


# 收集地图上已有的坑洞圆（中心 + 半径）
func collect_hole_circles() -> void:
	hole_circles.clear()
	if container == null:
		return
	for child in container.get_children():
		if child == null or not is_instance_valid(child):
			continue
		if not _is_hole_node(child):
			continue
		var radius: float = HOLE_DEFAULT_RADIUS
		var shape_node = child.get_node_or_null("CollisionShape2D")
		if shape_node != null and shape_node.shape is CircleShape2D:
			radius = shape_node.shape.radius
		hole_circles.append({"pos": child.global_position, "radius": radius})


# 先抽概率低于 100 的地形，都没抽中时再从 100 的地形里兜底选一个
func _pick_terrain():
	var candidates: Array = []
	var fallbacks: Array = []
	for terrain in terrains:
		var chance: int = clamp(int(terrain.probability), 0, 100)
		if chance >= 100:
			fallbacks.append(terrain)
		elif chance > 0 and rand_range(0.0, 100.0) < float(chance):
			candidates.append(terrain)
	if not candidates.empty():
		return candidates[randi() % candidates.size()]
	if fallbacks.empty():
		return null
	return fallbacks[randi() % fallbacks.size()]


# 随机挑一个不在坑洞旁的传送门候选点
func _pick_portal_candidate(map_px: Vector2) -> Vector2:
	var edge: float = Utils.EDGE_MAP_DIST
	if map_px.x <= edge * 2.0 or map_px.y <= edge * 2.0:
		return Vector2(-1.0, -1.0)

	for _i in PORTAL_CANDIDATE_ATTEMPTS:
		var pos := Vector2(
			rand_range(edge, map_px.x - edge),
			rand_range(edge, map_px.y - edge))
		if not hits_hole_for_portal(pos):
			return pos
	return Vector2(-1.0, -1.0)


# 按地形数据规划石头；portal_pos 作为空洞避让点
func _plan_layout(terrain, map_px: Vector2, portal_pos: Vector2) -> Dictionary:
	var cell: float = terrain.cell_size
	var anchors: Array = []
	var placed: Array = []
	var staged: Array = []
	var hollows: Array = []
	var missing := 0

	for formation in terrain.formations:
		var count: int = _rand_count(formation)
		if count <= 0:
			continue
		for _i in count:
			var placed_ok: bool = _stage_formation(terrain, formation, map_px, portal_pos, cell, anchors, placed, staged, hollows)
			if not placed_ok and bool(formation.get("required", false)):
				missing += 1

	return {"rocks": staged, "hollows": hollows, "missing": missing}


func _rand_count(formation) -> int:
	var count_min: int = int(formation.get("count_min", 1))
	var count_max: int = int(formation.get("count_max", count_min))
	if count_max < count_min:
		count_max = count_min
	return randi() % (count_max - count_min + 1) + count_min


# 规划一座阵；成功时把石头与中空中心写入 staged/hollows
func _stage_formation(terrain, formation, map_px: Vector2, portal_pos: Vector2, cell: float, anchors: Array, placed: Array, staged: Array, hollows: Array) -> bool:
	var kind: int = int(formation.get("kind", 0))
	var spacing: float = float(formation.get("spacing", GROUP_SPACING))
	var clearance: float = float(formation.get("portal_clearance", terrain.portal_clearance))
	var required: bool = bool(formation.get("required", false))
	var scale: float = max(0.1, float(formation.get("scale", 1.0)))
	var pattern: Array = FORMATION.pick_pattern(kind)
	if pattern.empty():
		return false

	pattern = _scaled_pattern(pattern, scale)
	var margin: Vector2 = _pattern_margin(pattern, cell)
	if required:
		return _plan_required_pattern(terrain, kind, pattern, map_px, portal_pos, cell, clearance, spacing, margin, anchors, placed, staged, hollows)
	return _plan_random_pattern(terrain, kind, pattern, map_px, portal_pos, cell, clearance, spacing, margin, anchors, placed, staged, hollows)


# 随机落点规划一座阵
func _plan_random_pattern(terrain, kind: int, pattern: Array, map_px: Vector2, portal_pos: Vector2, cell: float, clearance: float, spacing: float, margin: Vector2, anchors: Array, placed: Array, staged: Array, hollows: Array) -> bool:
	var attempts: int = 0
	while attempts < GROUP_SPACING_ATTEMPTS:
		attempts += 1
		var anchor := _random_anchor(margin, map_px)
		if not _anchor_free(anchor, anchors, spacing):
			continue
		var positions: Array = _collect_positions(anchor, pattern, map_px, portal_pos, cell, clearance, placed)
		if positions.empty():
			continue
		_commit_pattern(terrain, kind, anchor, positions, anchors, placed, staged, hollows)
		return true
	return false


# 必出的阵：从地图中心向外逐点尝试
func _plan_required_pattern(terrain, kind: int, pattern: Array, map_px: Vector2, portal_pos: Vector2, cell: float, clearance: float, spacing: float, margin: Vector2, anchors: Array, placed: Array, staged: Array, hollows: Array) -> bool:
	if map_px.x < margin.x * 2.0 or map_px.y < margin.y * 2.0:
		return false

	var step: float = max(cell * 0.6, 1.0)
	_sort_center = portal_pos
	var candidates: Array = []
	var x: float = margin.x
	while x <= map_px.x - margin.x:
		var y: float = margin.y
		while y <= map_px.y - margin.y:
			candidates.append(Vector2(x, y))
			y += step
		x += step
	candidates.sort_custom(self, "_sort_anchor_by_center")

	for anchor in candidates:
		if not _anchor_free(anchor, anchors, spacing):
			continue
		var positions: Array = _collect_positions(anchor, pattern, map_px, portal_pos, cell, clearance, placed)
		if positions.empty():
			continue
		_commit_pattern(terrain, kind, anchor, positions, anchors, placed, staged, hollows)
		return true
	return false


var _sort_center := Vector2.ZERO


func _sort_anchor_by_center(a: Vector2, b: Vector2) -> bool:
	return a.distance_squared_to(_sort_center) < b.distance_squared_to(_sort_center)


# 检查一座阵能否放在 anchor；返回每块石头的坐标，不能放时返回空数组
func _collect_positions(anchor: Vector2, pattern: Array, map_px: Vector2, portal_pos: Vector2, cell: float, clearance: float, placed: Array) -> Array:
	var positions: Array = []
	for offset in pattern:
		var pos: Vector2 = anchor + offset * cell
		if pos.x < cell * 0.5 or pos.y < cell * 0.5:
			return []
		if pos.x > map_px.x - cell * 0.5 or pos.y > map_px.y - cell * 0.5:
			return []
		if pos.distance_to(portal_pos) < clearance:
			return []
		if _hits_hole(pos, cell):
			return []
		for existing in placed:
			if pos.distance_to(existing) < cell * ROCK_SPACING_FACTOR:
				return []
		positions.append(pos)
	return positions


# 记录一座阵的石头（含随机旋转）与中空中心
func _commit_pattern(terrain, kind: int, anchor: Vector2, positions: Array, anchors: Array, placed: Array, staged: Array, hollows: Array) -> void:
	var rotation: float = float(terrain.rock_rotation)
	for pos in positions:
		staged.append({
			"pos": pos,
			"rot": rand_range(-rotation, rotation),
		})
		placed.append(pos)
	anchors.append(anchor)
	if FORMATION.is_hollow(kind):
		hollows.append(anchor)


# 按包围盒计算落点需要离地图边缘的最小距离
func _pattern_margin(pattern: Array, cell: float) -> Vector2:
	var bounds: Rect2 = FORMATION.get_bounds(pattern)
	return Vector2(
		max(abs(bounds.position.x), abs(bounds.end.x)),
		max(abs(bounds.position.y), abs(bounds.end.y))) * cell + Vector2(cell, cell) * 0.5


func _scaled_pattern(pattern: Array, scale: float) -> Array:
	var scaled: Array = []
	for offset in pattern:
		scaled.append(offset * scale)
	return scaled


func _random_anchor(margin: Vector2, map_px: Vector2) -> Vector2:
	return Vector2(
		rand_range(margin.x, max(margin.x, map_px.x - margin.x)),
		rand_range(margin.y, max(margin.y, map_px.y - margin.y)))


func _anchor_free(anchor: Vector2, anchors: Array, min_dist: float) -> bool:
	for existing in anchors:
		if anchor.distance_to(existing) < min_dist:
			return false
	return true


func _is_hole_node(node) -> bool:
	if node.name.to_lower().begins_with("hole"):
		return true
	var script_ref = node.get_script()
	return script_ref != null and script_ref.resource_path.ends_with("entities/gpe/hole/hole.gd")


func _hits_hole(pos: Vector2, cell: float) -> bool:
	var half_cell: float = cell * 0.5 * HOLE_HALF_CELL_PAD
	for hole in hole_circles:
		if pos.distance_to(hole["pos"]) < hole["radius"] + half_cell:
			return true
	return false


func _is_spawn_position_free(pos: Vector2) -> bool:
	var half: float = (current_terrain.cell_size if current_terrain != null else 72.0) * 0.5
	for rock in rocks:
		if rock == null or not is_instance_valid(rock):
			continue
		if abs(pos.x - rock.global_position.x) < half and abs(pos.y - rock.global_position.y) < half:
			return false
	for center in hollow_centers:
		if pos.distance_to(center) < HOLLOW_BLOCK_RADIUS:
			return false
	return true
