# bullet.gd
extends Area2D

@export var speed: float = 600
var direction = Vector2.RIGHT  # Default

func _process(delta):
	position += direction.normalized() * speed * delta

func _on_visible_on_screen_notifier_2d_screen_exited():
	queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("Enemy"):
		queue_free()
