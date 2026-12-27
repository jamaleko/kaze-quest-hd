extends Node2D

const SData = preload("res://SpriteData.gd")
const MTop = preload("res://MapTop.gd")
const MBot = preload("res://MapBot.gd")

const WALLS = [,
	[33, 46, 109, 62],
,
	[206, 36, 276, 52],
,
	[50, 44, 104, 106],
,
	[114, 54, 132, 68],
,
	[104, 78, 140, 92],
,
	[236, 114, 320, 136],
,
	[194, 148, 216, 164],
	[28, 152, 70, 180]
]

var player_pos := Vector2(160, 118)
var player_dir := Vector2.DOWN
var player_speed := 75.0
var anim_t := 0.0
var is_moving := false
var hp := 6
var max_hp := 6
var hurt_t := 0.0
var atk_t := 0.0
var score := 0

var sprites := {}
var map_top: ImageTexture
var map_bot: ImageTexture
var status_text := "Memuat..."
var mobs := []

var dpad_id := -1
var touch_dir := Vector2.ZERO
var btns := {}
var ui_font: Font
var sfx_player: AudioStreamPlayer
var sfx := {}

func _can_walk(p: Vector2) -> bool:
	var x1 := p.x - 5.0
	var y1 := p.y - 4.0
	var x2 := p.x + 5.0
	var y2 := p.y + 1.0
	for w in WALLS:
		if x1 < w[2] and x2 > w[0] and y1 < w[3] and y2 > w[1]:
			return false
	return true

func _make_sfx(f1: float, f2: float, dur: float, noise: float) -> AudioStreamSample:
	var rate := 11025
	var n := int(rate * dur)
	var data := PoolByteArray()
	data.resize(n * 2)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		ph += lerp(f1, f2, t) / float(rate)
		var sq := 1.0 if fmod(ph, 1.0) < 0.5 else -1.0
		var val := sq * (1.0 - noise) + (randf() * 2.0 - 1.0) * noise
		var amp := int(clamp(val * (1.0 - t) * 14000.0, -32000.0, 32000.0))
		data[i * 2] = amp & 0xFF
		data[i * 2 + 1] = (amp >> 8) & 0xFF
	var st := AudioStreamSample.new()
	st.format = AudioStreamSample.FORMAT_16_BITS
	st.mix_rate = rate
	st.data = data
	return st

func _play_sfx(k: String):
	if sfx_player != null and sfx.has(k):
		sfx_player.stream = sfx[k]
		sfx_player.play()

func _make_step_variant(src: Image, shift_left_leg: bool) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var out := Image.new()
	out.create(w, h, false, Image.FORMAT_RGBA8)
	out.blit_rect(src, Rect2(0, 0, w, h), Vector2.ZERO)
	out.lock()
	src.lock()
	var leg_top := int(h * 0.72)
	var x_start := 0 if shift_left_leg else (w / 2)
	var x_end := (w / 2) if shift_left_leg else w
	for y in range(leg_top, h):
		for x in range(x_start, x_end):
			var sy := y + 2
			var col := src.get_pixel(x, sy) if sy < h else Color(0, 0, 0, 0)
			out.set_pixel(x, y, col)
	src.unlock()
	out.unlock()
	return out

func _to_tex(im: Image) -> ImageTexture:
	var t := ImageTexture.new()
	t.create_from_image(im, 0)
	return t

func _add_flipped(key: String, src: Image):
	var fl := Image.new()
	fl.copy_from(src)
	fl.flip_x()
	sprites[key + "_l"] = _to_tex(fl)

func _decode_rgb(w: int, h: int, hex: String) -> ImageTexture:
	var img := Image.new()
	img.create(w, h, false, Image.FORMAT_RGB8)
	img.lock()
	var idx := 0
	for y in range(h):
		for x in range(w):
			var r := ("0x" + hex.substr(idx, 2)).hex_to_int()
			var g := ("0x" + hex.substr(idx + 2, 2)).hex_to_int()
			var b := ("0x" + hex.substr(idx + 4, 2)).hex_to_int()
			img.set_pixel(x, y, Color8(r, g, b))
			idx += 6
	img.unlock()
	return _to_tex(img)

func _load_assets():
	if MTop.HEX.length() >= MTop.W * MTop.H * 6 and MBot.HEX.length() >= MBot.W * MBot.H * 6:
		map_top = _decode_rgb(MTop.W, MTop.H, MTop.HEX)
		map_bot = _decode_rgb(MBot.W, MBot.H, MBot.HEX)

	if SData.HEX.length() < SData.W * SData.H * 8:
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
		["h_down", "h_down_w1", "h_side", "h_up"],
		["liz_idle", "liz_walk", "slime", "bat"]
	]
	var raw_cells := {}
	for r in range(2):
		for c in range(4):
			var cell := img.get_rect(Rect2(c * cw, r * ch, cw, ch))
			raw_cells[names[r][c]] = cell
			sprites[names[r][c]] = _to_tex(cell)

	sprites["h_down_w2"] = _to_tex(_make_step_variant(raw_cells["h_down"], false))
	var s_w1 := _make_step_variant(raw_cells["h_side"], true)
	var s_w2 := _make_step_variant(raw_cells["h_side"], false)
	sprites["h_side_w1"] = _to_tex(s_w1)
	sprites["h_side_w2"] = _to_tex(s_w2)
	_add_flipped("h_side", raw_cells["h_side"])
	_add_flipped("h_side_w1", s_w1)
	_add_flipped("h_side_w2", s_w2)
	sprites["h_up_w1"] = _to_tex(_make_step_variant(raw_cells["h_up"], true))
	sprites["h_up_w2"] = _to_tex(_make_step_variant(raw_cells["h_up"], false))
	_add_flipped("liz_idle", raw_cells["liz_idle"])
	_add_flipped("liz_walk", raw_cells["liz_walk"])

func _spawn_mobs():
	mobs = [
		{"type": "liz", "pos": Vector2(205, 86), "hp": 3, "spd": 26.0, "hit": 0.0, "dir": -1.0},
		{"type": "slime", "pos": Vector2(125, 132), "hp": 2, "spd": 20.0, "hit": 0.0, "dir": 1.0},
		{"type": "bat", "pos": Vector2(188, 52), "hp": 2, "spd": 32.0, "hit": 0.0, "dir": -1.0}
	]

func _ready():
	ui_font = Control.new().get_font("font")
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)
	sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	sfx["slash"] = _make_sfx(880.0, 220.0, 0.10, 0.55)
	sfx["hit"] = _make_sfx(300.0, 110.0, 0.11, 0.15)
	sfx["kill"] = _make_sfx(400.0, 75.0, 0.20, 0.45)
	sfx["hurt"] = _make_sfx(220.0, 75.0, 0.22, 0.10)
	btns["UP"] = Rect2(31, 113, 20, 20)
	btns["DOWN"] = Rect2(31, 153, 20, 20)
	btns["LEFT"] = Rect2(11, 133, 20, 20)
	btns["RIGHT"] = Rect2(51, 133, 20, 20)
	btns["A"] = Rect2(276, 134, 28, 28)
	_load_assets()
	_spawn_mobs()
func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()

func _attack():
	if atk_t > 0.0:
		return
	atk_t = 0.22
	_play_sfx("slash")
	var atk_pos := player_pos + player_dir * 16.0 + Vector2(0, -6)
	for m in mobs:
		if m["hp"] > 0 and m["pos"].distance_to(atk_pos) < 22.0:
			m["hp"] -= 1
			m["hit"] = 0.2
			var kb: Vector2 = m["pos"] + (m["pos"] - player_pos).normalized() * 12.0
			if _can_walk(kb):
				m["pos"] = kb
			if m["hp"] <= 0:
				score += 1
				_play_sfx("kill")
			else:
				_play_sfx("hit")

func _input(ev):
	if ev is InputEventScreenTouch and ev.pressed:
		if btns["A"].has_point(ev.position):
			_attack()
			return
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
	if atk_t > 0.0: atk_t = max(0.0, atk_t - delta)
	if hurt_t > 0.0: hurt_t = max(0.0, hurt_t - delta)

	var mv := touch_dir
	if Input.is_action_pressed("ui_up"): mv.y -= 1
	if Input.is_action_pressed("ui_down"): mv.y += 1
	if Input.is_action_pressed("ui_left"): mv.x -= 1
	if Input.is_action_pressed("ui_right"): mv.x += 1
	if Input.is_action_just_pressed("ui_accept"): _attack()

	is_moving = mv.length() > 0
	if is_moving:
		mv = mv.normalized()
		player_dir = mv
		var step := mv * player_speed * delta
		var nx := Vector2(clamp(player_pos.x + step.x, 36.0, 312.0), player_pos.y)
		if _can_walk(nx):
			player_pos.x = nx.x
		var ny := Vector2(player_pos.x, clamp(player_pos.y + step.y, 10.0, 174.0))
		if _can_walk(ny):
			player_pos.y = ny.y

	var alive := 0
	for m in mobs:
		if m["hp"] <= 0:
			continue
		alive += 1
		if m["hit"] > 0.0: m["hit"] = max(0.0, m["hit"] - delta)
		var to_p: Vector2 = player_pos - m["pos"]
		if to_p.length() < 105.0 and to_p.length() > 8.0:
			var mstep := to_p.normalized() * m["spd"] * delta
			var mnx := Vector2(clamp(m["pos"].x + mstep.x, 36.0, 312.0), m["pos"].y)
			if _can_walk(mnx):
				m["pos"].x = mnx.x
			var mny := Vector2(m["pos"].x, clamp(m["pos"].y + mstep.y, 10.0, 174.0))
			if _can_walk(mny):
				m["pos"].y = mny.y
			m["dir"] = -1.0 if mstep.x < 0 else 1.0
		if m["pos"].distance_to(player_pos) < 12.0 and hurt_t <= 0.0:
			hp = max(1, hp - 1)
			hurt_t = 0.8
			_play_sfx("hurt")

	if alive == 0:
		_spawn_mobs()
	status_text = "HP:" + str(hp) + "/" + str(max_hp) + "  KILL:" + str(score)
	update()

func _draw():
	if map_top != null and map_bot != null:
		draw_texture_rect(map_top, Rect2(0, 0, 320, 90), false)
		draw_texture_rect(map_bot, Rect2(0, 90, 320, 90), false)
	else:
		draw_rect(Rect2(0, 0, 320, 180), Color("2d5a27"))

	var phase := int(anim_t * 10.0) % 4
	for m in mobs:
		if m["hp"] <= 0:
			continue
		draw_rect(Rect2(m["pos"] + Vector2(-5, -2), Vector2(10, 3)), Color(0, 0, 0, 0.45))
		var mk: String = m["type"]
		if mk == "liz":
			mk = "liz_walk" if phase % 2 == 1 else "liz_idle"
			if m["dir"] < 0: mk += "_l"
		if sprites.has(mk):
			var mt: Texture = sprites[mk]
			var msz := mt.get_size() * 0.72
			var col := Color(1, 0.4, 0.4) if m["hit"] > 0.0 else Color.white
			draw_texture_rect(mt, Rect2(m["pos"].x - msz.x * 0.5, m["pos"].y - msz.y, msz.x, msz.y), false, col)

	draw_rect(Rect2(player_pos + Vector2(-6, -2), Vector2(12, 4)), Color(0, 0, 0, 0.45))
	var hk := "h_down"
	if abs(player_dir.x) > abs(player_dir.y):
		hk = "h_side_w1" if (is_moving and phase == 1) else ("h_side_w2" if (is_moving and phase == 3) else "h_side")
		if player_dir.x < 0: hk += "_l"
	elif player_dir.y < 0:
		hk = "h_up_w1" if (is_moving and phase == 1) else ("h_up_w2" if (is_moving and phase == 3) else "h_up")
	else:
		hk = "h_down_w1" if (is_moving and phase == 1) else ("h_down_w2" if (is_moving and phase == 3) else "h_down")

	if sprites.has(hk):
		var tex: Texture = sprites[hk]
		var sz := tex.get_size() * 0.75
		var pcol := Color(1, 0.5, 0.5, 0.7) if hurt_t > 0.0 else Color.white
		draw_texture_rect(tex, Rect2(player_pos.x - sz.x * 0.5, player_pos.y - sz.y, sz.x, sz.y), false, pcol)

	if atk_t > 0.0:
		var sp := player_pos + player_dir * 14.0 + Vector2(0, -8)
		draw_circle(sp, 9.0, Color(1, 1, 0.7, 0.65))

	for k in ["UP", "DOWN", "LEFT", "RIGHT", "A"]:
		draw_rect(btns[k], Color(1, 1, 1, 0.25))
		draw_rect(btns[k], Color(1, 1, 1, 0.6), false)

	draw_set_transform(Vector2(8, 14), 0.0, Vector2(0.55, 0.55))
	draw_string(ui_font, Vector2.ZERO, status_text, Color.white)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
