extends Area2D
@onready var ani: AnimatedSprite2D = $AnimatedSprite2D
@onready var right: RayCast2D = $RayCast2D
@onready var left: RayCast2D = $RayCast2D2

@export var SPEED = 100.0  # Speed of the zombie
@export var max_health = 3 # Takes 3 hits to kill by default
@export var detection_range = 600.0 # Range within which the zombie tracks the player

var health = max_health
var dir = -1  # 1 for right, -1 for left
var is_in_body = false
var player_node: CharacterBody2D = null

func _ready() -> void:
	health = max_health

func _physics_process(delta: float) -> void:
	# Find the player in the scene only if not already cached
	if not is_instance_valid(player_node):
		player_node = get_tree().get_first_node_in_group("Player")
	
	if is_instance_valid(player_node):
		var distance_to_player = global_position.distance_to(player_node.global_position)
		if distance_to_player <= detection_range:
			# Track and move towards the player
			if player_node.global_position.x < global_position.x:
				dir = -1
				ani.flip_h = true
			else:
				dir = 1
				ani.flip_h = false
		else:
			# Fallback to RayCast-based detection if player is far but in sight
			if right.is_colliding():
				ani.flip_h = false
				dir = 1
			elif left.is_colliding():
				dir = -1
				ani.flip_h = true
	else:
		# Fallback to RayCast if player is not found
		if right.is_colliding():
			ani.flip_h = false
			dir = 1
		elif left.is_colliding():
			dir = -1
			ani.flip_h = true

	# Move if not currently attacking the player
	if !is_in_body:
		position.x += dir * SPEED * delta
		# Ensure sprite is facing the direction of movement when patrolling
		if dir == 1:
			ani.flip_h = false
		else:
			ani.flip_h = true

func take_damage(amount: int) -> void:
	health -= amount
	flash_red()
	if health <= 0:
		die()

func flash_red() -> void:
	ani.modulate = Color.RED
	await get_tree().create_timer(0.15).timeout
	ani.modulate = Color.WHITE

func die() -> void:
	var game = get_tree().current_scene
	if game and game.has_method("add_score"):
		game.add_score(10, global_position)
	queue_free()

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("Bullet"):
		take_damage(1)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		ani.play("Attack01")
		is_in_body = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("Player"):
		ani.play("default")
		is_in_body = false
