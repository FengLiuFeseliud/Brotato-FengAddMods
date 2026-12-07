extends Node2D

# 炸弹实体：被放下后叮当摇晃，引信走完 0.5 秒在脚下引爆
#
# 爆炸本身仍交给原版 RunData.handle_explode_effect，
# 由玩家身上的 fengliu_bomb_explosion 效果实例决定伤害、暴击与范围。

export (float) var fuse_time: float = 0.5
export (float) var pulse_amplitude: float = 0.12

var player_index: int = -1
var explosion_key: int = -1

var _fuse_left: = 0.0
var _sprite: Sprite = null


func _ready() -> void:
    _fuse_left = fuse_time
    _sprite = get_node_or_null("Sprite")
    rotation = rand_range(-0.3, 0.3)
    set_process(true)


func _process(delta: float) -> void:
    _fuse_left -= delta
    var progress = clamp(1.0 - _fuse_left / max(fuse_time, 0.001), 0.0, 1.0)
    if _sprite != null:
        var pulse = 1.0 + pulse_amplitude * sin(progress * PI * 4.0)
        _sprite.scale = Vector2.ONE * pulse
        _sprite.rotation = sin(progress * PI * 2.0) * 0.12
    if _fuse_left <= 0.0:
        set_process(false)
        _explode()


func _explode() -> void:
    if player_index >= 0 and explosion_key >= 0:
        RunData.handle_explode_effect(explosion_key, global_position, player_index)
    queue_free()
