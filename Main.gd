extends Node2D

const SData = preload("res://SpriteData.gd")

var player_pos := Vector2(160, 90)
var player_dir := Vector2.DOWN
var player_speed := 75.0
var anim_t := 0.0
var is_moving := false

var sprites := {}
var status_text := "Memuat sprite..."

var dpad_id := -1
var touch_dir := Vector2.ZERO
var btns := {}
var ui_font: Font

func _load_sprites_from_data():
	if SData.HEX.length() < SData.W * SData.H * 8:
		status_text = "INFO: Data Sprite Kosong"
		return
	var img := Image.new()
	img.create(SData.W, SData.H, false, Image.FORMAT_RGBA8)
	img.lock()
	var idx := 0
	var hex: String = SData.HEX
	for y in range(SData.H):
		for x in range(SData.W):
			var r := ("0x" + hex.substr(idx, 2)).hex_to_int()
			var g := ("0x" + hex.substr(idx + 2, 2)).hex_to_int()
			var b := ("0x" + hex.substr(idx + 4, 2)).hex_to_int()
			var a := ("0x" + hex.substr(idx + 6, 2)).hex_to_int()
			img.set_pixel(x, y, Color8(r, g, b, a))
			idx += 8
	img.unlock()

	var cw := SData.W / 4
	var ch := SData.H / 2
	var names := [
		["h_down", "h_walk", "h_side", "h_up"],
		["liz_idle", "liz_walk", "slime", "bat"]
	]
	for r in range(2):
		for c in range(4):
			var cell := img.get_rect(Rect2(c * cw, r * ch, cw, ch))
			var used := cell.get_used_rect()
			if used.size.x > 0 and used.size.y > 0:
				cell = cell.get_rect(used)
			var t := ImageTexture.new()
			t.create_from_image(cell, 0)
			sprites[names[r][c]] = t
	status_text = "OK: Sprite HD Aktif!"

func _ready():
	ui_font = Control.new().get_font("font")
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)
	btns["UP"] = Rect2(31, 113, 20, 20)
	btns["DOWN"] = Rect2(31, 153, 20, 20)
	btns["LEFT"] = Rect2(11, 133, 20, 20)
	btns["RIGHT"] = Rect2(51, 133, 20, 20)
	_load_sprites_from_data()

func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()

func _input(ev):
	if ev is InputEventScreenTouch and ev.pressed:
		var d := _dpad(ev.position)
		if d != Vector2.ZERO:
			dpad_id = ev.index
			touch_dir = d
	elif ev is InputEventScreenTouch and not ev.pressed and ev.index == dpad_id:
		dpad_id = -1
		touch_dir = Vector2.ZERO
	elif ev is InputEventScreenDrag and ev.index == dpad_id:
		touch_dir = _dpad(ev.position)

func _dpad(p: Vector2) -> Vector2:
	if btns["UP"].has_point(p): return Vector2.UP
	if btns["DOWN"].has_point(p): return Vector2.DOWN
	if btns["LEFT"].has_point(p): return Vector2.LEFT
	if btns["RIGHT"].has_point(p): return Vector2.RIGHT
	return Vector2.ZERO

func _process(delta):
	anim_t += delta
	var mv := touch_dir
	if Input.is_action_pressed("ui_up"): mv.y -= 1
	if Input.is_action_pressed("ui_down"): mv.y += 1
	if Input.is_action_pressed("ui_left"): mv.x -= 1
	if Input.is_action_pressed("ui_right"): mv.x += 1

	is_moving = mv.length() > 0
	if is_moving:
		mv = mv.normalized()
		player_dir = mv
		player_pos += mv * player_speed * delta
		player_pos.x = clamp(player_pos.x, 16.0, 304.0)
		player_pos.y = clamp(player_pos.y, 16.0, 164.0)
	update()

func _draw():
	draw_rect(Rect2(0, 0, 320, 180), Color("1e2430"))
	draw_rect(Rect2(player_pos + Vector2(-5, 6), Vector2(10, 3)), Color(0, 0, 0, 0.4))

	var step := int(anim_t * 8.0) % 2 == 1
	var hk := "h_down"
	var flip := false
	if abs(player_dir.x) > abs(player_dir.y):
		hk = "h_side"
		flip = player_dir.x < 0
	elif player_dir.y < 0:
		hk = "h_up"
	elif is_moving and step:
		hk = "h_walk"

	var bob := -1.0 if (is_moving and step) else 0.0
	if sprites.has(hk):
		var r := Rect2(player_pos.x + (11 if flip else -11), player_pos.y - 14 + bob, -22 if flip else 22, 24)
		draw_texture_rect(sprites[hk], r, false)
	else:
		draw_rect(Rect2(player_pos - Vector2(6, 8), Vector2(12, 16)), Color("38bdf8"))

	for k in ["UP", "DOWN", "LEFT", "RIGHT"]:
		draw_rect(btns[k], Color(1, 1, 1, 0.25))
		draw_rect(btns[k], Color(1, 1, 1, 0.6), false)

	draw_set_transform(Vector2(8, 14), 0.0, Vector2(0.55, 0.55))
	draw_string(ui_font, Vector2.ZERO, status_text, Color.white)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
