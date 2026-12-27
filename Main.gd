extends Node2D

const CELL_W = 32
const CELL_H = 32
const COLS = 4
const ROWS = 2

var tex_sheet: ImageTexture
var frames = []
var ui_font: Font
var player_pos = Vector2(160, 90)
var facing = "down"
var anim_timer = 0.0
var anim_frame = 0
var is_moving = false
var speed = 55.0

var touch_dir = Vector2.ZERO
var dpad_center = Vector2(54, 134)
var dpad_radius = 38.0

func _ready():
	var tmp = Control.new()
	ui_font = tmp.get_font("font")
	tmp.free()
	_build_textures()

func _build_textures():
	var img = Image.new()
	img.create(COLS * CELL_W, ROWS * CELL_H, false, Image.FORMAT_RGBA8)
	img.lock()
	var hex = SpriteData.HEX
	var idx = 0
	for y in range(ROWS * CELL_H):
		for x in range(COLS * CELL_W):
			var r = ("0x" + hex.substr(idx, 2)).hex_to_int()
			var g = ("0x" + hex.substr(idx + 2, 2)).hex_to_int()
			var b = ("0x" + hex.substr(idx + 4, 2)).hex_to_int()
			var a = ("0x" + hex.substr(idx + 6, 2)).hex_to_int()
			img.set_pixel(x, y, Color8(r, g, b, a))
			idx += 8
	img.unlock()

	tex_sheet = ImageTexture.new()
	tex_sheet.create_from_image(img, 0)

	for row in range(ROWS):
		for col in range(COLS):
			var at = AtlasTexture.new()
			at.atlas = tex_sheet
			at.region = Rect2(col * CELL_W, row * CELL_H, CELL_W, CELL_H)
			frames.append(at)

func _input(event):
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if event is InputEventScreenTouch and not event.pressed:
			touch_dir = Vector2.ZERO
			return
		var diff = event.position - dpad_center
		if diff.length() <= dpad_radius * 1.4:
			if abs(diff.x) > abs(diff.y):
				touch_dir = Vector2(sign(diff.x), 0)
			else:
				touch_dir = Vector2(0, sign(diff.y))
		else:
			touch_dir = Vector2.ZERO

func _process(delta):
	var dir = touch_dir
	if Input.is_action_pressed("ui_left"): dir.x = -1
	elif Input.is_action_pressed("ui_right"): dir.x = 1
	elif Input.is_action_pressed("ui_up"): dir.y = -1
	elif Input.is_action_pressed("ui_down"): dir.y = 1

	is_moving = dir.length() > 0
	if is_moving:
		dir = dir.normalized()
		player_pos += dir * speed * delta
		player_pos.x = clamp(player_pos.x, 16, 304)
		player_pos.y = clamp(player_pos.y, 28, 172)
		if abs(dir.x) > abs(dir.y):
			facing = "left" if dir.x < 0 else "right"
		else:
			facing = "up" if dir.y < 0 else "down"
		anim_timer += delta
		if anim_timer >= 0.14:
			anim_timer = 0.0
			anim_frame = (anim_frame + 1) % 4
	else:
		anim_frame = 0
		anim_timer = 0.0

	update()

func _draw():
	draw_rect(Rect2(0, 0, 320, 180), Color8(26, 32, 44))
	if ui_font != null:
		draw_string(ui_font, Vector2(12, 18), "OK: Bayangan & Arah Kiri Presisi", Color.white)

	var foot = player_pos.round()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(foot.x - 6, foot.y - 2, 12, 3), Color8(10, 12, 18, 150))

	var frame_idx = 0
	var flip_x = false
	if facing == "down":
		frame_idx = 0 if anim_frame % 2 == 0 else 1
	elif facing == "up":
		frame_idx = 2
	elif facing == "right":
		frame_idx = 3
		flip_x = false
	elif facing == "left":
		frame_idx = 3
		flip_x = true

	var bob_y = -1 if (is_moving and anim_frame % 2 == 1) else 0
	var sx = -1.0 if flip_x else 1.0
	draw_set_transform(Vector2(foot.x, foot.y + bob_y), 0.0, Vector2(sx, 1.0))
	if frames.size() > frame_idx:
		draw_texture(frames[frame_idx], Vector2(-CELL_W / 2, -CELL_H))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var btn = 18
	var c = dpad_center
	var col_btn = Color8(255, 255, 255, 70)
	draw_rect(Rect2(c.x - btn/2, c.y - btn*1.5, btn, btn), col_btn)
	draw_rect(Rect2(c.x - btn/2, c.y + btn*0.5, btn, btn), col_btn)
	draw_rect(Rect2(c.x - btn*1.5, c.y - btn/2, btn, btn), col_btn)
	draw_rect(Rect2(c.x + btn*0.5, c.y - btn/2, btn, btn), col_btn)
