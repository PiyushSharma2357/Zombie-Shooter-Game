extends "res://Script/enemy.gd"

func _ready() -> void:
	max_health = 2      # Takes 2 hits to die (fast and fragile)
	health = max_health
	SPEED = 180.0       # 80% faster than standard zombie
	detection_range = 750.0 # Spots the player from further away

func _physics_process(delta: float) -> void:
	# Run the base class movement/tracking physics
	super(delta)
	
	# Override animations for the Wild Zombie
	if is_in_body:
		ani.play("Attack01")
	else:
		if is_instance_valid(player_node) and global_position.distance_to(player_node.global_position) <= detection_range:
			# Play the "Jump" animation when sprinting towards the player if added in editor
			if ani.sprite_frames.has_animation("Jump"):
				ani.play("Jump")
			else:
				ani.play("default")
		else:
			ani.play("default")

func die() -> void:
	var game = get_tree().current_scene
	if game and game.has_method("add_score"):
		game.add_score(20, global_position) # Worth 20 points!
	queue_free()
