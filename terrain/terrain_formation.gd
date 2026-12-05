extends Reference
class_name FengliuTerrainFormation

# 石头阵形状：直线 / L 形 / 3×3 中空 / 翼形纹章（大阵）/ 水豚头像（大阵）

enum Kind {
	LINE_OR_L,
	HOLLOW,
	EMBLEM,
	CAPYBARA,
}

const HOLLOW_PATTERN := [
	Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1),
	Vector2(-1, 0), Vector2(1, 0),
	Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1),
]

# 纹章阵：中央宝石圆环 + 左右上卷的翅膀 + 底部尖刺 + 顶部小刺
const EMBLEM_RING_COUNT := 14
const EMBLEM_RING_RADIUS := 2.4


static func pick_pattern(kind: int) -> Array:
	var pattern: Array
	if kind == Kind.HOLLOW:
		pattern = HOLLOW_PATTERN.duplicate()
	elif kind == Kind.EMBLEM:
		pattern = _build_emblem()
	elif kind == Kind.CAPYBARA:
		pattern = _build_capybara()
	else:
		pattern = _pick_line_or_l()
	return _dedupe_cells(pattern)


# 任意两块石头中心距不小于 1 格（石头贴图与格同宽），保证材质不重叠
static func _dedupe_cells(cells: Array) -> Array:
	var result: Array = []
	for cell in cells:
		var ok := true
		for kept in result:
			if cell.distance_to(kept) < 1.0:
				ok = false
				break
		if ok:
			result.append(cell)
	return result


static func is_hollow(kind: int) -> bool:
	return kind == Kind.HOLLOW


# 图案相对锚点的包围盒（格数），用于大阵选取落点
static func get_bounds(pattern: Array) -> Rect2:
	if pattern.empty():
		return Rect2()
	var min_point: Vector2 = pattern[0]
	var max_point: Vector2 = pattern[0]
	for offset in pattern:
		min_point.x = min(min_point.x, offset.x)
		min_point.y = min(min_point.y, offset.y)
		max_point.x = max(max_point.x, offset.x)
		max_point.y = max(max_point.y, offset.y)
	return Rect2(min_point, max_point - min_point)


static func _build_emblem() -> Array:
	var cells: Array = []
	# 中央宝石：一圈石头围出中空圆心
	for i in EMBLEM_RING_COUNT:
		var angle: float = TAU * i / EMBLEM_RING_COUNT
		cells.append(Vector2(cos(angle), sin(angle)) * EMBLEM_RING_RADIUS)
	# 左右镜像的三层羽毛
	for side in [-1.0, 1.0]:
		_append_feather(cells, side, Vector2(3.3, -0.9), Vector2(7.0, -2.9), 5)
		_append_feather(cells, side, Vector2(3.5, 0.2), Vector2(6.5, -0.4), 4)
		_append_feather(cells, side, Vector2(3.5, 1.3), Vector2(5.5, 1.3), 3)
	# 底部尖刺 + 顶部小刺（中轴对称，间距不小于 1 格）
	cells.append_array([
		Vector2(0.0, 3.6), Vector2(0.0, 4.6),
		Vector2(0.9, 4.1), Vector2(-0.9, 4.1),
		Vector2(0.0, -3.4), Vector2(0.0, -4.4),
		Vector2(0.9, -3.9), Vector2(-0.9, -3.9),
	])
	return cells


# 一条羽毛：从 from 均匀铺到 to，x 按 side 镜像
static func _append_feather(cells: Array, side: float, from: Vector2, to: Vector2, count: int) -> void:
	for i in count:
		var weight: float = 0.0 if count <= 1 else float(i) / float(count - 1)
		var point: Vector2 = from.linear_interpolate(to, weight)
		cells.append(Vector2(point.x * side, point.y))


# 水豚头像：整格铺石头，眼睛/鼻子/嘴留空；[y, x_start, x_end, [空洞 x...]]
const CAPYBARA_ROWS := [
	[-3, -5, -4, []], [-3, 4, 5, []],
	[-2, -5, -4, []], [-2, 4, 5, []],
	[-1, -4, 4, []],
	[0, -5, 5, [-3, -2, 2, 3]],
	[1, -5, 5, []],
	[2, -5, 5, [0]],
	[3, -4, 4, [-1, 1]],
	[4, -3, 3, []],
]


# 水豚头像：方块化的大脸 + 两只耳朵
static func _build_capybara() -> Array:
	var cells: Array = []
	for row in CAPYBARA_ROWS:
		var y: int = row[0]
		for x in range(row[1], row[2] + 1):
			if x in row[3]:
				continue
			cells.append(Vector2(x, y))
	return cells


static func _pick_line_or_l() -> Array:
	if randi() % 2 == 0:
		var line: Array = []
		var length: int = randi() % 3 + 2
		var horizontal: bool = randi() % 2 == 0
		for i in length:
			line.append(Vector2(i, 0) if horizontal else Vector2(0, i))
		return line
	match randi() % 4:
		0:
			return [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]
		1:
			return [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]
		2:
			return [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
		_:
			return [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]
