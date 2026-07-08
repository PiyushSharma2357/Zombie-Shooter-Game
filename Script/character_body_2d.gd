extends CharacterBody2D

# State machine states
enum State { IDLE, RUN, SHOOT, AIR, MELEE }
var current_state: State = State.IDLE

@export var melee_cooldown = 0.35
@export var melee_range = 95.0
var melee_timer = 0.0

var grenade_scene = preload("res://Scenes/grenade.tscn")
@export var grenade_cooldown = 1.0
var grenade_timer = 0.0
var grenades_carried = 3

func _ready() -> void:
	call_deferred("sync_grenade_ui")

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var muzzle = $Muzzle
@onready var hit_animation_player = $HitAnimationPlayer
@export var bullet_scene: PackedScene
@export var shoot_cooldown = 0.25
@onready var health_bar: ProgressBar = $ProgressBar

@export var SPEED = 320.0
@export var JUMP_VELOCITY = -340.0
@export var ACCELERATION = 1200.0
@export var FRICTION = 1400.0
@export var BRAKE_DECELERATION = 2400.0 # Heavy braking force when reversing direction
@export var max_health = 10

var health = max_health
var shoot_timer = 0.0
var is_in_body = false
var is_dead = false

func _physics_process(delta: float) -> void:
	# Decrement shoot cooldown timer
	if shoot_timer > 0.0:
		shoot_timer -= delta
		if shoot_timer <= 0.0:
			if current_state == State.SHOOT:
				# Transition out of shoot state
				if not is_on_floor():
					current_state = State.AIR
				elif Input.get_axis("left", "right") != 0:
					current_state = State.RUN
				else:
					current_state = State.IDLE

	# Decrement melee cooldown timer
	if melee_timer > 0.0:
		melee_timer -= delta
		if melee_timer <= 0.0:
			if current_state == State.MELEE:
				# Transition out of melee state
				if not is_on_floor():
					current_state = State.AIR
				elif Input.get_axis("left", "right") != 0:
					current_state = State.RUN
				else:
					current_state = State.IDLE

	# Decrement grenade cooldown timer
	if grenade_timer > 0.0:
		grenade_timer -= delta

	# Read inputs in all states
	var direction := Input.get_axis("left", "right")
	var want_jump := Input.is_action_just_pressed("jump")
	
	# Handle shooting triggers (disabled during melee)
	if Input.is_action_pressed("fire") and shoot_timer <= 0.0 and current_state != State.MELEE:
		shoot_bullet()
		shoot_timer = shoot_cooldown
		current_state = State.SHOOT

	# State Logic: Update current state based on physics context
	if current_state != State.SHOOT and current_state != State.MELEE:
		if not is_on_floor():
			current_state = State.AIR
		elif direction != 0:
			current_state = State.RUN
		else:
			current_state = State.IDLE

	# Apply Physics Forces
	# Gravity
	if not is_on_floor():
		velocity.y += 600 * delta

	# Horizontal Movement & Deceleration
	if current_state == State.SHOOT or current_state == State.MELEE:
		# Player is not allowed to move horizontally while shooting or slicing
		velocity.x = move_toward(velocity.x, 0, BRAKE_DECELERATION * delta)
	elif current_state == State.AIR:
		# Air control
		if direction != 0:
			if sign(direction) != sign(velocity.x) and abs(velocity.x) > 10.0:
				velocity.x = move_toward(velocity.x, 0, BRAKE_DECELERATION * 0.5 * delta)
			else:
				velocity.x = move_toward(velocity.x, direction * SPEED, ACCELERATION * 0.7 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0, FRICTION * 0.4 * delta)
	else: # IDLE or RUN on the ground
		if direction != 0:
			# Braking force when changing directions abruptly
			if sign(direction) != sign(velocity.x) and abs(velocity.x) > 10.0:
				velocity.x = move_toward(velocity.x, 0, BRAKE_DECELERATION * delta)
			else:
				velocity.x = move_toward(velocity.x, direction * SPEED, ACCELERATION * delta)
		else:
			velocity.x = move_toward(velocity.x, 0, FRICTION * delta)

	# Jump (Only allowed if not shooting or meleeing)
	if want_jump and is_on_floor() and current_state != State.SHOOT and current_state != State.MELEE:
		velocity.y = JUMP_VELOCITY
		current_state = State.AIR

	# Sprite Flipping and Muzzle position: always responsive to keyboard directions A/D
	if direction < 0:
		animated_sprite_2d.flip_h = true
		muzzle.position.x = -abs(muzzle.position.x)
	elif direction > 0:
		animated_sprite_2d.flip_h = false
		muzzle.position.x = abs(muzzle.position.x)

	# Play Animation based on State Machine
	match current_state:
		State.SHOOT:
			animated_sprite_2d.play("Fire")
		State.MELEE:
			animated_sprite_2d.play("Attack2")
		State.RUN:
			animated_sprite_2d.play("Run")
		State.AIR:
			# Jump + Run simultaneously
			if direction != 0:
				animated_sprite_2d.play("Run")
			else:
				animated_sprite_2d.play("idle")
		State.IDLE:
			animated_sprite_2d.play("idle")

	# HEALTH SYSTEM
	health_bar.value = health
	if health <= 0 and not is_dead:
		is_dead = true
		print("DIED LMAO LOSER")
		var game = get_tree().current_scene
		if game and game.has_method("game_over"):
			game.game_over()

	move_and_slide()

func shoot_bullet():
	var bullet = bullet_scene.instantiate()
	
	var facing_dir = -1.0 if animated_sprite_2d.flip_h else 1.0
	if is_in_body:
		bullet.global_position = Vector2(global_position.x + 15.0 * facing_dir, muzzle.global_position.y)
	else:
		bullet.global_position = muzzle.global_position

	if animated_sprite_2d.flip_h:
		bullet.direction = Vector2.LEFT
	else:
		bullet.direction = Vector2.RIGHT
	get_tree().current_scene.add_child(bullet)


func _on_area_2d_area_entered(area: Area2D) -> void:
	if area.is_in_group("Enemy"):
		animated_sprite_2d.play("Attack")
		is_in_body = true
		print(health)
		hit_animation_player.play("hit")


func _on_area_2d_area_exited(area: Area2D) -> void:
	if area.is_in_group("Enemy"):
		var enemies_left = false
		var area_node = $Area2D
		if is_instance_valid(area_node):
			for overlapping_area in area_node.get_overlapping_areas():
				if overlapping_area.is_in_group("Enemy") and overlapping_area != area:
					enemies_left = true
					break
		if not enemies_left:
			animated_sprite_2d.play("idle")
			is_in_body = false


func _on_timer_timeout() -> void:
	var enemy_touching = false
	var area_node = $Area2D
	if is_instance_valid(area_node):
		for overlapping_area in area_node.get_overlapping_areas():
			if overlapping_area.is_in_group("Enemy"):
				enemy_touching = true
				break
				
	if enemy_touching:
		health -= 1

func _input(event: InputEvent) -> void:
	if is_dead:
		return
		
	# Detect mouse Right Click programmatically for immediate plug-and-play action!
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if melee_timer <= 0.0 and current_state != State.MELEE:
			perform_melee_attack()

	# Detect 'G' key press programmatically to toss a grenade!
	if event is InputEventKey and event.keycode == KEY_G and event.pressed:
		if grenade_timer <= 0.0 and current_state != State.MELEE:
			throw_grenade()

func perform_melee_attack() -> void:
	current_state = State.MELEE
	melee_timer = melee_cooldown
	
	# Determine facing direction
	var is_left = animated_sprite_2d.flip_h
	var attack_dir = Vector2.LEFT if is_left else Vector2.RIGHT
	
	# Spawn a gorgeous dynamic curved neon cyan slash trail!
	spawn_melee_slash_trail(is_left)
	
	# Detect all enemies in the scene
	var enemies = get_tree().get_nodes_in_group("Enemy")
	
	for enemy in enemies:
		if is_instance_valid(enemy):
			# Calculate vector to enemy
			var to_enemy = enemy.global_position - global_position
			var distance = to_enemy.length()
			
			# Check range (95 pixels)
			if distance <= melee_range:
				# Check if enemy is in front of the player (cone angle ~60 degrees)
				var dot = to_enemy.normalized().dot(attack_dir)
				if dot > 0.4:
					# Hit! Deal 2 damage (high power close quarters combat!)
					if enemy.has_method("take_damage"):
						enemy.take_damage(2)
						
						# Micro-recoil push back for the enemy (Knockback!)
						enemy.global_position.x += attack_dir.x * 60.0
						
						# Spawn neon sparks explosion
						spawn_melee_hit_spark(enemy.global_position)

func throw_grenade() -> void:
	if grenades_carried <= 0:
		return
	if not grenade_scene:
		return
		
	grenades_carried -= 1
	sync_grenade_ui()
	
	grenade_timer = grenade_cooldown
	
	var grenade_instance = grenade_scene.instantiate()
	
	# Set start position at player chest level, offset slightly forward based on facing direction
	var is_left = animated_sprite_2d.flip_h
	var dir_x = -1.0 if is_left else 1.0
	
	grenade_instance.global_position = global_position + Vector2(dir_x * 30.0, -15.0)
	
	get_tree().current_scene.add_child(grenade_instance)
	
	# Toss grenade forward!
	grenade_instance.launch(dir_x)

func add_grenade() -> bool:
	if grenades_carried >= 3:
		return false
	grenades_carried += 1
	sync_grenade_ui()
	return true

func sync_grenade_ui() -> void:
	var game = get_tree().current_scene
	if game and game.has_method("update_grenade_ui"):
		game.update_grenade_ui(grenades_carried)

func spawn_melee_slash_trail(is_left: bool) -> void:
	var slash = Line2D.new()
	var points = PackedVector2Array()
	
	# Sharp diagonal downward slash in front of player matching Attack_2.png
	if is_left:
		points.append(Vector2(-10.0, -45.0))  # Start high above shoulder
		points.append(Vector2(-55.0, -15.0))  # Midpoint swing forward
		points.append(Vector2(-80.0, 15.0))   # Finish low-forward follow through
	else:
		points.append(Vector2(10.0, -45.0))   # Start high above shoulder
		points.append(Vector2(55.0, -15.0))   # Midpoint swing forward
		points.append(Vector2(80.0, 15.0))    # Finish low-forward follow through
		
	slash.points = points
	slash.width = 12.0
	
	# Bright glowing white-blue neon slash light
	slash.default_color = Color(0.85, 0.95, 1.0, 0.95)
	slash.begin_cap_mode = Line2D.LINE_CAP_ROUND
	slash.end_cap_mode = Line2D.LINE_CAP_ROUND
	
	# Attach to player so it follows player movement
	add_child(slash)
	
	# Animate width fade out (ultra-fast 0.12s for a sharp slice feel!)
	var tween = create_tween()
	tween.tween_property(slash, "width", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(slash, "modulate:a", 0.0, 0.12)
	tween.tween_callback(slash.queue_free)

func spawn_melee_hit_spark(pos: Vector2) -> void:
	# Spawns small radiant orange sparks radiating outwards from hit location
	for j in range(6):
		var spark = Line2D.new()
		var angle = randf_range(0, 2 * PI)
		var speed = randf_range(160, 260)
		var dir = Vector2(cos(angle), sin(angle))
		
		spark.points = PackedVector2Array([Vector2.ZERO, dir * randf_range(8.0, 14.0)])
		spark.width = 3.5
		spark.default_color = Color(1.0, 0.75, 0.15, 0.95) # Radiant orange/yellow
		spark.global_position = pos
		
		get_tree().current_scene.add_child(spark)
		
		var t = create_tween()
		t.tween_property(spark, "global_position", pos + dir * (speed * 0.18), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(spark, "width", 0.0, 0.18)
		t.tween_callback(spark.queue_free)
