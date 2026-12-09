extends Node2D

const W := 720.0
const H := 1280.0
const GOAL_LEFT := 112.0
const GOAL_RIGHT := 608.0
const GOAL_TOP := 300.0
const GOAL_BOTTOM := 510.0
const BALL_START := Vector2(360.0, 1080.0)

var state := "menu"
var shots_taken := 0
var goals := 0
var saves := 0
var best_score := 0
var shot_result := ""
var result_timer := 0.0
var flight_time := 0.0
var flight_duration := 0.72
var ball_start := BALL_START
var ball_end := Vector2(360.0, 390.0)
var ball_control := Vector2(360.0, 620.0)
var ball_position := BALL_START
var ball_radius := 27.0
var keeper_x := 360.0
var keeper_target_x := 360.0
var keeper_dive := 0.0
var keeper_reach := 0.0
var swipe_origin := Vector2.ZERO
var swipe_current := Vector2.ZERO
var is_swiping := false
var rng := RandomNumberGenerator.new()
var shot_power := 0.0
var last_goal := false
var ball_trail: Array[Vector2] = []

func _ready() -> void:
	rng.randomize()
	var save_data := ConfigFile.new()
	if save_data.load("user://penalty_strike.cfg") == OK:
		best_score = int(save_data.get_value("stats", "best_score", 0))
	queue_redraw()

func _process(delta: float) -> void:
	if state == "flight":
		flight_time += delta
		var t := clampf(flight_time / flight_duration, 0.0, 1.0)
		var one_minus := 1.0 - t
		ball_position = one_minus * one_minus * ball_start + 2.0 * one_minus * t * ball_control + t * t * ball_end
		ball_radius = lerpf(27.0, 9.0, t)
		ball_trail.append(ball_position)
		if ball_trail.size() > 8:
			ball_trail.pop_front()
		keeper_dive = move_toward(keeper_dive, 1.0, delta * 3.8)
		keeper_x = lerpf(360.0, keeper_target_x, minf(t * 1.8, 1.0))
		if t >= 1.0:
			_finish_shot()
	elif state == "result":
		result_timer += delta
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_pointer_down(event.position)
		else:
			_pointer_up(event.position)
	elif event is InputEventScreenDrag:
		if is_swiping:
			swipe_current = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pointer_down(event.position)
		else:
			_pointer_up(event.position)
	elif event is InputEventMouseMotion and is_swiping:
		swipe_current = event.position

func _pointer_down(pos: Vector2) -> void:
	if state == "playing" and shots_taken < 5 and pos.y > 780.0 and not is_swiping:
		is_swiping = true
		swipe_origin = pos
		swipe_current = pos

func _pointer_up(pos: Vector2) -> void:
	if state == "menu":
		if Rect2(190, 760, 340, 100).has_point(pos):
			_start_game()
	elif state == "playing":
		if is_swiping:
			swipe_current = pos
			is_swiping = false
			_take_shot()
	elif state == "result":
		_next_shot()
	elif state == "finished":
		if Rect2(190, 790, 340, 100).has_point(pos):
			_start_game()
		elif Rect2(190, 910, 340, 82).has_point(pos):
			state = "menu"
			queue_redraw()

func _start_game() -> void:
	state = "playing"
	shots_taken = 0
	goals = 0
	saves = 0
	shot_result = ""
	keeper_x = 360.0
	keeper_target_x = 360.0
	keeper_dive = 0.0
	ball_position = BALL_START
	ball_radius = 27.0
	is_swiping = false

func _take_shot() -> void:
	var drag := swipe_current - swipe_origin
	if drag.length() < 35.0 or drag.y > -25.0:
		return
	shot_power = clampf(drag.length() / 560.0, 0.25, 1.0)
	var horizontal := clampf(drag.x / 260.0, -1.0, 1.0)
	var vertical := clampf(-drag.y / 500.0, 0.0, 1.0)
	var target_x := clampf(360.0 + horizontal * 245.0, GOAL_LEFT + 18.0, GOAL_RIGHT - 18.0)
	var target_y := lerpf(470.0, 320.0, maxf(vertical, shot_power * 0.45))
	# A short swipe still travels toward the goal; horizontal movement controls placement.
	ball_start = BALL_START
	ball_end = Vector2(target_x, target_y)
	ball_control = Vector2(360.0 + horizontal * 115.0, 690.0 - shot_power * 115.0)
	ball_position = ball_start
	ball_radius = 27.0
	ball_trail.clear()
	flight_time = 0.0
	flight_duration = lerpf(0.86, 0.58, shot_power)
	keeper_target_x = clampf(target_x + rng.randf_range(-115.0, 115.0), 175.0, 545.0)
	# The keeper occasionally reads the shot accurately, with a small reaction error.
	if rng.randf() < 0.22:
		keeper_target_x = clampf(target_x + rng.randf_range(-42.0, 42.0), 175.0, 545.0)
	keeper_dive = 0.0
	state = "flight"

func _finish_shot() -> void:
	var inside_goal := ball_end.x >= GOAL_LEFT + 12.0 and ball_end.x <= GOAL_RIGHT - 12.0 and ball_end.y >= GOAL_TOP + 10.0 and ball_end.y <= GOAL_BOTTOM - 8.0
	var keeper_covers := absf(ball_end.x - keeper_target_x) < (48.0 + shot_power * 18.0) and ball_end.y > 335.0
	if inside_goal and not keeper_covers:
		shot_result = "GOAL!"
		goals += 1
		last_goal = true
	elif inside_goal and keeper_covers:
		shot_result = "SAVED!"
		saves += 1
		last_goal = false
	else:
		shot_result = "MISS!"
		last_goal = false
	shots_taken += 1
	best_score = maxi(best_score, goals)
	var save_data := ConfigFile.new()
	save_data.set_value("stats", "best_score", best_score)
	save_data.save("user://penalty_strike.cfg")
	state = "result"
	result_timer = 0.0

func _next_shot() -> void:
	if shots_taken >= 5:
		state = "finished"
	else:
		state = "playing"
		shot_result = ""
		ball_position = BALL_START
		ball_radius = 27.0
		keeper_x = 360.0
		keeper_target_x = 360.0
		keeper_dive = 0.0
		is_swiping = false

func _draw() -> void:
	if state == "menu":
		_draw_menu()
	else:
		_draw_pitch()
		_draw_scoreboard()
		_draw_goal()
		_draw_keeper()
		_draw_striker()
		_draw_ball_trail()
		_draw_ball()
		if state == "playing":
			_draw_shot_hint()
			if is_swiping:
				draw_line(swipe_origin, swipe_current, Color(1.0, 0.88, 0.35, 0.9), 7.0, true)
				draw_circle(swipe_current, 10.0, Color(1.0, 0.88, 0.35, 0.9))
		elif state == "flight":
			pass
		elif state == "result":
			_draw_result()
		elif state == "finished":
			_draw_finished()

func _draw_menu() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("#081a22"))
	_draw_stadium_upper()
	draw_polygon(PackedVector2Array([Vector2(0, 520), Vector2(720, 520), Vector2(720, 1280), Vector2(0, 1280)]), PackedColorArray([Color("#1e603c"), Color("#1e603c"), Color("#123d2b"), Color("#123d2b")]))
	draw_string(ThemeDB.fallback_font, Vector2(360, 610), "PENALTY", HORIZONTAL_ALIGNMENT_CENTER, -1, 76, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(360, 680), "STRIKE  2D", HORIZONTAL_ALIGNMENT_CENTER, -1, 40, Color("#d9edda"))
	draw_string(ThemeDB.fallback_font, Vector2(360, 730), "REALISTIC PENALTY SHOOTOUT", HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color("#b8c9c1"))
	_draw_button(Rect2(190, 760, 340, 100), "PLAY")
	draw_string(ThemeDB.fallback_font, Vector2(360, 930), "5 SHOTS  •  ONE WINNER", HORIZONTAL_ALIGNMENT_CENTER, -1, 21, Color("#d9edda"))
	draw_string(ThemeDB.fallback_font, Vector2(360, 1190), "SWIPE UP TO SHOOT", HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color("#b8c9c1"))

func _draw_stadium_upper() -> void:
	draw_rect(Rect2(0, 0, W, 540), Color("#101e29"))
	for row in range(7):
		var y := 75.0 + row * 48.0
		var shade := 0.10 + float(row) * 0.018
		draw_rect(Rect2(0, y, W, 35), Color(0.16 + shade, 0.22 + shade, 0.27 + shade, 1.0))
		for col in range(22):
			var x := 14.0 + col * 33.0 + (row % 2) * 12.0
			var shirt := [Color("#e5e1d0"), Color("#bd4c3e"), Color("#3d8baf"), Color("#e0b64e"), Color("#557b59")][(col + row * 3) % 5]
			draw_circle(Vector2(x, y + 11), 5.0, Color("#d2b29a"))
			draw_rect(Rect2(x - 5, y + 16, 10, 13), shirt)
	draw_rect(Rect2(0, 420, W, 18), Color("#263d45"))
	for x in range(35, 720, 95):
		draw_rect(Rect2(x, 25, 3, 420), Color(0.8, 0.88, 0.92, 0.10))
		draw_circle(Vector2(x + 1, 28), 11, Color(1, 0.95, 0.75, 0.13))

func _draw_pitch() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("#0b1820"))
	_draw_stadium_upper()
	draw_polygon(PackedVector2Array([Vector2(0, 455), Vector2(720, 455), Vector2(720, 1280), Vector2(0, 1280)]), PackedColorArray([Color("#287447"), Color("#287447"), Color("#174d32"), Color("#174d32")]))
	# Alternating mowing bands add depth to the pitch.
	for i in range(8):
		var y1 := 500.0 + i * 100.0
		var y2 := y1 + 100.0
		var c := Color(0.12, 0.35, 0.22, 0.12) if i % 2 == 0 else Color(0.72, 0.88, 0.66, 0.035)
		draw_polygon(PackedVector2Array([Vector2(0, y1), Vector2(720, y1), Vector2(720, y2), Vector2(0, y2)]), PackedColorArray([c, c, c, c]))
	# Penalty area and spot perspective lines.
	draw_line(Vector2(110, 520), Vector2(610, 520), Color(0.88, 0.95, 0.87, 0.72), 3.0)
	draw_line(Vector2(110, 520), Vector2(55, 760), Color(0.88, 0.95, 0.87, 0.72), 3.0)
	draw_line(Vector2(610, 520), Vector2(665, 760), Color(0.88, 0.95, 0.87, 0.72), 3.0)
	draw_arc(Vector2(360, 860), 180, PI, TAU, 48, Color(0.88, 0.95, 0.87, 0.48), 2.0)
	draw_circle(Vector2(360, 1020), 4.0, Color("#f3f5e9"))
	# Grass texture.
	for i in range(95):
		var x := float((i * 83) % 720)
		var y := 545.0 + float((i * 137) % 700)
		draw_line(Vector2(x, y), Vector2(x + 10, y - 2), Color(0.8, 0.95, 0.75, 0.08), 1.0)

func _draw_scoreboard() -> void:
	draw_rect(Rect2(24, 22, 672, 104), Color(0.025, 0.06, 0.075, 0.86), true, 18.0)
	draw_string(ThemeDB.fallback_font, Vector2(55, 62), "PENALTY SHOOTOUT", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#d9e8e0"))
	draw_string(ThemeDB.fallback_font, Vector2(55, 101), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#9eb8ab"))
	draw_string(ThemeDB.fallback_font, Vector2(360, 100), str(goals) + "  -  " + str(saves), HORIZONTAL_ALIGNMENT_CENTER, -1, 34, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(665, 62), "SHOT", HORIZONTAL_ALIGNMENT_RIGHT, -1, 16, Color("#9eb8ab"))
	var displayed_shot := shots_taken + 1 if state == "playing" or state == "flight" else shots_taken
	draw_string(ThemeDB.fallback_font, Vector2(665, 101), str(mini(displayed_shot, 5)) + "/5", HORIZONTAL_ALIGNMENT_RIGHT, -1, 22, Color.WHITE)
	for i in range(5):
		var c := Color("#e7c45a") if i < goals else Color("#6e8278")
		draw_circle(Vector2(286 + i * 37, 138), 7, c)

func _draw_goal() -> void:
	# Goal shadow and net backing.
	draw_polygon(PackedVector2Array([Vector2(105, 300), Vector2(615, 300), Vector2(590, 500), Vector2(130, 500)]), PackedColorArray([Color("#dce5df", 0.10)]))
	for x in range(130, 600, 25):
		draw_line(Vector2(x, 306), Vector2(360 + (x - 360) * 0.91, 493), Color(0.86, 0.93, 0.89, 0.23), 1.0)
	for y in range(325, 500, 24):
		var inset := float(y - 300) * 0.12
		draw_line(Vector2(112 + inset, y), Vector2(608 - inset, y), Color(0.86, 0.93, 0.89, 0.22), 1.0)
	# Goal posts with subtle highlights.
	draw_line(Vector2(112, 300), Vector2(608, 300), Color("#f7f8f0"), 13.0, true)
	draw_line(Vector2(112, 300), Vector2(130, 510), Color("#f7f8f0"), 13.0, true)
	draw_line(Vector2(608, 300), Vector2(590, 510), Color("#f7f8f0"), 13.0, true)
	draw_line(Vector2(112, 293), Vector2(608, 293), Color("#ffffff"), 3.0, true)
	draw_line(Vector2(112, 300), Vector2(130, 510), Color(0.65, 0.69, 0.66, 0.8), 2.0)
	draw_line(Vector2(608, 300), Vector2(590, 510), Color(0.65, 0.69, 0.66, 0.8), 2.0)
	draw_line(Vector2(112, 300), Vector2(608, 300), Color("#f5f5ee"), 12.0, true)

func _draw_keeper() -> void:
	var dive_x := (keeper_x - 360.0) * keeper_dive
	var lean := signf(dive_x)
	var base := Vector2(360.0 + dive_x, 438.0 - absf(dive_x) * 0.12)
	var body_w := 42.0
	# Keeper shadow.
	draw_ellipse(base + Vector2(0, 43), Vector2(52, 12), Color(0.02, 0.04, 0.03, 0.35))
	# Legs and boots.
	draw_line(base + Vector2(-10, 20), base + Vector2(-22 - lean * 12, 56), Color("#182b39"), 17.0, true)
	draw_line(base + Vector2(10, 20), base + Vector2(23 - lean * 8, 56), Color("#182b39"), 17.0, true)
	draw_line(base + Vector2(-22 - lean * 12, 56), base + Vector2(-33 - lean * 12, 60), Color("#e7e8df"), 11.0, true)
	draw_line(base + Vector2(23 - lean * 8, 56), base + Vector2(34 - lean * 8, 60), Color("#e7e8df"), 11.0, true)
	# Torso.
	draw_polygon(PackedVector2Array([base + Vector2(-body_w, -33), base + Vector2(body_w, -33), base + Vector2(28, 24), base + Vector2(-28, 24)]), PackedColorArray([Color("#e6a928"), Color("#c98218"), Color("#b86a14"), Color("#e09a20")]))
	draw_line(base + Vector2(-30, -23), base + Vector2(-62 - lean * 35 * keeper_dive, -2 - keeper_dive * 28), Color("#d69a20"), 17.0, true)
	draw_line(base + Vector2(30, -23), base + Vector2(62 - lean * 35 * keeper_dive, -2 - keeper_dive * 28), Color("#d69a20"), 17.0, true)
	# Gloves.
	draw_circle(base + Vector2(-66 - lean * 35 * keeper_dive, -5 - keeper_dive * 28), 15, Color("#f4f1e7"))
	draw_circle(base + Vector2(66 - lean * 35 * keeper_dive, -5 - keeper_dive * 28), 15, Color("#f4f1e7"))
	# Head and hair.
	draw_circle(base + Vector2(0, -55), 20, Color("#a96f4d"))
	draw_arc(base + Vector2(0, -58), 20, PI, TAU, 24, Color("#28221f"), 8.0)
	draw_rect(Rect2(base.x - 26, base.y - 39, 52, 7), Color("#f5e8c7"))

func _draw_ball() -> void:
	draw_ellipse(ball_position + Vector2(5, ball_radius * 0.82), Vector2(ball_radius * 1.12, ball_radius * 0.32), Color(0.02, 0.04, 0.025, 0.30))
	draw_circle(ball_position, ball_radius, Color("#f4f3e9"))
	draw_arc(ball_position, ball_radius - 1.0, 0.0, TAU, 36, Color("#9ca7a0"), maxf(1.0, ball_radius * 0.055))
	var r := ball_radius * 0.34
	var pent := PackedVector2Array()
	for i in range(5):
		var a := -PI / 2.0 + TAU * float(i) / 5.0
		pent.append(ball_position + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pent, Color("#202a2d"))
	for i in range(5):
		var a := -PI / 2.0 + TAU * float(i) / 5.0
		var p := ball_position + Vector2(cos(a), sin(a)) * r * 1.85
		draw_circle(p, ball_radius * 0.105, Color("#202a2d"))
	draw_circle(ball_position + Vector2(-ball_radius * 0.28, -ball_radius * 0.30), ball_radius * 0.16, Color(1, 1, 1, 0.72))

func _draw_striker() -> void:
	# A cropped player silhouette frames the ball from the shooter's viewpoint.
	draw_ellipse(Vector2(360, 1270), Vector2(125, 22), Color(0.015, 0.04, 0.025, 0.32))
	draw_polygon(PackedVector2Array([Vector2(270, 1240), Vector2(450, 1240), Vector2(475, 1280), Vector2(245, 1280)]), PackedColorArray([Color("#172631"), Color("#172631"), Color("#101b24"), Color("#101b24")]))
	draw_line(Vector2(315, 1242), Vector2(337, 1134), Color("#d9d9d0"), 23.0, true)
	draw_line(Vector2(405, 1242), Vector2(388, 1134), Color("#d9d9d0"), 23.0, true)
	draw_line(Vector2(337, 1134), Vector2(322, 1126), Color("#202b31"), 17.0, true)
	draw_line(Vector2(388, 1134), Vector2(405, 1126), Color("#202b31"), 17.0, true)
	draw_line(Vector2(316, 1240), Vector2(310, 1278), Color("#1c2931"), 20.0, true)
	draw_line(Vector2(406, 1240), Vector2(412, 1278), Color("#1c2931"), 20.0, true)

func _draw_ball_trail() -> void:
	for i in range(ball_trail.size()):
		var strength := float(i + 1) / float(ball_trail.size() + 1)
		draw_circle(ball_trail[i], lerpf(3.0, 8.0, strength), Color(1.0, 0.96, 0.78, strength * 0.22))

func _draw_shot_hint() -> void:
	draw_string(ThemeDB.fallback_font, Vector2(360, 1170), "SWIPE FROM THE BALL TOWARD YOUR TARGET", HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color("#e5f0e5"))
	draw_string(ThemeDB.fallback_font, Vector2(360, 1200), "LONGER SWIPE = MORE POWER", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color("#b8d1bd"))

func _draw_result() -> void:
	draw_rect(Rect2(70, 700, 580, 260), Color(0.015, 0.045, 0.055, 0.88), true, 24.0)
	var color := Color("#8ee5a0") if shot_result == "GOAL!" else Color("#f3cb69") if shot_result == "SAVED!" else Color("#f08a75")
	draw_string(ThemeDB.fallback_font, Vector2(360, 790), shot_result, HORIZONTAL_ALIGNMENT_CENTER, -1, 58, color)
	draw_string(ThemeDB.fallback_font, Vector2(360, 850), "SCORE  " + str(goals) + "  /  5", HORIZONTAL_ALIGNMENT_CENTER, -1, 25, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(360, 915), "TAP TO CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, -1, 19, Color("#d2e0d7"))

func _draw_finished() -> void:
	draw_rect(Rect2(60, 620, 600, 440), Color(0.015, 0.045, 0.055, 0.92), true, 26.0)
	var heading := "VICTORY!" if goals >= 3 else "GOOD TRY!"
	var color := Color("#8ee5a0") if goals >= 3 else Color("#f3cb69")
	draw_string(ThemeDB.fallback_font, Vector2(360, 735), heading, HORIZONTAL_ALIGNMENT_CENTER, -1, 58, color)
	draw_string(ThemeDB.fallback_font, Vector2(360, 810), "YOUR SCORE", HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color("#b7c9bf"))
	draw_string(ThemeDB.fallback_font, Vector2(360, 875), str(goals) + " / 5", HORIZONTAL_ALIGNMENT_CENTER, -1, 64, Color.WHITE)
	_draw_button(Rect2(190, 910, 340, 82), "PLAY AGAIN")
	draw_string(ThemeDB.fallback_font, Vector2(360, 1030), "BEST  " + str(best_score), HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color("#d9e8e0"))

func _draw_button(rect: Rect2, label: String) -> void:
	draw_rect(rect, Color("#d8a83d"), true, 18.0)
	draw_rect(rect, Color("#f1d17a"), false, 3.0, true, 18.0)
	draw_string(ThemeDB.fallback_font, Vector2(rect.position.x + rect.size.x / 2.0, rect.position.y + rect.size.y / 2.0 + 12.0), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 31, Color("#14241e"))

func draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(32):
		var a := TAU * float(i) / 32.0
		points.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(points, color)
