extends Area2D

@export var fall_speed = 300.0
@export var ground_y = 270.0
@export var bob_amplitude = 5.0
@export var bob_speed = 4.0

@export var despawn_time = 5.0
var despawn_timer = 0.0

var is_on_ground = false
var time_passed = 0.0
var base_y = 0.0
var despawning = false

@onready var animated_sprite = $AnimatedSprite2D

func _ready() -> void:
	add_to_group("GrenadePickup")
	body_entered.connect(_on_body_entered)
	scale = Vector2(1.0, 1.0)
	# Play default animation
	if animated_sprite and animated_sprite.sprite_frames.has_animation("default"):
		animated_sprite.play("default")

func _physics_process(delta: float) -> void:
	if despawning:
		return
		
	if not is_on_ground:
		global_position.y += fall_speed * delta
		if global_position.y >= ground_y:
			global_position.y = ground_y
			is_on_ground = true
			base_y = ground_y
			despawn_timer = despawn_time
			
			# Squash effect upon landing
			scale = Vector2(1.3, 0.6)
			var t = create_tween()
			t.tween_property(self, "scale", Vector2(1.0, 1.0), 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	else:
		# Floating bobbing animation
		time_passed += delta
		global_position.y = base_y + sin(time_passed * bob_speed) * bob_amplitude
		
		# Countdown despawn timer
		despawn_timer -= delta
		if despawn_timer <= 0.0:
			fade_out_and_destroy()

func fade_out_and_destroy() -> void:
	despawning = true
	var t = create_tween()
	t.tween_property(self, "scale", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(self, "modulate:a", 0.0, 0.25)
	t.tween_callback(queue_free)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		if body.has_method("add_grenade"):
			var success = body.add_grenade()
			if success:
				# Spawn floating neon text "+1 Grenade"
				spawn_floating_text(body.global_position, "+1 GRENADE")
				queue_free()

func spawn_floating_text(pos: Vector2, text: String) -> void:
	var label = Label.new()
	label.text = text
	label.global_position = pos + Vector2(-40, -80)
	label.add_theme_color_override("font_color", Color.ORANGE)
	label.add_theme_font_size_override("font_size", 24)
	
	var font = load("res://Frightmare.otf")
	if font:
		label.add_theme_font_override("font", font)
		
	get_tree().current_scene.add_child(label)
	
	var tween = create_tween()
	tween.tween_property(label, "global_position:y", label.global_position.y - 60.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)
