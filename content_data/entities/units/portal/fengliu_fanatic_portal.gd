extends Node2D

# 狂热满值后生成的传送门：第一次进入由 main 扩展开始额外计时，再次进入则返回。

signal fengliu_portal_entered(player)

const FENGLIU_PORTAL_PULSE_SPEED := 2.4
const FENGLIU_PORTAL_SPIN_SPEED := 0.7

var owner_player_index: int = -1

var _armed := true
var _sprite: Sprite = null
var _base_scale := Vector2.ONE
var _elapsed := 0.0


func _ready() -> void:
	_sprite = get_node_or_null("Sprite")
	if _sprite != null:
		_base_scale = _sprite.scale
	var area = get_node_or_null("Area")
	if area != null:
		var _error = area.connect("body_entered", self, "_on_body_entered")
		var _error_exit = area.connect("body_exited", self, "_on_body_exited")


# 门体自转与呼吸缩放，提示可进入
func _process(delta: float) -> void:
	_elapsed += delta
	if _sprite == null:
		return
	_sprite.rotation += delta * FENGLIU_PORTAL_SPIN_SPEED
	var pulse := 1.0 + sin(_elapsed * FENGLIU_PORTAL_PULSE_SPEED) * 0.06
	_sprite.scale = _base_scale * pulse


# 仅对应玩家的角色可以进入；离开门后再重新允许进入
func _on_body_entered(body) -> void:
	if not _armed or not (body is Player):
		return
	if owner_player_index >= 0 and body.player_index != owner_player_index:
		return
	_armed = false
	emit_signal("fengliu_portal_entered", body)


func _on_body_exited(body) -> void:
	if not (body is Player):
		return
	if owner_player_index >= 0 and body.player_index != owner_player_index:
		return
	_armed = true
