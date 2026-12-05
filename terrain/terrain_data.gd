extends Resource
class_name FengliuTerrainData

# 一种狂热地形：由若干石头阵组成，tres 驱动

export var terrain_id := ""
export var weight := 1.0
export var rock_scene: PackedScene = null
export var cell_size := 72.0
export var rock_rotation := 12.0
export var portal_clearance := 150.0
# 每项：kind、count_min、count_max、spacing、portal_clearance
export var formations: Array = []
