extends "res://entities/units/enemies/attack_behaviors/shooting_attack_behavior.gd"

# 只复用 ShootingAttackBehavior 的弹体池、伤害缩放与 spawn_projectile；
# 自动开火由 fighter_jet.gd 的 3 秒扫射状态机接管。


func physics_process(_delta: float) -> void:
	pass
