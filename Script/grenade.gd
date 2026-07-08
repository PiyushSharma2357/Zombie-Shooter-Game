extends Node2D

@export var gravity = 750.0
@export var throw_force_x = 450.0
@export var throw_force_y = -380.0
@export var spin_speed = 9.0
@export var fuse_time = 1.3
@export var explosion_damage = 5
@export var explosion_radius = 140.0
@export var ground_y = 310.0

var velocity = Vector2.ZERO
var time_alive = 0.0
var exploded = false

@onready var sprite = $AnimatedSprite2D
@onready var detector = $DetectorArea

func _ready() -> void:
	# Connect collision detection programmatically
	detector.area_entered.connect(_on_area_entered)
	detector.body_entered.connect(_on_body_entered)

func launch(direction_x: float) -> void:
	velocity.x = direction_x * throw_force_x
	velocity.y = throw_force_y

func _physics_process(delta: float) -> void:
	if exploded:
		return
		
	# Apply gravity & horizontal forces
	velocity.y += gravity * delta
	position += velocity * delta
	
	# Rotational spin in the air for arcade juice!
	sprite.rotation += spin_speed * delta
	
	time_alive += delta
	
	# Automatically detonate upon hitting the ground
	if global_position.y >= ground_y:
		global_position.y = ground_y
		explode()
		
	# Detonate if the fuse expires
	if time_alive >= fuse_time:
		explode()

func _on_area_entered(area: Area2D) -> void:
	if exploded:
		return
	if area.is_in_group("Enemy"):
		# Detonate instantly on contact with a zombie
		explode()

func _on_body_entered(body: Node2D) -> void:
	if exploded:
		return
	if body.is_in_group("Player"):
		return # Safe for player
	if body is StaticBody2D:
		explode()

func explode() -> void:
	if exploded:
		return
	exploded = true
	
	# Hide visual placeholder
	sprite.visible = false
	
	# Spawn a gorgeous fire and shockwave explosion effect!
	spawn_explosion_visuals()
	
	# Shake camera and apply proximity damage & knockback
	damage_enemies_in_radius()
	
	# Wait for particle animations to finish before freeing memory
	await get_tree().create_timer(0.45).timeout
	queue_free()

func damage_enemies_in_radius() -> void:
	var enemies = get_tree().get_nodes_in_group("Enemy")
	
	for enemy in enemies:
		if is_instance_valid(enemy):
			var to_enemy = enemy.global_position - global_position
			var distance = to_enemy.length()
			
			if distance <= explosion_radius:
				# Instant kill for all zombies inside the blast radius
				if enemy.has_method("take_damage"):
					enemy.take_damage(999) # Deals fatal damage
					
					# Dynamic radial push back (zombies fly outwards from the explosion center!)
					var push_dir = to_enemy.normalized()
					var proximity_factor = 1.0 - (distance / explosion_radius)
					var knockback_strength = lerp(80.0, 200.0, proximity_factor)
					# Keep push purely horizontal to remain consistent with 2D patrolled planes
					enemy.global_position.x += push_dir.x * knockback_strength

func spawn_explosion_visuals() -> void:
	var parent_scene = get_tree().current_scene
	
	# 1. Double shockwave rings expanding and thinning out
	for i in range(2):
		var ring = Line2D.new()
		var points = PackedVector2Array()
		var segments = 16
		for j in range(segments + 1):
			var angle = float(j) / segments * 2 * PI
			points.append(Vector2(cos(angle), sin(angle)))
			
		ring.points = points
		ring.width = 12.0
		# Ring colors: orange-red and golden-yellow
		ring.default_color = Color(1.0, 0.35, 0.1, 0.9) if i == 0 else Color(1.0, 0.85, 0.2, 0.8)
		ring.global_position = global_position
		parent_scene.add_child(ring)
		
		var t = create_tween()
		t.tween_property(ring, "scale", Vector2(2.2, 2.2), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(ring, "width", 0.0, 0.28)
		t.tween_callback(ring.queue_free)
		
	# 2. Fire debris fragments radiating outwards
	for k in range(12):
		var spark = Line2D.new()
		var angle = randf_range(0, 2 * PI)
		var speed = randf_range(220, 400)
		var dir = Vector2(cos(angle), sin(angle))
		
		spark.points = PackedVector2Array([Vector2.ZERO, dir * randf_range(12.0, 26.0)])
		spark.width = randf_range(4.0, 8.0)
		
		# Randomized heat-gradient colors
		var color_choice = randf()
		if color_choice < 0.4:
			spark.default_color = Color(1.0, 0.15, 0.05, 0.9) # Incandescent red
		elif color_choice < 0.8:
			spark.default_color = Color(1.0, 0.55, 0.1, 0.95) # Intense orange
		else:
			spark.default_color = Color(1.0, 0.9, 0.2, 0.95) # Bright white-yellow
			
		spark.global_position = global_position
		parent_scene.add_child(spark)
		
		var t = create_tween()
		t.tween_property(spark, "global_position", global_position + dir * (speed * 0.38), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(spark, "width", 0.0, 0.38)
		t.tween_callback(spark.queue_free)
