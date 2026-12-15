extends Resource

# 影子 Boss 静态配置（shadow_config.tres）。

# 分段血池
export (float) var break_delay := 0.18
export (float) var break_invincible_time := 0.6
export (String) var lives_label_theme := "res://resources/themes/small_label_theme.tres"
export (float) var lives_label_gap := 14.0
export (float) var lives_label_screen_margin := 8.0
export (int) var lives_label_outline_size := 6
export (Color) var lives_label_outline_color := Color( 0.0, 0.0, 0.0, 1.0 )
export (int) var min_lives := 3

# 影子外观 / 行为
export (Color) var shadow_darken := Color(0.38, 0.38, 0.38, 0.82)
export (int) var max_weapons := 6
export (float) var keep_distance := 26.0
export (float) var spawn_offset := 96.0
export (float) var shadow_scale := 3.0

# 静态场景引用
export (PackedScene) var weapons_container_scene

# 异变 1：战斗机 + 跟随影子移动的旋转激光
export (PackedScene) var jet_scene
export (int) var jet_count := 2
export (float) var jet_interval := 3.0
export (float) var jet_spawn_radius := 160.0
export (float) var jet_spawn_margin := 40.0

# 异变 2：固定在地图角落 + 更快旋转激光
export (PackedScene) var laser_scene
export (int) var laser_count_phase_one := 3
export (int) var laser_count_phase_two := 5
export (float) var laser_spin_speed_phase_one := 0.5
export (float) var laser_spin_speed_phase_two := 0.8
export (float) var laser_tick_interval := 0.4
export (float) var laser_charge_time := 0.5
export (float) var laser_fire_time := 1.6
export (float) var laser_cooldown_time := 1.0
export (float) var laser_corner_margin := 60.0
