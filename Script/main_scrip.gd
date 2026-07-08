extends Node2D

@export var enemy_scene: PackedScene  
var wild_zombie_scene = preload("res://Scenes/wild_zombie.tscn")
var medkit_scene = preload("res://Scenes/medkit.tscn")
var grenade_pickup_scene = preload("res://Scenes/grenade_pickup.tscn")

var grenade_ui_icons: Array = []

@export var grenade_spawn_chance = 0.08
@export var grenade_spawn_cooldown_min = 15.0
@export var grenade_spawn_cooldown_max = 35.0
var grenade_spawn_cooldown_timer = 0.0

@export var medkit_spawn_chance = 0.06
@export var medkit_spawn_cooldown = 25.0
var medkit_spawn_cooldown_timer = 0.0

# Spawning Difficulty Scaling Exports
@export var base_min_spawn_delay = 2.8
@export var base_max_spawn_delay = 4.8
@export var hardest_min_spawn_delay = 1.0
@export var hardest_max_spawn_delay = 2.0

@export var base_max_enemies = 3
@export var hardest_max_enemies = 10

@export var max_difficulty_score = 1200
@export var wild_zombie_score_threshold = 120.0

@export var base_wild_zombie_chance = 0.05
@export var hardest_wild_zombie_chance = 0.30

var spawn_timer = 1.5

# Scoring and Game States
var score = 0
var kills = 0
var high_score = 0

# HUD References
var hud: CanvasLayer
var score_label: Label
var kills_label: Label
var high_score_hud_label: Label

var game_over_panel: Panel
var final_score_label: Label
var kills_stat_label: Label
var high_score_label: Label
var new_record_label: Label
var restart_button: Button

const SAVE_PATH = "user://highscore.save"

func _ready() -> void:
	randomize()  # Ensures different random numbers every run
	high_score = load_high_score()
	setup_hud()
	
	# Stop the old Timer to prevent it interfering
	var timer = $Timer
	if is_instance_valid(timer):
		timer.stop()
		
	# Sync player initial grenades if player already loaded
	var player = get_tree().get_first_node_in_group("Player")
	if is_instance_valid(player) and "grenades_carried" in player:
		update_grenade_ui(player.grenades_carried)
		
	spawn_announcement_text("GET READY!")

func _physics_process(delta: float) -> void:
	# Decrement drop cooldowns
	if grenade_spawn_cooldown_timer > 0.0:
		grenade_spawn_cooldown_timer -= delta
	if medkit_spawn_cooldown_timer > 0.0:
		medkit_spawn_cooldown_timer -= delta

	# Continuous spawning logic with difficulty-scaling
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		var difficulty_factor = min(float(score) / float(max_difficulty_score), 1.0)
		
		# Limit active enemies to prevent overwhelming the player
		var active_enemies = get_tree().get_nodes_in_group("Enemy")
		var current_max_enemies = int(lerp(float(base_max_enemies), float(hardest_max_enemies), difficulty_factor))
		
		if active_enemies.size() < current_max_enemies:
			spawn_random_zombie(difficulty_factor)
			
		# Reset spawn timer based on difficulty-scaled delay limits
		var current_min = lerp(base_min_spawn_delay, hardest_min_spawn_delay, difficulty_factor)
		var current_max = lerp(base_max_spawn_delay, hardest_max_spawn_delay, difficulty_factor)
		spawn_timer = randf_range(current_min, current_max)

	# Keep developer command support
	if Input.is_action_just_pressed("ui_copy"):
		var enemy_instance = enemy_scene.instantiate()
		var random_x = randf_range(100.0, 200.0)
		enemy_instance.global_position = Vector2(random_x, 300)
		get_tree().current_scene.add_child(enemy_instance)

func spawn_random_zombie(difficulty_factor: float) -> void:
	var chosen_scene = enemy_scene
	if wild_zombie_scene and score >= wild_zombie_score_threshold:
		# Scale the wild zombie chance starting from the threshold point
		var denominator = max_difficulty_score - wild_zombie_score_threshold
		var wild_diff_factor = 0.0
		if denominator > 0.0:
			wild_diff_factor = min(float(score - wild_zombie_score_threshold) / float(denominator), 1.0)
		var current_wild_chance = lerp(base_wild_zombie_chance, hardest_wild_zombie_chance, wild_diff_factor)
		if randf() < current_wild_chance:
			chosen_scene = wild_zombie_scene
			
	if not chosen_scene:
		return
		
	var zombie_instance = chosen_scene.instantiate()
	var is_left = randf() < 0.5
	var spawn_x = randf_range(-700.0, -600.0) if is_left else randf_range(600.0, 700.0)
	
	zombie_instance.global_position = Vector2(spawn_x, 322)
	get_tree().current_scene.add_child(zombie_instance)

func _on_timer_timeout() -> void:
	# Safe fallback pass since the spawner is now driven by _physics_process
	pass

# --- SCORE & HIGH SCORE SYSTEM ---
func add_score(amount: int, spawn_pos: Vector2) -> void:
	score += amount
	kills += 1
	
	# Spawn power-ups on death (rarity, cooldowns, and active-limits)
	# 1. Grenade drop
	if grenade_spawn_cooldown_timer <= 0.0:
		var active_pickups = get_tree().get_nodes_in_group("GrenadePickup")
		if active_pickups.size() == 0:
			if randf() < grenade_spawn_chance:
				spawn_grenade_pickup(spawn_pos)
				grenade_spawn_cooldown_timer = randf_range(grenade_spawn_cooldown_min, grenade_spawn_cooldown_max)
				
	# 2. Medkit drop
	if medkit_spawn_cooldown_timer <= 0.0:
		var active_medkits = get_tree().get_nodes_in_group("MedkitPickup")
		if active_medkits.size() == 0:
			if randf() < medkit_spawn_chance:
				spawn_medkit_drop_at(spawn_pos)
				medkit_spawn_cooldown_timer = medkit_spawn_cooldown
	
	# Update HUD Labels
	if is_instance_valid(score_label):
		score_label.text = "Score: " + str(score)
		
		# Subtle pop animation on score change
		score_label.pivot_offset = score_label.size / 2.0
		score_label.scale = Vector2(1.2, 1.2)
		var t = create_tween()
		t.tween_property(score_label, "scale", Vector2(1.0, 1.0), 0.12)
		
	if is_instance_valid(kills_label):
		kills_label.text = "Zombies Killed: " + str(kills)

	# Live-update the High Score HUD if the player beats the record!
	if is_instance_valid(high_score_hud_label) and score > high_score:
		high_score_hud_label.text = "Best: " + str(score)
		
	# Balanced spawn timer scaling: starts at 2.2s, decreases gradually, clamps at 1.2s
	var level = int(score / 100)
	var new_wait_time = max(2.2 - (level * 0.12), 1.2)
	var timer = $Timer
	if is_instance_valid(timer):
		timer.wait_time = new_wait_time
		
	# Spawn visual floating score popups
	spawn_floating_score(spawn_pos, amount)

func spawn_floating_score(pos: Vector2, amount: int) -> void:
	var label = Label.new()
	label.text = "+" + str(amount)
	label.global_position = pos + Vector2(-20, -60)
	
	# Arcade font styling
	label.add_theme_color_override("font_color", Color.YELLOW)
	label.add_theme_font_size_override("font_size", 30)
	
	var font = load("res://Frightmare.otf")
	if font:
		label.add_theme_font_override("font", font)
		
	add_child(label)
	
	# Rise & Fade Out Tween
	var tween = create_tween()
	tween.tween_property(label, "global_position:y", label.global_position.y - 70.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)

func load_high_score() -> int:
	if FileAccess.file_exists(SAVE_PATH):
		var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if file:
			var val = file.get_32()
			file.close()
			return val
	return 0

func save_high_score(new_val: int) -> void:
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_32(new_val)
		file.close()

# --- HUD & GUI SETUP ---
func setup_hud() -> void:
	# CanvasLayer
	hud = CanvasLayer.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS # Crucial: Allows click detection even when paused!
	add_child(hud)

	# Grenade UI Container (Anchored to Top-Left)
	var grenade_container = HBoxContainer.new()
	grenade_container.position = Vector2(24, 24)
	grenade_container.add_theme_constant_override("separation", -25)
	hud.add_child(grenade_container)
	
	grenade_ui_icons.clear()
	
	var grenade_texture = load("res://icon.svg") # Fallback
	var grenade_scene_loaded = load("res://Scenes/grenade.tscn")
	if grenade_scene_loaded:
		var temp_grenade = grenade_scene_loaded.instantiate()
		if temp_grenade and temp_grenade.has_node("AnimatedSprite2D"):
			var sprite_node = temp_grenade.get_node("AnimatedSprite2D")
			if sprite_node.sprite_frames:
				var anim_name = "Grenade" if sprite_node.sprite_frames.has_animation("Grenade") else "default"
				if sprite_node.sprite_frames.has_animation(anim_name):
					var frame_count = sprite_node.sprite_frames.get_frame_count(anim_name)
					if frame_count > 0:
						var first_frame = sprite_node.sprite_frames.get_frame_texture(anim_name, 0)
						if first_frame:
							grenade_texture = first_frame
		if temp_grenade:
			temp_grenade.free()
			
	for i in range(3):
		var icon_wrapper = Control.new()
		icon_wrapper.custom_minimum_size = Vector2(60, 60)
		
		var icon = TextureRect.new()
		icon.texture = grenade_texture
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(60, 60)
		icon.size = Vector2(60, 60)
		icon.pivot_offset = Vector2(30, 30)
		icon_wrapper.add_child(icon)
		
		var bob_tween = create_tween().set_loops()
		bob_tween.tween_interval(i * 0.2)
		bob_tween.tween_property(icon, "position:y", -5.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		bob_tween.tween_property(icon, "position:y", 5.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		
		grenade_container.add_child(icon_wrapper)
		grenade_ui_icons.append(icon)



	# Score display Label (Anchored to Top-Right via Layout Offsets)
	score_label = Label.new()
	score_label.text = "Score: 0"
	score_label.anchor_left = 1.0
	score_label.anchor_right = 1.0
	score_label.offset_left = -350
	score_label.offset_right = -24
	score_label.offset_top = 24
	score_label.offset_bottom = 60
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.add_theme_color_override("font_color", Color.WHITE)
	score_label.add_theme_font_size_override("font_size", 28)
	hud.add_child(score_label)

	# Kills display Label (Anchored to Top-Right via Layout Offsets)
	kills_label = Label.new()
	kills_label.text = "Zombies Killed: 0"
	kills_label.anchor_left = 1.0
	kills_label.anchor_right = 1.0
	kills_label.offset_left = -350
	kills_label.offset_right = -24
	kills_label.offset_top = 64
	kills_label.offset_bottom = 100
	kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kills_label.add_theme_color_override("font_color", Color.LIGHT_CORAL)
	kills_label.add_theme_font_size_override("font_size", 22)
	hud.add_child(kills_label)

	# High Score display Label (Anchored to Top-Right via Layout Offsets)
	high_score_hud_label = Label.new()
	high_score_hud_label.text = "Best: " + str(high_score)
	high_score_hud_label.anchor_left = 1.0
	high_score_hud_label.anchor_right = 1.0
	high_score_hud_label.offset_left = -350
	high_score_hud_label.offset_right = -24
	high_score_hud_label.offset_top = 104
	high_score_hud_label.offset_bottom = 140
	high_score_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	high_score_hud_label.add_theme_color_override("font_color", Color.YELLOW)
	high_score_hud_label.add_theme_font_size_override("font_size", 22) 
	hud.add_child(high_score_hud_label)

	# Centered Game Over Panel
	game_over_panel = Panel.new()
	game_over_panel.visible = false
	game_over_panel.custom_minimum_size = Vector2(400, 350)
	
	# Mathematically center the panel perfectly in the viewport
	game_over_panel.anchor_left = 0.5
	game_over_panel.anchor_top = 0.5
	game_over_panel.anchor_right = 0.5
	game_over_panel.anchor_bottom = 0.5
	game_over_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	game_over_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	game_over_panel.position = Vector2(-200, -175)
	
	# Beautiful retro arcade bordered panel style
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.1, 0.1, 0.9)
	style.border_color = Color.RED
	style.set_border_width_all(4)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	game_over_panel.add_theme_stylebox_override("panel", style)
	hud.add_child(game_over_panel)

	# GAME OVER title
	var title = Label.new()
	title.text = "GAME OVER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 30)
	title.size = Vector2(400, 40)
	title.add_theme_color_override("font_color", Color.RED)
	title.add_theme_font_size_override("font_size", 42)
	game_over_panel.add_child(title)

	# Flashing Record Banner
	new_record_label = Label.new()
	new_record_label.text = "NEW HIGH SCORE!"
	new_record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	new_record_label.position = Vector2(0, 85)
	new_record_label.size = Vector2(400, 30)
	new_record_label.add_theme_color_override("font_color", Color.YELLOW)
	new_record_label.add_theme_font_size_override("font_size", 20)
	new_record_label.visible = false
	game_over_panel.add_child(new_record_label)

	# Final Score
	final_score_label = Label.new()
	final_score_label.text = "Final Score: 0"
	final_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	final_score_label.position = Vector2(0, 130)
	final_score_label.size = Vector2(400, 30)
	final_score_label.add_theme_color_override("font_color", Color.WHITE)
	final_score_label.add_theme_font_size_override("font_size", 24)
	game_over_panel.add_child(final_score_label)

	# Kills stat
	kills_stat_label = Label.new()
	kills_stat_label.text = "Zombies Killed: 0"
	kills_stat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kills_stat_label.position = Vector2(0, 170)
	kills_stat_label.size = Vector2(400, 30)
	kills_stat_label.add_theme_color_override("font_color", Color.WHITE)
	kills_stat_label.add_theme_font_size_override("font_size", 20)
	game_over_panel.add_child(kills_stat_label)

	# High score stat
	high_score_label = Label.new()
	high_score_label.text = "High Score: 0"
	high_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	high_score_label.position = Vector2(0, 210)
	high_score_label.size = Vector2(400, 30)
	high_score_label.add_theme_color_override("font_color", Color.YELLOW)
	high_score_label.add_theme_font_size_override("font_size", 20)
	game_over_panel.add_child(high_score_label)

	# Restart Button (Shifted left to accommodate Menu button)
	restart_button = Button.new()
	restart_button.text = "RESTART"
	restart_button.position = Vector2(25, 265)
	restart_button.size = Vector2(165, 50)
	restart_button.add_theme_font_size_override("font_size", 20)
	
	var btn_style_normal = StyleBoxFlat.new()
	btn_style_normal.bg_color = Color(0.6, 0.1, 0.1)
	btn_style_normal.corner_radius_top_left = 6
	btn_style_normal.corner_radius_top_right = 6
	btn_style_normal.corner_radius_bottom_left = 6
	btn_style_normal.corner_radius_bottom_right = 6
	restart_button.add_theme_stylebox_override("normal", btn_style_normal)
	
	var btn_style_hover = StyleBoxFlat.new()
	btn_style_hover.bg_color = Color(0.8, 0.1, 0.1)
	btn_style_hover.corner_radius_top_left = 6
	btn_style_hover.corner_radius_top_right = 6
	btn_style_hover.corner_radius_bottom_left = 6
	btn_style_hover.corner_radius_bottom_right = 6
	restart_button.add_theme_stylebox_override("hover", btn_style_hover)
	
	restart_button.pressed.connect(_on_restart_pressed)
	game_over_panel.add_child(restart_button)

	# Main Menu Button
	var menu_button = Button.new()
	menu_button.text = "MAIN MENU"
	menu_button.position = Vector2(210, 265)
	menu_button.size = Vector2(165, 50)
	menu_button.add_theme_font_size_override("font_size", 20)
	
	var btn_menu_normal = StyleBoxFlat.new()
	btn_menu_normal.bg_color = Color(0.12, 0.12, 0.14, 0.85)
	btn_menu_normal.border_width_left = 2
	btn_menu_normal.border_width_top = 2
	btn_menu_normal.border_width_right = 2
	btn_menu_normal.border_width_bottom = 2
	btn_menu_normal.border_color = Color(0.3, 0.3, 0.35, 1.0)
	btn_menu_normal.corner_radius_top_left = 6
	btn_menu_normal.corner_radius_top_right = 6
	btn_menu_normal.corner_radius_bottom_left = 6
	btn_menu_normal.corner_radius_bottom_right = 6
	menu_button.add_theme_stylebox_override("normal", btn_menu_normal)
	
	var btn_menu_hover = btn_menu_normal.duplicate()
	btn_menu_hover.bg_color = Color(0.2, 0.2, 0.24, 0.95)
	btn_menu_hover.border_color = Color.CYAN
	menu_button.add_theme_stylebox_override("hover", btn_menu_hover)
	
	menu_button.pressed.connect(_on_menu_pressed)
	game_over_panel.add_child(menu_button)

	# Apply custom font to all UI elements for visual polish
	var font = load("res://Frightmare.otf")
	if font:
		title.add_theme_font_override("font", font)
		new_record_label.add_theme_font_override("font", font)
		final_score_label.add_theme_font_override("font", font)
		kills_stat_label.add_theme_font_override("font", font)
		high_score_label.add_theme_font_override("font", font)
		restart_button.add_theme_font_override("font", font)
		menu_button.add_theme_font_override("font", font)
		score_label.add_theme_font_override("font", font)
		kills_label.add_theme_font_override("font", font)
		high_score_hud_label.add_theme_font_override("font", font)

# --- GAME STATE CONTROLLERS ---
func game_over() -> void:
	# Pause gameplay
	get_tree().paused = true
	
	var is_new_record = false
	if score > high_score:
		high_score = score
		save_high_score(high_score)
		is_new_record = true
	
	# Update HUD text
	final_score_label.text = "Final Score: " + str(score)
	kills_stat_label.text = "Zombies Killed: " + str(kills)
	high_score_label.text = "High Score: " + str(high_score)
	
	if is_new_record:
		new_record_label.visible = true
		
		# Create dynamic retro flash tween for the NEW RECORD banner!
		var flash_tween = create_tween().set_loops()
		flash_tween.tween_property(new_record_label, "modulate:a", 0.2, 0.45)
		flash_tween.tween_property(new_record_label, "modulate:a", 1.0, 0.45)
	else:
		new_record_label.visible = false
		
	# Reveal Panel
	game_over_panel.visible = true

func _on_restart_pressed() -> void:
	# Resume game and reload scene fully
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	# Resume game and transition back to Main Menu
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Scenes/main_menu.tscn")

func spawn_medkit_drop_at(pos: Vector2) -> void:
	if not medkit_scene:
		return
		
	var medkit = medkit_scene.instantiate()
	var spawn_x = clamp(pos.x, -500.0, 500.0)
	var spawn_y = -350.0
	
	medkit.global_position = Vector2(spawn_x, spawn_y)
	
	spawn_announcement_text("SUPPLY DROP INCOMING!")
	
	get_tree().current_scene.add_child(medkit)

func spawn_announcement_text(text: String) -> void:
	var label = Label.new()
	label.text = text
	label.size = Vector2(600, 40)
	# Center it horizontally on screen, above the middle
	label.global_position = Vector2(-300, -180)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	
	# Retro Cyan neon font style
	label.add_theme_color_override("font_color", Color.BLACK)
	label.add_theme_font_size_override("font_size", 30)
	
	var font = load("res://Frightmare.otf")
	if font:
		label.add_theme_font_override("font", font)
		
	get_tree().current_scene.add_child(label)
	
	# Nice juicy pulsing pop and fade out animation
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2(0.5, 0.5)
	
	var tween = create_tween()
	tween.tween_property(label, "scale", Vector2(1.2, 1.2), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector2(1.0, 1.0), 0.15)
	tween.tween_interval(1.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)

func update_grenade_ui(count: int) -> void:
	for i in range(3):
		if i < grenade_ui_icons.size() and is_instance_valid(grenade_ui_icons[i]):
			var icon = grenade_ui_icons[i]
			if i < count:
				# Scale up and fade in
				if icon.scale.x < 0.1 or icon.modulate.a < 0.5:
					icon.visible = true
					var t = create_tween()
					t.tween_property(icon, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					t.parallel().tween_property(icon, "modulate:a", 1.0, 0.25)
			else:
				# Scale down and fade out
				if icon.scale.x > 0.9 and icon.modulate.a > 0.5:
					var t = create_tween()
					t.tween_property(icon, "scale", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
					t.parallel().tween_property(icon, "modulate:a", 0.0, 0.25)

func spawn_grenade_pickup(pos: Vector2) -> void:
	if not grenade_pickup_scene:
		return
	var pickup = grenade_pickup_scene.instantiate()
	pickup.global_position = Vector2(pos.x, pos.y - 15.0)
	pickup.ground_y = 270.0 # Match floor level of medkits
	get_tree().current_scene.add_child(pickup)
