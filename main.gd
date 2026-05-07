extends Node2D

@onready var ball = $Ball
@onready var keeper = $Keeper
@onready var label = $Label
@onready var goal = $Goal
@onready var camera = $Camera2D
@onready var goal_sound = $GoalSound
@onready var save_sound = $SaveSound
@onready var miss_sound = $MissSound

var ball_start
var keeper_start
var can_shoot = true
var score = 0
var shots = 0
var max_shots = 5
var game_over = false

const GRASS_COLOR = Color("#2d5a1b")
const GRASS_LIGHT = Color("#347a1f")
const LINE_COLOR = Color("#ffffff")
const POST_COLOR = Color("#f0f0f0")
const NET_COLOR = Color(1, 1, 1, 0.3)
const SHADOW_COLOR = Color(0, 0, 0, 0.25)

func _ready():
	ball_start = ball.position
	keeper_start = keeper.position
	goal.color = Color(0, 0, 0, 0)
	goal_sound.stream = create_tone(523.0, 0.5)
	save_sound.stream = create_tone(200.0, 0.4)
	miss_sound.stream = create_tone(150.0, 0.3)
	update_label()

func create_tone(frequency: float, duration: float) -> AudioStreamWAV:
	var sample_rate = 22050
	var samples = int(sample_rate * duration)
	var data = PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t = float(i) / sample_rate
		var fade = 1.0 - (float(i) / samples)
		var sample = int(sin(t * frequency * TAU) * 32767 * fade)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = data
	return stream

func update_label():
	var remaining = max_shots - shots
	label.text = "Click inside the goal to shoot\nScore: %s / %s  |  Penalties left: %s" % [score, shots, remaining]

func _draw():
	var goal_rect = get_goal_rect()

	# --- GRASS STRIPES ---
	var stripe_width = 60
	for i in range(60):
		var x = -200 + i * stripe_width
		var c = GRASS_COLOR if i % 2 == 0 else GRASS_LIGHT
		draw_rect(Rect2(x, -200, stripe_width, 1200), c)

	# --- PITCH MARKINGS ---
	var box_margin_x = 80
	var box_top = goal_rect.position.y - 20
	var box_bottom = goal_rect.position.y + goal_rect.size.y + 120
	var box_left = goal_rect.position.x - box_margin_x
	var box_right = goal_rect.position.x + goal_rect.size.x + box_margin_x
	draw_line(Vector2(box_left, box_top), Vector2(box_right, box_top), LINE_COLOR, 2)
	draw_line(Vector2(box_left, box_bottom), Vector2(box_right, box_bottom), LINE_COLOR, 2)
	draw_line(Vector2(box_left, box_top), Vector2(box_left, box_bottom), LINE_COLOR, 2)
	draw_line(Vector2(box_right, box_top), Vector2(box_right, box_bottom), LINE_COLOR, 2)

	# Penalty spot
	draw_circle(ball_start, 5, LINE_COLOR)

	# Penalty arc
	draw_arc(ball_start, 60, deg_to_rad(200), deg_to_rad(340), 32, LINE_COLOR, 2)

	# --- GOAL NET BACKGROUND ---
	draw_rect(goal_rect, Color(0.1, 0.1, 0.1, 0.6))

	# --- NET PATTERN ---
	var net_spacing = 18
	var x = goal_rect.position.x
	while x <= goal_rect.position.x + goal_rect.size.x:
		draw_line(Vector2(x, goal_rect.position.y), Vector2(x, goal_rect.position.y + goal_rect.size.y), NET_COLOR, 1)
		x += net_spacing
	var y = goal_rect.position.y
	while y <= goal_rect.position.y + goal_rect.size.y:
		draw_line(Vector2(goal_rect.position.x, y), Vector2(goal_rect.position.x + goal_rect.size.x, y), NET_COLOR, 1)
		y += net_spacing

	# --- GOAL POSTS ---
	var post_width = 6
	draw_rect(Rect2(goal_rect.position.x - post_width, goal_rect.position.y, post_width, goal_rect.size.y + post_width), POST_COLOR)
	draw_rect(Rect2(goal_rect.position.x + goal_rect.size.x, goal_rect.position.y, post_width, goal_rect.size.y + post_width), POST_COLOR)
	draw_rect(Rect2(goal_rect.position.x - post_width, goal_rect.position.y - post_width, goal_rect.size.x + post_width * 2, post_width), POST_COLOR)

	# --- BALL SHADOW ---
	draw_ellipse_shadow(ball.position + Vector2(4, 8), 14, 6)

func draw_ellipse_shadow(center: Vector2, rx: float, ry: float):
	var points = PackedVector2Array()
	for i in 32:
		var angle = (float(i) / 32) * TAU
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	draw_colored_polygon(points, SHADOW_COLOR)

func get_goal_rect() -> Rect2:
	return Rect2(goal.global_position, goal.get_rect().size)

func _input(event):
	if event is InputEventMouseButton and event.pressed:
		if game_over:
			restart_game()
			return
		if can_shoot:
			var world_position = get_global_mouse_position()
			shoot(world_position)

func shoot(target_position):
	can_shoot = false
	shots += 1

	# Check if click was outside goal — it's a miss
	if not get_goal_rect().has_point(target_position):
		miss_sound.play()
		# Still animate ball toward where they clicked
		var tween = create_tween()
		var control_point = (ball.position + target_position) / 2 + Vector2(0, -150)
		var start_pos = ball.position
		tween.tween_method(func(t: float):
			var a = start_pos.lerp(control_point, t)
			var b = control_point.lerp(target_position, t)
			ball.position = a.lerp(b, t)
			ball.rotation += 0.15
			queue_redraw()
		, 0.0, 1.0, 0.45)
		await tween.finished
		flash_label(Color.RED)
		label.text = "MISS! Score: %s / %s  |  Penalties left: %s" % [score, shots, max_shots - shots]
		await get_tree().create_timer(1.0).timeout
		if shots >= max_shots:
			end_game()
		else:
			can_shoot = true
			reset_round()
		return

	var keeper_target = choose_keeper_target(target_position)
	var dive_rotation = 0.0
	if keeper_target.x < keeper_start.x:
		dive_rotation = deg_to_rad(-20)
	elif keeper_target.x > keeper_start.x:
		dive_rotation = deg_to_rad(20)

	var tween = create_tween()
	var control_point = (ball.position + target_position) / 2 + Vector2(0, -150)
	var start_pos = ball.position
	tween.tween_method(func(t: float):
		var a = start_pos.lerp(control_point, t)
		var b = control_point.lerp(target_position, t)
		ball.position = a.lerp(b, t)
		ball.rotation += 0.15
		queue_redraw()
	, 0.0, 1.0, 0.45)
	tween.parallel().tween_property(keeper, "position", keeper_target, 0.5)
	tween.parallel().tween_property(keeper, "rotation", dive_rotation, 0.5)
	await tween.finished

	if ball.position.distance_to(keeper.position) < 85:
		save_sound.play()
		flash_label(Color.RED)
		label.text = "SAVED! Score: %s / %s  |  Penalties left: %s" % [score, shots, max_shots - shots]
		await screen_shake(4, 0.03)
	else:
		goal_sound.play()
		score += 1
		flash_label(Color.GREEN)
		label.text = "GOAL! Score: %s / %s  |  Penalties left: %s" % [score, shots, max_shots - shots]
		await screen_shake(10, 0.05)

	await get_tree().create_timer(1.0).timeout
	if shots >= max_shots:
		end_game()
	else:
		reset_round()

func end_game():
	game_over = true
	ball.visible = false
	keeper.visible = false
	var percentage = int((float(score) / max_shots) * 100)
	if score == max_shots:
		flash_label(Color.GREEN)
		label.text = "PERFECT! %s / %s scored!\nWorld class finisher!\n\nClick anywhere to play again" % [score, max_shots]
	elif score >= 4:
		flash_label(Color.GREEN)
		label.text = "GREAT! %s / %s scored (%s%%)\nExcellent shooting!\n\nClick anywhere to play again" % [score, max_shots, percentage]
	elif score >= 3:
		flash_label(Color.WHITE)
		label.text = "NOT BAD! %s / %s scored (%s%%)\nCould do better...\n\nClick anywhere to play again" % [score, max_shots, percentage]
	elif score >= 1:
		flash_label(Color.RED)
		label.text = "POOR! %s / %s scored (%s%%)\nThe keeper had your number!\n\nClick anywhere to play again" % [score, max_shots, percentage]
	else:
		flash_label(Color.RED)
		label.text = "AWFUL! %s / %s scored\nDid you even try?!\n\nClick anywhere to play again" % [score, max_shots]

func restart_game():
	score = 0
	shots = 0
	game_over = false
	ball.visible = true
	keeper.visible = true
	ball.position = ball_start
	keeper.position = keeper_start
	keeper.rotation = 0
	ball.rotation = 0
	can_shoot = true
	queue_redraw()
	update_label()

func choose_keeper_target(target_position):
	var left = Vector2(keeper_start.x - 80, keeper_start.y)
	var middle = Vector2(keeper_start.x, keeper_start.y)
	var right = Vector2(keeper_start.x + 80, keeper_start.y)
	var choices = [left, middle, right]
	if target_position.x < keeper_start.x - 60:
		choices.append(left)
		choices.append(left)
	elif target_position.x > keeper_start.x + 60:
		choices.append(right)
		choices.append(right)
	else:
		choices.append(middle)
		choices.append(middle)
	return choices.pick_random()

func flash_label(color: Color):
	label.modulate = color
	var t = create_tween()
	t.tween_property(label, "modulate", Color.WHITE, 0.6)

func screen_shake(strength: float, duration: float):
	for i in 10:
		camera.offset = Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
		await get_tree().create_timer(duration).timeout
	camera.offset = Vector2.ZERO

func reset_round():
	ball.position = ball_start
	keeper.position = keeper_start
	keeper.rotation = 0
	ball.rotation = 0
	can_shoot = true
	queue_redraw()
	update_label()
