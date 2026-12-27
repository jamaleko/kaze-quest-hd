extends Node2D

const SData = preload("res://SpriteData.gd")
const SAVE_PATH := "user://kazequesthd_save.json"

var game_state := "TITLE"
var bgm_enabled := true
var has_save := false

var room_id := "m1"
var visited_rooms := {"m1": true}
var room_coords := {
    "m1": Vector2(0, 2), "m2": Vector2(0, 1), "m3": Vector2(0, 0),
    "m4": Vector2(-1, 0), "m5": Vector2(-2, 0), "m6": Vector2(-2, 1),
    "m7": Vector2(1, 0), "m8": Vector2(2, 0), "m9": Vector2(2, -1),
    "m10": Vector2(0, -1), "m11": Vector2(0, -2)
}
var room_names := {
    "m1": "1. Gerbang Awal", "m2": "2. Jalur Tebing", "m3": "3. Persimpangan",
    "m4": "4. Jembatan Hutan", "m5": "5. Hutan Dalam", "m6": "6. Altar Rawa",
    "m7": "7. Ngarai Pasir", "m8": "8. Tanjakan Gurun", "m9": "9. Kuil Oasis",
    "m10": "10. Suaka Puncak", "m11": "11. Teras Langit"
}
var room_exits := {
    "m1": {"UP": ["m2", Vector2(160, 162)]},
    "m2": {"DOWN": ["m1", Vector2(188, 34)], "UP": ["m3", Vector2(160, 162)]},
    "m3": {"DOWN": ["m2", Vector2(160, 34)], "LEFT": ["m4", Vector2(302, 96)], "RIGHT": ["m7", Vector2(18, 96)], "UP": ["m10", Vector2(160, 162)]},
    "m4": {"RIGHT": ["m3", Vector2(18, 96)], "LEFT": ["m5", Vector2(302, 72)]},
    "m5": {"RIGHT": ["m4", Vector2(18, 96)], "DOWN": ["m6", Vector2(160, 30)]},
    "m6": {"UP": ["m5", Vector2(132, 162)]},
    "m7": {"LEFT": ["m3", Vector2(302, 96)], "RIGHT": ["m8", Vector2(18, 128)]},
    "m8": {"LEFT": ["m7", Vector2(302, 128)], "UP": ["m9", Vector2(160, 162)]},
    "m9": {"DOWN": ["m8", Vector2(160, 38)]},
    "m10": {"DOWN": ["m3", Vector2(160, 56)], "UP": ["m11", Vector2(160, 162)]},
    "m11": {"DOWN": ["m10", Vector2(160, 42)]}
}

var player_pos := Vector2(160, 118)
var player_dir := Vector2.DOWN
var player_speed := 78.0
var anim_t := 0.0
var is_moving := false

var player_hp := 6
var player_max_hp := 6
var sword_dmg := 1
var max_arrows := 3
var seals := {"emerald": false, "sun": false}
var opened_chests := {}
var game_won := false

var hurt_t := 0.0
var atk_t := 0.0
var bow_t := 0.0
var msg_text := ""
var msg_t := 0.0

var sprites := {}
var map_top: ImageTexture
var map_bot: ImageTexture
var arrows := []
var enemies := []
var sfx := {}
var bgm_player: AudioStreamPlayer

var dpad_id := -1
var touch_dir := Vector2.ZERO
var btns := {}
var ui_font: Font

func _show_msg(t: String):
    msg_text = t
    msg_t = 2.6

func _alive_enemies() -> int:
    var c := 0
    for e in enemies:
        if e["hp"] > 0:
            c += 1
    return c

func _save_game():
    var data := {
        "room_id": room_id, "px": player_pos.x, "py": player_pos.y,
        "hp": player_hp, "max_hp": player_max_hp, "dmg": sword_dmg, "arr": max_arrows,
        "seals": seals, "chests": opened_chests, "visited": visited_rooms, "bgm": bgm_enabled
    }
    var f := File.new()
    if f.open(SAVE_PATH, File.WRITE) == OK:
        f.store_string(to_json(data))
        f.close()
        has_save = true

func _load_save_data() -> bool:
    var f := File.new()
    if not f.file_exists(SAVE_PATH):
        return false
    if f.open(SAVE_PATH, File.READ) != OK:
        return false
    var res = parse_json(f.get_as_text())
    f.close()
    if typeof(res) != TYPE_DICTIONARY:
        return false
    bgm_enabled = bool(res.get("bgm", true))
    player_max_hp = int(res.get("max_hp", 6))
    player_hp = clamp(int(res.get("hp", 6)), 2, player_max_hp)
    sword_dmg = int(res.get("dmg", 1))
    max_arrows = int(res.get("arr", 3))
    seals = res.get("seals", {"emerald": false, "sun": false})
    opened_chests = res.get("chests", {})
    visited_rooms = res.get("visited", {"m1": true})
    var saved_room := str(res.get("room_id", "m1"))
    var sp := Vector2(float(res.get("px", 160)), float(res.get("py", 118)))
    _enter_room(saved_room, sp, false)
    return true

func _sync_bgm():
    if bgm_player == null:
        return
    if game_won or not bgm_enabled:
        if bgm_player.playing:
            bgm_player.stop()
    else:
        if not bgm_player.playing:
            bgm_player.play()
func _draw_centered(y: float, txt: String, sc: float, col: Color):
    var w := ui_font.get_string_size(txt).x * sc
    draw_set_transform(Vector2(160.0 - w * 0.5, y), 0.0, Vector2(sc, sc))
    draw_string(ui_font, Vector2.ZERO, txt, col)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _blocked(x: float, y: float) -> bool:
    if room_id == "m1":
        if x < 35.0 or x > 310.0 or y > 172.0: return true
        if y < 58.0 and (x < 172.0 or x > 206.0): return true
        if x > 48.0 and x < 104.0 and y > 44.0 and y < 114.0: return true
        if x > 102.0 and x < 140.0 and y > 76.0 and y < 94.0: return true
        if x > 140.0 and x < 158.0 and y > 48.0 and y < 84.0: return true
        if x > 218.0 and y > 112.0: return true
        if x > 192.0 and x < 218.0 and y > 146.0 and y < 166.0: return true
        if x < 70.0 and y > 150.0: return true
        return false
    var ex: Dictionary = room_exits.get(room_id, {})
    if y < 16.0 and not (ex.has("UP") and x > 125.0 and x < 195.0): return true
    if y > 174.0 and not (ex.has("DOWN") and x > 125.0 and x < 195.0): return true
    if x < 12.0 and not (ex.has("LEFT") and y > 40.0 and y < 168.0): return true
    if x > 308.0 and not (ex.has("RIGHT") and y > 40.0 and y < 168.0): return true
    if room_id == "m2" and (x < 118.0 or x > 205.0): return true
    if room_id == "m3" and y < 48.0 and (not seals["emerald"] or not seals["sun"]): return true
    if room_id == "m4":
        if (y < 46.0 or y > 134.0) and (x < 125.0 or x > 195.0): return true
        if x > 135.0 and x < 185.0 and (y < 78.0 or y > 106.0): return true
    if room_id == "m6":
        if y > 162.0 or x < 24.0 or x > 296.0: return true
        var on_top_bridge := (x > 144.0 and x < 176.0 and y < 66.0)
        var on_mid_strip := (y >= 56.0 and y <= 78.0 and x > 45.0 and x < 275.0)
        var on_side_paths := (y > 70.0 and y < 110.0 and ((x > 30.0 and x < 92.0) or (x > 228.0 and x < 290.0)))
        var on_stones_altar := (x > 108.0 and x < 212.0 and y >= 72.0 and y <= 156.0)
        if not (on_top_bridge or on_mid_strip or on_side_paths or on_stones_altar):
            return true
    if room_id == "m9":
        if y < 36.0: return true
        if y > 44.0 and y < 122.0 and ((x > 74.0 and x < 108.0) or (x > 212.0 and x < 246.0)): return true
        if y > 92.0 and y < 122.0 and ((x > 22.0 and x < 134.0) or (x > 186.0 and x < 298.0)): return true
    if room_id == "m10":
        if y < 44.0 and (_alive_enemies() > 0 or x < 142.0 or x > 178.0): return true
    if room_id == "m11":
        if y < 34.0: return true
        if x > 106.0 and x < 214.0 and y > 106.0 and y < 144.0: return true
    return false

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

func _enter_room(rid: String, spawn_p: Vector2, do_save: bool = true):
    room_id = rid
    visited_rooms[rid] = true
    player_pos = spawn_p
    arrows.clear()
    map_top = null
    map_bot = null
    var p_top := "res://maps/" + rid + "_top.gd"
    var p_bot := "res://maps/" + rid + "_bot.gd"
    if ResourceLoader.exists(p_top) and ResourceLoader.exists(p_bot):
        var t_res = load(p_top)
        var b_res = load(p_bot)
        if t_res != null and b_res != null and t_res.HEX.length() >= t_res.W * t_res.H * 6:
            map_top = _decode_rgb(t_res.W, t_res.H, t_res.HEX)
            map_bot = _decode_rgb(b_res.W, b_res.H, b_res.HEX)
    _spawn_room_enemies()
    _show_msg(room_names.get(rid, rid))
    if do_save:
        _save_game()

func _spawn_room_enemies():
    enemies.clear()
    if room_id == "m3" or room_id == "m11":
        return
    if room_id == "m10":
        enemies.append({"type": "liz", "pos": Vector2(160, 82), "hp": 14, "max_hp": 14, "spd": 34.0, "dir": Vector2.DOWN, "ai_t": 0.0, "hit_t": 0.0, "boss": true})
        return
    var pool := {
        "m1": [["slime", Vector2(188, 52), 2, 18.0]],
        "m2": [["slime", Vector2(140, 88), 2, 22.0], ["bat", Vector2(185, 65), 2, 36.0]],
        "m4": [["slime", Vector2(105, 88), 3, 22.0], ["bat", Vector2(225, 84), 2, 38.0]],
        "m5": [["liz", Vector2(180, 96), 4, 28.0], ["slime", Vector2(130, 125), 3, 22.0]],
        "m6": [["liz", Vector2(160, 118), 5, 30.0], ["bat", Vector2(115, 95), 3, 38.0]],
        "m7": [["liz", Vector2(170, 95), 4, 29.0], ["bat", Vector2(235, 85), 3, 40.0]],
        "m8": [["liz", Vector2(155, 105), 4, 30.0], ["slime", Vector2(110, 125), 3, 24.0]],
        "m9": [["liz", Vector2(160, 92), 5, 31.0], ["bat", Vector2(215, 105), 3, 40.0]]
    }
    var list: Array = pool.get(room_id, [])
    for item in list:
        enemies.append({"type": item[0], "pos": item[1], "hp": item[2], "max_hp": item[2], "spd": item[3], "dir": Vector2.DOWN, "ai_t": 0.4, "hit_t": 0.0, "boss": false})

func _load_sprites_from_data():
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
    var names := [["h_down", "h_down_w1", "h_side", "h_up"], ["liz_idle", "liz_walk", "slime", "bat"]]
    var raw_cells := {}
    for r in range(2):
        for c in range(4):
            var cell := img.get_rect(Rect2(c * cw, r * ch, cw, ch))
            raw_cells[names[r][c]] = cell
            sprites[names[r][c]] = _to_tex(cell)
    if raw_cells.has("h_down"):
        sprites["h_down_w2"] = _to_tex(_make_step_variant(raw_cells["h_down"], false))
    if raw_cells.has("h_side"):
        var s_w1 := _make_step_variant(raw_cells["h_side"], true)
        var s_w2 := _make_step_variant(raw_cells["h_side"], false)
        sprites["h_side_w1"] = _to_tex(s_w1)
        sprites["h_side_w2"] = _to_tex(s_w2)
        _add_flipped("h_side", raw_cells["h_side"])
        _add_flipped("h_side_w1", s_w1)
        _add_flipped("h_side_w2", s_w2)
    if raw_cells.has("h_up"):
        sprites["h_up_w1"] = _to_tex(_make_step_variant(raw_cells["h_up"], true))
        sprites["h_up_w2"] = _to_tex(_make_step_variant(raw_cells["h_up"], false))

func _setup_color_grade():
    var mod := CanvasModulate.new()
    mod.color = Color(1.06, 1.03, 0.92, 1.0)
    add_child(mod)
    var env := Environment.new()
    env.background_mode = Environment.BG_CANVAS
    env.adjustment_enabled = true
    env.adjustment_brightness = 1.15
    env.adjustment_contrast = 1.18
    env.adjustment_saturation = 1.25
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)

func _load_audio():
    for k in ["slash", "bow", "hit", "hurt"]:
        var path: String = "res://assets/" + str(k) + ".wav"
        if ResourceLoader.exists(path):
            var p := AudioStreamPlayer.new()
            p.stream = load(path)
            add_child(p)
            sfx[k] = p
    if ResourceLoader.exists("res://assets/bgm.wav"):
        var st = load("res://assets/bgm.wav")
        if st is AudioStreamSample:
            st.loop_mode = AudioStreamSample.LOOP_FORWARD
            st.loop_begin = 0
            st.loop_end = st.data.size() / 2
        bgm_player = AudioStreamPlayer.new()
        bgm_player.stream = st
        bgm_player.volume_db = -6.0
        add_child(bgm_player)

func _play_sfx(k: String):
    if sfx.has(k) and sfx[k] != null:
        sfx[k].play()
        
func _start_new_game():
    game_won = false
    opened_chests.clear()
    seals = {"emerald": false, "sun": false}
    player_max_hp = 6
    player_hp = 6
    sword_dmg = 1
    max_arrows = 3
    visited_rooms = {"m1": true}
    game_state = "PLAY"
    _enter_room("m1", Vector2(160, 146), true)
    _sync_bgm()
    
func _ready():
    var c := Control.new()
    ui_font = c.get_font("font")
    c.free()
    get_tree().set_auto_accept_quit(false)
    get_tree().set_quit_on_go_back(false)
    btns["UP"] = Rect2(31, 113, 20, 20)
    btns["DOWN"] = Rect2(31, 153, 20, 20)
    btns["LEFT"] = Rect2(11, 133, 20, 20)
    btns["RIGHT"] = Rect2(51, 133, 20, 20)
    btns["ATK"] = Rect2(284, 140, 24, 24)
    btns["BOW"] = Rect2(252, 148, 22, 22)
    _load_sprites_from_data()
    _setup_color_grade()
    _load_audio()
    has_save = _load_save_data()
    if not has_save:
        _enter_room("m1", Vector2(160, 146), false)
    game_state = "TITLE"
    game_won = false
    _sync_bgm()

func _notification(what):
    if what == MainLoop.NOTIFICATION_WM_GO_BACK_REQUEST or what == MainLoop.NOTIFICATION_WM_QUIT_REQUEST:
        if game_state == "PLAY" and not game_won:
            dpad_id = -1
            touch_dir = Vector2.ZERO
            game_state = "PAUSE"
            _save_game()
        elif game_state == "PAUSE":
            game_state = "PLAY"
        else:
            _save_game()
            get_tree().quit()

func _do_sword():
    if atk_t > 0.0:
        return
    atk_t = 0.25
    _play_sfx("slash")
    var aim := player_dir.normalized()
    var hit_center := player_pos + Vector2(0, -8) + aim * 16.0
    for e in enemies:
        var rad := 26.0 if e["boss"] else 20.0
        if e["hp"] > 0 and hit_center.distance_to(e["pos"] + Vector2(0, -8)) < rad:
            e["hp"] -= sword_dmg
            e["hit_t"] = 0.2
            e["pos"] += aim * (5.0 if e["boss"] else 10.0)
            _play_sfx("hit")

func _do_bow():
    if arrows.size() >= max_arrows:
        return
    bow_t = 0.15
    _play_sfx("bow")
    var aim := player_dir.normalized()
    arrows.append({"pos": player_pos + Vector2(0, -8) + aim * 8.0, "dir": aim, "life": 1.2})

func _input(ev):
    if not (ev is InputEventScreenTouch or ev is InputEventScreenDrag):
        return
    if game_state == "TITLE":
        if ev is InputEventScreenTouch and ev.pressed:
            if has_save and Rect2(95, 96, 130, 20).has_point(ev.position):
                _load_save_data()
                game_state = "PLAY"
                game_won = false
                _sync_bgm()
            elif Rect2(95, 122 if has_save else 104, 130, 20).has_point(ev.position):
                _start_new_game()
            elif Rect2(115, 148 if has_save else 132, 90, 18).has_point(ev.position):
                bgm_enabled = not bgm_enabled
                _sync_bgm()
        return
    if game_state == "PAUSE":
        if ev is InputEventScreenTouch and ev.pressed:
            if Rect2(95, 58, 130, 19).has_point(ev.position):
                game_state = "PLAY"
            elif Rect2(95, 82, 130, 19).has_point(ev.position):
                bgm_enabled = not bgm_enabled
                _sync_bgm()
                _save_game()
            elif Rect2(95, 106, 130, 19).has_point(ev.position):
                _start_new_game()
            elif Rect2(95, 130, 130, 19).has_point(ev.position):
                _save_game()
                get_tree().quit()
        return
    if game_won:
        if ev is InputEventScreenTouch and ev.pressed and Rect2(100, 134, 120, 22).has_point(ev.position):
            game_won = false
            game_state = "TITLE"
            _sync_bgm()
        return
    if ev is InputEventScreenTouch and ev.pressed:
        if btns["ATK"].has_point(ev.position):
            _do_sword()
            return
        if btns["BOW"].has_point(ev.position):
            _do_bow()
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
func _check_room_events():
    var ex: Dictionary = room_exits.get(room_id, {})
    var up_limit := 43.0 if room_id == "m10" else 14.0
    if player_pos.y < up_limit and ex.has("UP"):
        if room_id != "m10" or _alive_enemies() == 0:
            var dst: Array = ex["UP"]
            _enter_room(dst[0], dst[1])
            return
    if player_pos.y > 175.0 and ex.has("DOWN"):
        var dst: Array = ex["DOWN"]
        _enter_room(dst[0], dst[1])
        return
    if player_pos.x < 10.0 and ex.has("LEFT"):
        var dst: Array = ex["LEFT"]
        _enter_room(dst[0], dst[1])
        return
    if player_pos.x > 310.0 and ex.has("RIGHT"):
        var dst: Array = ex["RIGHT"]
        _enter_room(dst[0], dst[1])
        return
    if room_id == "m3" and player_pos.y < 54.0 and (not seals["emerald"] or not seals["sun"]):
        if msg_t <= 0.2:
            _show_msg("Gerbang Terkunci: Butuh 2 Segel!")
    if room_id == "m2" and not opened_chests.has("m2") and player_pos.distance_to(Vector2(138, 96)) < 16.0:
        opened_chests["m2"] = true
        player_max_hp += 2
        player_hp = player_max_hp
        _play_sfx("bow")
        _show_msg("Peti: +1 Kotak Nyawa!")
        _save_game()
    if room_id == "m5" and not opened_chests.has("m5") and player_pos.distance_to(Vector2(86, 86)) < 18.0:
        opened_chests["m5"] = true
        max_arrows = 5
        _play_sfx("bow")
        _show_msg("Peti: Busur Cepat (5 Panah)!")
        _save_game()
    if room_id == "m7" and not opened_chests.has("m7") and player_pos.distance_to(Vector2(215, 76)) < 18.0:
        opened_chests["m7"] = true
        sword_dmg = 2
        _play_sfx("bow")
        _show_msg("Peti: Pedang Api (2x Damage)!")
        _save_game()
    if room_id == "m11" and not game_won and player_pos.distance_to(Vector2(160, 62)) < 24.0:
        game_won = true
        player_hp = player_max_hp
        _play_sfx("bow")
        _sync_bgm()
    var alive_cnt := _alive_enemies()
    if room_id == "m6" and alive_cnt == 0 and not seals["emerald"] and player_pos.distance_to(Vector2(160, 128)) < 22.0:
        seals["emerald"] = true
        _play_sfx("bow")
        _show_msg("SEGEL ZAMRUD AKTIF! (1/2)")
        _save_game()
    if room_id == "m9" and alive_cnt == 0 and not seals["sun"] and player_pos.distance_to(Vector2(160, 64)) < 24.0:
        seals["sun"] = true
        _play_sfx("bow")
        _show_msg("SEGEL MATAHARI AKTIF! (2/2)")
        _save_game()

func _process(delta: float):
    anim_t += delta
    if game_state != "PLAY" or game_won:
        update()
        return
    if hurt_t > 0.0: hurt_t -= delta
    if atk_t > 0.0: atk_t -= delta
    if bow_t > 0.0: bow_t -= delta
    if msg_t > 0.0: msg_t -= delta

    var mv := touch_dir
    if Input.is_action_pressed("ui_up"): mv.y -= 1
    if Input.is_action_pressed("ui_down"): mv.y += 1
    if Input.is_action_pressed("ui_left"): mv.x -= 1
    if Input.is_action_pressed("ui_right"): mv.x += 1

    is_moving = mv.length() > 0
    if is_moving:
        mv = mv.normalized()
        player_dir = mv
        var nx: float = player_pos.x + mv.x * player_speed * delta
        if not _blocked(nx, player_pos.y):
            player_pos.x = nx
        var ny: float = player_pos.y + mv.y * player_speed * delta
        if not _blocked(player_pos.x, ny):
            player_pos.y = ny

    _check_room_events()

    for a in arrows:
        a["life"] -= delta
        a["pos"] += a["dir"] * 175.0 * delta
        if _blocked(a["pos"].x, a["pos"].y + 8):
            a["life"] = 0.0
        for e in enemies:
            var hit_r := 20.0 if e["boss"] else 14.0
            if e["hp"] > 0 and a["life"] > 0.0 and a["pos"].distance_to(e["pos"] + Vector2(0, -8)) < hit_r:
                e["hp"] -= sword_dmg
                e["hit_t"] = 0.2
                a["life"] = 0.0
                _play_sfx("hit")
    var alive_arrows := []
    for a in arrows:
        if a["life"] > 0.0:
            alive_arrows.append(a)
    arrows = alive_arrows

    for e in enemies:
        if e["hp"] <= 0:
            continue
        if e["hit_t"] > 0.0:
            e["hit_t"] -= delta
        e["ai_t"] -= delta
        var to_p: Vector2 = player_pos - e["pos"]
        var chase_r := 130.0 if e["boss"] else 75.0
        if to_p.length() < chase_r:
            e["dir"] = to_p.normalized()
        elif e["ai_t"] <= 0.0:
            e["ai_t"] = 1.4
            var dirs := [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.ZERO]
            e["dir"] = dirs[randi() % dirs.size()]
        var enx: float = e["pos"].x + e["dir"].x * e["spd"] * delta
        var eny: float = e["pos"].y + e["dir"].y * e["spd"] * delta
        if e["type"] == "bat" or not _blocked(enx, e["pos"].y):
            e["pos"].x = clamp(enx, 18.0, 302.0)
        if e["type"] == "bat" or not _blocked(e["pos"].x, eny):
            e["pos"].y = clamp(eny, 22.0, 168.0)
        var touch_r := 18.0 if e["boss"] else 12.0
        if hurt_t <= 0.0 and e["pos"].distance_to(player_pos) < touch_r:
            player_hp -= 1
            hurt_t = 0.9
            _play_sfx("hurt")
            if player_hp <= 0:
                player_hp = player_max_hp
                _enter_room("m1", Vector2(160, 118))
                _show_msg("Kalah! Kembali ke Gerbang Awal")
    update()
func _draw_btn_box(r: Rect2, fill: Color, border: Color, label: String, sc: float):
    draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Color(0, 0, 0, 0.55))
    draw_rect(r, fill)
    draw_rect(r, border, false)
    _draw_centered(r.position.y + r.size.y * 0.68, label, sc, Color.white)

func _draw():
    if map_top != null and map_bot != null:
        draw_texture_rect(map_top, Rect2(0, 0, 320, 90), false)
        draw_texture_rect(map_bot, Rect2(0, 90, 320, 90), false)
    else:
        draw_rect(Rect2(0, 0, 320, 180), Color("2d5a27"))

    if game_state == "TITLE":
        draw_rect(Rect2(0, 0, 320, 180), Color(0.04, 0.04, 0.09, 0.58))
        var bob := sin(anim_t * 3.0) * 2.5
        _draw_centered(42.0 + bob + 2.0, "KAZE QUEST HD", 1.35, Color(0, 0, 0, 0.8))
        _draw_centered(42.0 + bob, "KAZE QUEST HD", 1.35, Color("fde047"))
        _draw_centered(60.0 + bob, "Legenda Dua Segel Angin", 0.58, Color("bae6fd"))
        if has_save:
            _draw_btn_box(Rect2(95, 96, 130, 20), Color("059669"), Color("a7f3d0"), "LANJUTKAN", 0.65)
            _draw_btn_box(Rect2(95, 122, 130, 20), Color("d97706"), Color("fef08a"), "MULAI BARU", 0.65)
            _draw_btn_box(Rect2(115, 148, 90, 18), Color("334155"), Color("94a3b8"), "BGM: " + ("ON" if bgm_enabled else "OFF"), 0.55)
        else:
            _draw_btn_box(Rect2(95, 104, 130, 20), Color("d97706"), Color("fef08a"), "MULAI PETUALANGAN", 0.62)
            _draw_btn_box(Rect2(115, 132, 90, 18), Color("334155"), Color("94a3b8"), "BGM: " + ("ON" if bgm_enabled else "OFF"), 0.55)
        return

    var chest_spots := {"m2": Vector2(138, 96), "m5": Vector2(86, 86), "m7": Vector2(215, 76)}
    if chest_spots.has(room_id):
        var cp: Vector2 = chest_spots[room_id]
        var is_op := opened_chests.has(room_id)
        draw_rect(Rect2(cp + Vector2(-8, 3), Vector2(16, 4)), Color(0, 0, 0, 0.45))
        draw_rect(Rect2(cp + Vector2(-7, -5), Vector2(14, 10)), Color("5c2d0c"))
        draw_rect(Rect2(cp + Vector2(-6, -1), Vector2(12, 5)), Color("92400e"))
        if is_op:
            draw_rect(Rect2(cp + Vector2(-6, -5), Vector2(12, 4)), Color("1c1917"))
            draw_rect(Rect2(cp + Vector2(-7, -8), Vector2(14, 3)), Color("b45309"))
        else:
            draw_rect(Rect2(cp + Vector2(-6, -5), Vector2(12, 4)), Color("d97706"))
            draw_rect(Rect2(cp + Vector2(-1.5, -2.5), Vector2(3, 4)), Color("fde047"))
        draw_rect(Rect2(cp + Vector2(-7, -5), Vector2(14, 10)), Color("facc15"), false)

    for e in enemies:
        if e["hp"] <= 0:
            continue
        var sc := 1.25 if e["boss"] else 0.72
        draw_rect(Rect2(e["pos"] + Vector2(-5 * sc, -2), Vector2(10 * sc, 3)), Color(0, 0, 0, 0.4))
        var ek: String = e["type"]
        if ek == "liz":
            ek = "liz_walk" if int(anim_t * 6.0) % 2 == 1 else "liz_idle"
        var bob_e := sin(anim_t * 8.0) * 2.0 if e["type"] == "bat" else 0.0
        var col := Color(1, 0.3, 0.3) if e["hit_t"] > 0.0 else (Color(1.0, 0.65, 0.35) if e["boss"] else Color.white)
        if sprites.has(ek):
            var etex = sprites[ek]
            var esz = etex.get_size() * sc
            draw_texture_rect(etex, Rect2(e["pos"].x - esz.x * 0.5, e["pos"].y - esz.y - bob_e, esz.x, esz.y), false, col)
        if e["boss"]:
            var bw := 60.0 * (float(e["hp"]) / float(e["max_hp"]))
            draw_rect(Rect2(130, 18, 60, 4), Color(0.1, 0.1, 0.1, 0.8))
            draw_rect(Rect2(130, 18, bw, 4), Color("ef4444"))
    draw_rect(Rect2(player_pos + Vector2(-6, -2), Vector2(12, 4)), Color(0, 0, 0, 0.45))

    var phase := int(anim_t * 10.0) % 4
    var hk := "h_down"
    if abs(player_dir.x) > abs(player_dir.y):
        if not is_moving: hk = "h_side"
        elif phase == 1: hk = "h_side_w1"
        elif phase == 3: hk = "h_side_w2"
        else: hk = "h_side"
        if player_dir.x < 0: hk += "_l"
    elif player_dir.y < 0:
        if not is_moving: hk = "h_up"
        elif phase == 1: hk = "h_up_w1"
        elif phase == 3: hk = "h_up_w2"
        else: hk = "h_up"
    else:
        if not is_moving: hk = "h_down"
        elif phase == 1: hk = "h_down_w1"
        elif phase == 3: hk = "h_down_w2"
        else: hk = "h_down"

    var pcol := Color(1, 0.4, 0.4, 0.7) if hurt_t > 0.0 and int(anim_t * 20.0) % 2 == 0 else Color.white
    if sprites.has(hk):
        var tex = sprites[hk]
        var sz = tex.get_size() * 0.75
        draw_texture_rect(tex, Rect2(player_pos.x - sz.x * 0.5, player_pos.y - sz.y, sz.x, sz.y), false, pcol)

    if atk_t > 0.0:
        var aim := player_dir.normalized()
        var base := player_pos + Vector2(0, -8)
        var ang := aim.angle()
        var prog := 1.0 - (atk_t / 0.25)
        var sw_ang: float = ang + lerp(-1.15, 1.15, prog)
        var sw_dir := Vector2(cos(sw_ang), sin(sw_ang))
        var c_outer := Color(0.9, 0.3, 0.05, 0.65) if sword_dmg > 1 else Color(0.05, 0.35, 0.85, 0.55)
        var c_mid := Color(0.98, 0.75, 0.14, 0.9) if sword_dmg > 1 else Color(0.22, 0.74, 0.97, 0.85)
        draw_line(base + sw_dir * 4.0, base + sw_dir * 8.0, Color("f59e0b"), 2.5)
        draw_line(base + sw_dir * 8.0, base + sw_dir * 20.0, Color("fef08a") if sword_dmg > 1 else Color("e0f2fe"), 2.5)
        draw_arc(base, 17.0, ang - 1.1, sw_ang, 10, c_outer, 4.0)
        draw_arc(base, 17.5, ang - 1.0, sw_ang, 10, c_mid, 2.5)
        draw_arc(base, 18.0, ang - 0.8, sw_ang, 10, Color(1.0, 1.0, 1.0, 0.95), 1.2)

    for a in arrows:
        var d: Vector2 = a["dir"]
        var p: Vector2 = a["pos"]
        var perp := Vector2(-d.y, d.x)
        draw_line(p - d * 10.0, p - d * 17.0, Color(0.7, 0.95, 1.0, 0.45), 1.5)
        draw_line(p - d * 9.0, p, Color("92400e"), 2.0)
        draw_line(p - d * 10.0, p - d * 7.5, Color("ef4444"), 2.5)
        var tip := PoolVector2Array([p + d * 4.0, p - d * 1.5 + perp * 2.5, p - d * 1.5 - perp * 2.5])
        draw_colored_polygon(tip, Color("38bdf8"))

    for i in range(player_max_hp / 2):
        var hx := 8 + i * 11
        var hp_val := player_hp - i * 2
        var hc := Color("ef4444") if hp_val >= 2 else (Color("f97316") if hp_val == 1 else Color(0.2, 0.2, 0.2, 0.7))
        draw_rect(Rect2(hx, 6, 8, 6), hc)
        draw_rect(Rect2(hx, 6, 8, 6), Color.white, false)

    draw_circle(Vector2(66, 9), 3.0, Color("10b981") if seals["emerald"] else Color(0.2, 0.2, 0.2, 0.7))
    draw_circle(Vector2(75, 9), 3.0, Color("f59e0b") if seals["sun"] else Color(0.2, 0.2, 0.2, 0.7))

    var mm_origin := Vector2(286, 20)
    for rid in room_coords.keys():
        if not visited_rooms.has(rid):
            continue
        var rc: Vector2 = room_coords[rid]
        var rx := mm_origin.x + rc.x * 7.0
        var ry := mm_origin.y + rc.y * 5.0
        var mcol := Color("38bdf8") if rid == room_id else Color(0.85, 0.9, 0.95, 0.65)
        draw_rect(Rect2(rx, ry, 5.5, 3.8), mcol)

    if msg_t > 0.0 and msg_text != "" and not game_won and game_state == "PLAY":
        draw_rect(Rect2(60, 156, 200, 16), Color(0, 0, 0, 0.68))
        draw_rect(Rect2(60, 156, 200, 16), Color(1, 1, 1, 0.35), false)
        _draw_centered(167.0, msg_text, 0.55, Color("fef08a"))
    draw_circle(Vector2(41, 143), 31.0, Color(0.05, 0.06, 0.1, 0.32))
    draw_rect(Rect2(31, 133, 20, 20), Color(0.12, 0.14, 0.2, 0.78))
    var dpad_map := {
        "UP": [Vector2.UP, PoolVector2Array([Vector2(41, 117), Vector2(36, 125), Vector2(46, 125)])],
        "DOWN": [Vector2.DOWN, PoolVector2Array([Vector2(41, 169), Vector2(36, 161), Vector2(46, 161)])],
        "LEFT": [Vector2.LEFT, PoolVector2Array([Vector2(15, 143), Vector2(23, 138), Vector2(23, 148)])],
        "RIGHT": [Vector2.RIGHT, PoolVector2Array([Vector2(67, 143), Vector2(59, 138), Vector2(59, 148)])]
    }
    for k in dpad_map.keys():
        var r_d: Rect2 = btns[k]
        var active: bool = (touch_dir == dpad_map[k][0])
        draw_rect(r_d, Color("38bdf8") if active else Color(0.14, 0.16, 0.24, 0.82))
        draw_rect(r_d, Color(1, 1, 1, 0.65), false)
        draw_colored_polygon(dpad_map[k][1], Color.white if active else Color(0.85, 0.9, 1.0, 0.85))

    var btn_styles := {
        "ATK": {"label": "A", "col": Color("dc2626"), "hi": Color("f87171"), "ring": Color("fecaca"), "pressed": atk_t > 0.0},
        "BOW": {"label": "B", "col": Color("2563eb"), "hi": Color("60a5fa"), "ring": Color("bfdbfe"), "pressed": bow_t > 0.0}
    }

    for k in ["ATK", "BOW"]:
        var r: Rect2 = btns[k]
        var c := r.position + r.size * 0.5
        var rad := r.size.x * 0.5
        var st: Dictionary = btn_styles[k]
        var off := Vector2(0, 1.5) if st["pressed"] else Vector2.ZERO
        draw_circle(c + Vector2(0, 2.2), rad + 1.0, Color(0, 0, 0, 0.55))
        draw_circle(c + off, rad, st["col"])
        draw_circle(c + off + Vector2(-2.5, -3.0), rad * 0.42, st["hi"])
        draw_arc(c + off, rad - 0.5, 0.0, TAU, 24, st["ring"], 1.5)
        draw_set_transform(c + off + Vector2(-3.5, 4.0), 0.0, Vector2(0.85, 0.85))
        draw_string(ui_font, Vector2.ZERO, st["label"], Color.white)
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

    if game_state == "PAUSE":
        draw_rect(Rect2(0, 0, 320, 180), Color(0, 0, 0, 0.68))
        draw_rect(Rect2(72, 24, 176, 136), Color(0.08, 0.09, 0.16, 0.95))
        draw_rect(Rect2(72, 24, 176, 136), Color("38bdf8"), false)
        _draw_centered(43.0, "GAME DIJEDA", 0.85, Color("fde047"))
        _draw_btn_box(Rect2(95, 58, 130, 19), Color("059669"), Color("a7f3d0"), "LANJUTKAN", 0.6)
        _draw_btn_box(Rect2(95, 82, 130, 19), Color("2563eb"), Color("bfdbfe"), "BGM: " + ("ON" if bgm_enabled else "OFF"), 0.6)
        _draw_btn_box(Rect2(95, 106, 130, 19), Color("d97706"), Color("fef08a"), "ULANG DARI AWAL", 0.58)
        _draw_btn_box(Rect2(95, 130, 130, 19), Color("dc2626"), Color("fecaca"), "KELUAR GAME", 0.6)

    if game_won:
        var fade := clamp(anim_t * 0.5, 0.0, 0.72)
        draw_rect(Rect2(0, 0, 320, 180), Color(0.04, 0.03, 0.08, fade))
        var pulse := 28.0 + sin(anim_t * 4.0) * 5.0
        draw_circle(Vector2(160, 42), pulse, Color(1.0, 0.92, 0.55, 0.25))
        draw_circle(Vector2(160, 42), pulse * 0.55, Color(1.0, 0.98, 0.85, 0.45))
        draw_rect(Rect2(34, 24, 252, 138), Color(0.08, 0.07, 0.14, 0.93))
        draw_rect(Rect2(34, 24, 252, 138), Color("facc15"), false)
        draw_rect(Rect2(37, 27, 246, 132), Color("d97706"), false)
        _draw_centered(46.0, "KAZE QUEST HD - TAMAT!", 0.85, Color("fde047"))
        _draw_centered(66.0, "Dua Segel Kuno telah menyatu di Teras Langit.", 0.55, Color.white)
        _draw_centered(80.0, "Relik Kristal Angin berhasil diselamatkan dan", 0.55, Color.white)
        _draw_centered(94.0, "kedamaian kembali menyinari seluruh lembah!", 0.55, Color("bae6fd"))
        _draw_centered(116.0, "Ruangan Dijelajahi: " + str(visited_rooms.size()) + " / 11", 0.58, Color("86efac"))
        _draw_btn_box(Rect2(100, 134, 120, 22), Color("d97706"), Color("fef08a"), "KE TITLE SCREEN", 0.62)
