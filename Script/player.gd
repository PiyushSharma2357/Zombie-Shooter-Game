extends CharacterBody2D

# State machine states
enum State { IDLE, RUN, SHOOT, AIR }
var current_state: State = State.IDLE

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

	# Read inputs in all states
	var direction := Input.get_axis("left", "right")
	var want_jump := Input.is_action_just_pressed("jump")
	
	# Handle shooting triggers
	if Input.is_action_pressed("fire") and shoot_timer <= 0.0:
		shoot_bullet()
		shoot_timer = shoot_cooldown
		current_state = State.SHOOT

	# State Logic: Update current state based on physics context
	if current_state != State.SHOOT:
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
	if current_state == State.SHOOT:
		# Player is not allowed to move horizontally while shooting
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

	# Jump (Only allowed if not shooting)
	if want_jump and is_on_floor() and current_state != State.SHOOT:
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
		animated_sprite_2d.play("idle")
		is_in_body = false


func _on_timer_timeout() -> void:
	if is_in_body:
		health -= 1
