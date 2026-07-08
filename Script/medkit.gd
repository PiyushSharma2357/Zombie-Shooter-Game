extends Node2D

@export var fall_speed = 300.0
@export var ground_y = 270.0
@export var bob_amplitude = 6.0
@export var bob_speed = 3.5
@export var base_scale = Vector2(0.4, 0.4)

var is_on_ground = false
var time_passed = 0.0
var base_y = 0.0

@onready var pickedup_area = $PickedupArea
@onready var animated_sprite = $AnimatedSprite2D

func _ready() -> void:
	add_to_group("MedkitPickup")
	# Set initial size scale
	scale = base_scale
	
	# Programmatically connect Area2D body entry to avoid editor setup dependency
	pickedup_area.body_entered.connect(_on_body_entered)
	
	# Play medkit animation if available
	if animated_sprite and animated_sprite.sprite_frames.has_animation("medkit"):
		animated_sprite.play("medkit")

func _physics_process(delta: float) -> void:
	if not is_on_ground:
		global_position.y += fall_speed * delta
		if global_position.y >= ground_y:
			global_position.y = ground_y
			is_on_ground = true
			base_y = ground_y
			
			# Juicy visual squash effect upon landing, scaling relative to base_scale!
			scale = Vector2(base_scale.x * 1.3, base_scale.y * 0.7)
			var t = create_tween()
			t.tween_property(self, "scale", base_scale, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	else:
		# Premium floating bobbing micro-animation while idle on ground
		time_passed += delta
		global_position.y = base_y + sin(time_passed * bob_speed) * bob_amplitude

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		if "health" in body and "max_health" in body:
			# Prevent pickups if player is dead
			if "is_dead" in body and body.is_dead:
				return
				
			# Heal player (+3 health clamped to max)
			body.health = min(body.health + 3, body.max_health)
			
			# Flash player sprite green for feedback, binding the tween to the player body!
			if "animated_sprite_2d" in body and is_instance_valid(body.animated_sprite_2d):
				flash_green(body, body.animated_sprite_2d)
			
			# Spawn green "+3 HP" text floating up
			spawn_floating_heal(body.global_position, "+3 HP")
			
			# Destroy pickup
			queue_free()

func flash_green(body: Node2D, sprite: AnimatedSprite2D) -> void:
	sprite.modulate = Color.GREEN
	var t = body.create_tween()
	t.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func spawn_floating_heal(pos: Vector2, text: String) -> void:
	var label = Label.new()
	label.text = text
	label.global_position = pos + Vector2(-30, -80)
	
	# Style the label to match the retro arcade aesthetic
	label.add_theme_color_override("font_color", Color.GREEN)
	label.add_theme_font_size_override("font_size", 28)
	
	var font = load("res://Frightmare.otf")
	if font:
		label.add_theme_font_override("font", font)
		
	get_tree().current_scene.add_child(label)
	
	# Rise and fade out
	var tween = create_tween()
	tween.tween_property(label, "global_position:y", label.global_position.y - 70.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)
