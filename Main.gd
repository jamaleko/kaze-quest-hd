extends Node2D

var player_pos := Vector2(158, 118)
var player_dir := Vector2.DOWN
var player_speed := 72.0
var player_hp := 6
var max_hp := 6
var invuln_timer := 0.0
var attack_timer := 0.0
var arrows := 15
var anim_t := 0.0
var is_moving := false

var enemies := []
var projectiles := []
var walls := [
	Rect2(0, 0, 166, 44), Rect2(204, 0, 116, 44),
	Rect2(246, 44, 74, 24), Rect2(226, 116, 94, 64),
	Rect2(0, 146, 114, 34), Rect2(0, 0, 12, 180),
	Rect2(308, 0, 12, 180), Rect2(44, 54, 28, 44),
	Rect2(80, 92, 34, 14), Rect2(138, 66, 16, 22)
]

var tex_bg: Texture
var sprites := {}
var tex_heart: Texture

var sfx: AudioStreamPlayer
var bgm: AudioStreamPlayer
var snd_slash: AudioStream
var snd_hit: AudioStream
var snd_kill: AudioStream
var snd_hurt: AudioStream

var dpad_id := -1
var touch_dir := Vector2.ZERO
var btns := {}

func _load_img(path: String) -> Image:
	var img := Image.new()
	if img.load(path) == OK:
		return img
	var res = load(path)
	if res is Texture:
		return res.get_data()
	return null

func _build_textures():
	var bg_img := _load_img("res://assets/map_grassland.png")
	if bg_img:
		bg_img.resize(320, 180, Image.INTERPOLATE_NEAREST)
		var t := ImageTexture.new()
		t.create_from_image(bg_img, 0)
		tex_bg = t

	var sheet := _load_img("res://assets/sprites_sheet.png")
	if sheet:
		sheet.convert(Image.FORMAT_RGBA8)
		var W := sheet.get_width()
		var H := sheet.get_height()
		var cw := W / 4
		var ch := H / 2
		var names := [
			["h_down", "h_walk", "h_side", "h_up"],
			["liz_idle", "liz_walk", "slime", "bat"]
		]
		for r in range(2):
			for c in range(4):
				var cell := sheet.get_rect(Rect2(c * cw, r * ch, cw, ch))
				cell.lock()
				for y in range(ch):
					for x in range(cw):
						var col := cell.get_pixel(x, y)
						if col.r > 0.65 and col.b > 0.65 and col.g < 0.45:
							cell.set_pixel(x, y, Color(0, 0, 0, 0))
				cell.unlock()
				var used := cell.get_used_rect()
				if used.size.x > 0 and used.size.y > 0:
					cell = cell.get_rect(used)
				var st := ImageTexture.new()
				st.create_from_image(cell, 0)
				sprites[names[r][c]] = st

func _ready():
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)
	_build_textures()
	_make_heart_tex()
	_setup_audio()
	_spawn_mobs()
	btns["UP"] = Rect2(31, 113, 20, 20)
	btns["DOWN"] = Rect2(31, 153, 20, 20)
	btns["LEFT"] = Rect2(11, 133, 20, 20)
	btns["RIGHT"] = Rect2(51, 133, 20, 20)
	btns["ATK"] = Rect2(276, 134, 30, 30)
	btns["BOW"] = Rect2(238, 140, 26, 26)

func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_GO_BACK_REQUEST: get_tree().quit()

func _make_heart_tex():
	var g = [".OO..OO.", "ORROORRO", "ORLRRRRO", "ORRRRRRO", ".ORRRRO.", "..ORRO..", "...OO...", "........"]
	var pal = {"O": Color("24141c"), "R": Color("f02e48"), "L": Color("ff8596")}
	var img = Image.new()
	img.create(8, 8, false, Image.FORMAT_RGBA8)
	img.lock()
	for y in range(8):
		for x in range(8):
			var c = g[y][x]
			img.set_pixel(x, y, pal[c] if pal.has(c) else Color(0, 0, 0, 0))
	img.unlock()
	var t = ImageTexture.new()
	t.create_from_image(img, 0)
	tex_heart = t

func _setup_audio():
	sfx = AudioStreamPlayer.new(); add_child(sfx)
	bgm = AudioStreamPlayer.new(); add_child(bgm)
	if ResourceLoader.exists("res://slash.wav"): snd_slash = load("res://slash.wav")
	if ResourceLoader.exists("res://hit.wav"): snd_hit = load("res://hit.wav")
	if ResourceLoader.exists("res://kill.wav"): snd_kill = load("res://kill.wav")
	if ResourceLoader.exists("res://hurt.wav"): snd_hurt = load("res://hurt.wav")
	if ResourceLoader.exists("res://bgm.wav"):
		var b = load("res://bgm.wav")
		if b is AudioStreamSample:
			b.loop_mode = AudioStreamSample.LOOP_FORWARD
			b.loop_end = int(b.get_length() * b.mix_rate)
		bgm.stream = b; bgm.play()

func _play(s: AudioStream):
	if sfx and s: sfx.stream = s; sfx.play()

func _spawn_mobs():
	enemies.clear()
	enemies.append({"pos": Vector2(214, 72), "type": 0, "hp": 4, "hit": 0.0, "cd": 1.8})
	enemies.append({"pos": Vector2(186, 36), "type": 1, "hp": 2, "hit": 0.0, "cd": 9.0})
	enemies.append({"pos": Vector2(264, 92), "type": 2, "hp": 3, "hit": 0.0, "cd": 2.5})

func _input(ev):
	if ev is InputEventKey and ev.pressed and (ev.scancode == KEY_BACK or ev.scancode == 16777217): get_tree().quit()
	if ev is InputEventScreenTouch and ev.pressed:
		var p = ev.position
		if btns["ATK"].has_point(p) and attack_timer <= 0: _attack()
		elif btns["BOW"].has_point(p) and arrows > 0:
			arrows -= 1; _play(snd_slash)
			projectiles.append({"pos": player_pos + player_dir * 8.0, "vel": player_dir * 165.0, "p": true})
		elif _dpad(p) != Vector2.ZERO:
			dpad_id = ev.index; touch_dir = _dpad(p)
	elif ev is InputEventScreenTouch and not ev.pressed and ev.index == dpad_id:
		dpad_id = -1; touch_dir = Vector2.ZERO
	elif ev is InputEventScreenDrag and ev.index == dpad_id:
		touch_dir = _dpad(ev.position)

func _dpad(p: Vector2) -> Vector2:
	if btns["UP"].has_point(p): return Vector2.UP
	if btns["DOWN"].has_point(p): return Vector2.DOWN
	if btns["LEFT"].has_point(p): return Vector2.LEFT
	if btns["RIGHT"].has_point(p): return Vector2.RIGHT
	return Vector2.ZERO

func _attack():
	attack_timer = 0.2
	var box = Rect2(player_pos + player_dir * 13.0 - Vector2(9, 9), Vector2(18, 18))
	var hit := false; var kill := false
	for i in range(enemies.size() - 1, -1, -1):
		var e = enemies[i]
		if box.intersects(Rect2(e["pos"] - Vector2(9, 9), Vector2(18, 18))):
			hit = true; e["hp"] -= 1; e["hit"] = 0.2
			var kp = e["pos"] + player_dir * 14.0
			if not _wall(kp): e["pos"] = kp
			if e["hp"] <= 0: kill = true; enemies.remove(i)
	if kill: _play(snd_kill)
	elif hit: _play(snd_hit)
	else: _play(snd_slash)
	if enemies.empty(): _spawn_mobs()

func _wall(pos: Vector2) -> bool:
	var r = Rect2(pos - Vector2(5, 5), Vector2(10, 10))
	for w in walls:
		if r.intersects(w): return true
	return false

func _process(delta):
	anim_t += delta
	if attack_timer > 0: attack_timer -= delta
	if invuln_timer > 0: invuln_timer -= delta
	var mv = touch_dir
	if Input.is_action_pressed("ui_up"): mv.y -= 1
	if Input.is_action_pressed("ui_down"): mv.y += 1
	if Input.is_action_pressed("ui_left"): mv.x -= 1
	if Input.is_action_pressed("ui_right"): mv.x += 1
	is_moving = mv.length() > 0
	if is_moving:
		mv = mv.normalized(); player_dir = mv
		var np = player_pos + mv * player_speed * delta
		if not _wall(np): player_pos = np

	for i in range(projectiles.size() - 1, -1, -1):
		var pr = projectiles[i]; pr["pos"] += pr["vel"] * delta
		if _wall(pr["pos"]): projectiles.remove(i); continue
		if pr["p"]:
			var rem := false
			for j in range(enemies.size() - 1, -1, -1):
				if pr["pos"].distance_to(enemies[j]["pos"]) < 10.0:
					enemies[j]["hp"] -= 1; enemies[j]["hit"] = 0.2; rem = true
					if enemies[j]["hp"] <= 0: _play(snd_kill); enemies.remove(j)
					else: _play(snd_hit)
					break
			if rem: projectiles.remove(i)
			if enemies.empty(): _spawn_mobs()
		elif pr["pos"].distance_to(player_pos) < 9.0 and invuln_timer <= 0:
			player_hp = max(1, player_hp - 1); invuln_timer = 1.0; _play(snd_hurt); projectiles.remove(i)

	for e in enemies:
		if e["hit"] > 0: e["hit"] -= delta; continue
		var d = (player_pos - e["pos"]).normalized()
		var spd := 34.0 if e["type"] == 2 else (22.0 if e["type"] == 1 else 28.0)
		var ne = e["pos"] + d * spd * delta
		if not _wall(ne): e["pos"] = ne
		elif not _wall(e["pos"] + Vector2(sign(d.x) * spd * delta, 0)): e["pos"].x += sign(d.x) * spd * delta
		elif not _wall(e["pos"] + Vector2(0, sign(d.y) * spd * delta)): e["pos"].y += sign(d.y) * spd * delta
		if e["type"] == 0:
			e["cd"] -= delta
			if e["cd"] <= 0: e["cd"] = 2.2; projectiles.append({"pos": e["pos"], "vel": d * 85.0, "p": false})
		if e["pos"].distance_to(player_pos) < 12.0 and invuln_timer <= 0:
			player_hp = max(1, player_hp - 1); invuln_timer = 1.0; _play(snd_hurt)
	update()

func _draw():
	if tex_bg: draw_texture_rect(tex_bg, Rect2(0, 0, 320, 180), false)
	var step := int(anim_t * 8.0) % 2 == 1
	for e in enemies:
		var mod = Color(2.5, 0.5, 0.5) if e["hit"] > 0 else Color.white
		draw_rect(Rect2(e["pos"] + Vector2(-5, 6), Vector2(10, 3)), Color(0, 0, 0, 0.35))
		var key = ("liz_walk" if step else "liz_idle") if e["type"] == 0 else ("slime" if e["type"] == 1 else "bat")
		var bob := sin(anim_t * 10.0) * 1.5 if e["type"] > 0 else 0.0
		if sprites.has(key): draw_texture_rect(sprites[key], Rect2(e["pos"] - Vector2(11, 13 + bob), Vector2(22, 22)), false, mod)
	for pr in projectiles:
		draw_rect(Rect2(pr["pos"] - Vector2(2, 2), Vector2(4, 4)), Color(1, 0.9, 0.3) if pr["p"] else Color(1, 0.3, 0.2))
	if invuln_timer <= 0 or int(anim_t * 16) % 2 == 0:
		draw_rect(Rect2(player_pos + Vector2(-5, 6), Vector2(10, 3)), Color(0, 0, 0, 0.35))
		var hk := "h_down"
		var flip := false
		if abs(player_dir.x) > abs(player_dir.y):
			hk = "h_side"; flip = player_dir.x < 0
		elif player_dir.y < 0: hk = "h_up"
		elif is_moving and step: hk = "h_walk"
		var h_bob := -1.0 if (is_moving and step) else 0.0
		if sprites.has(hk):
			var r = Rect2(player_pos.x + (10 if flip else -10), player_pos.y - 13 + h_bob, -20 if flip else 20, 22)
			draw_texture_rect(sprites[hk], r, false)
	if attack_timer > 0:
		var sc = player_pos + player_dir * 11.0; var pp = Vector2(-player_dir.y, player_dir.x)
		draw_line(sc - pp * 9.0, sc + pp * 9.0, Color(0.7, 0.95, 1.0, 0.85), 3.0)
		draw_line(player_pos + player_dir * 5.0, player_pos + player_dir * 16.0, Color(0.95, 0.95, 1.0), 2.5)
		draw_line(player_pos + player_dir * 6.0 - pp * 3.0, player_pos + player_dir * 6.0 + pp * 3.0, Color(0.95, 0.78, 0.2), 2.0)
	for h in range(max_hp):
		if tex_heart: draw_texture(tex_heart, Vector2(256 + h * 9, 6))
	for k in ["UP", "DOWN", "LEFT", "RIGHT"]:
		draw_rect(btns[k], Color(0.15, 0.18, 0.28, 0.6)); draw_rect(btns[k], Color(1, 1, 1, 0.45), false)
	draw_circle(btns["ATK"].position + Vector2(15, 15), 14, Color(0.88, 0.65, 0.18, 0.75))
	draw_circle(btns["BOW"].position + Vector2(13, 13), 12, Color(0.2, 0.62, 0.88, 0.75))
