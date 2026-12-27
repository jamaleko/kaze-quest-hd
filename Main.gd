extends Node2D

const SData = preload("res://SpriteData.gd")
const MTop = preload("res://MapTop.gd")
const MBot = preload("res://MapBot.gd")

var player_pos := Vector2(160, 118)
var player_dir := Vector2.DOWN
var player_speed := 75.0
var anim_t := 0.0
var is_moving := false

var sprites := {}
var map_top: ImageTexture
var map_bot: ImageTexture
var status_text := "Memuat..."

var dpad_id := -1
var touch_dir := Vector2.ZERO
var btns := {}
var ui_font: Font

func _blocked(x: float, y: float) -> bool:
    if x < 35.0 or x > 310.0 or y < 24.0 or y > 172.0:
        return true
    if y < 58.0 and x < 172.0:
        return true
    if y < 58.0 and x > 206.0:
        return true
    if x > 48.0 and x < 104.0 and y > 44.0 and y < 114.0:
        return true
    if x > 102.0 and x < 140.0 and y > 76.0 and y < 94.0:
        return true
    if x > 140.0 and x < 158.0 and y > 48.0 and y < 84.0:
        return true
    if x > 218.0 and y > 112.0:
        return true
    if x > 192.0 and x < 218.0 and y > 146.0 and y < 166.0:
        return true
    if x < 70.0 and y > 150.0:
        return true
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

func _load_map():
    if MTop.HEX.length() < MTop.W * MTop.H * 6 or MBot.HEX.length() < MBot.W * MBot.H * 6:
        status_text = "INFO: Terrain Cadangan"
        return
    map_top = _decode_rgb(MTop.W, MTop.H, MTop.HEX)
    map_bot = _decode_rgb(MBot.W, MBot.H, MBot.HEX)
    status_text = "OK: Kaze HD + Collision"
    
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
        ["h_down", "h_down_w1", "h_side", "h_up"],
        ["liz_idle", "liz_walk", "slime", "bat"]
    ]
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
    _load_map()
    _load_sprites_from_data()
    _setup_color_grade()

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
    
func _process(delta: float):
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
        var nx: float = player_pos.x + mv.x * player_speed * delta
        if not _blocked(nx, player_pos.y):
            player_pos.x = nx
        var ny: float = player_pos.y + mv.y * player_speed * delta
        if not _blocked(player_pos.x, ny):
            player_pos.y = ny
    update()

func _draw():
    if map_top != null and map_bot != null:
        draw_texture_rect(map_top, Rect2(0, 0, 320, 90), false)
        draw_texture_rect(map_bot, Rect2(0, 90, 320, 90), false)
    else:
        draw_rect(Rect2(0, 0, 320, 180), Color("2d5a27"))

    draw_rect(Rect2(player_pos + Vector2(-6, -2), Vector2(12, 4)), Color(0, 0, 0, 0.45))

    var phase := int(anim_t * 10.0) % 4
    var hk := "h_down"
    if abs(player_dir.x) > abs(player_dir.y):
        if not is_moving: hk = "h_side"
        elif phase == 1: hk = "h_side_w1"
        elif phase == 3: hk = "h_side_w2"
        else: hk = "h_side"
        if player_dir.x < 0:
            hk += "_l"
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

    if sprites.has(hk):
        var tex = sprites[hk]
        var sz = tex.get_size() * 0.75
        var r = Rect2(player_pos.x - sz.x * 0.5, player_pos.y - sz.y, sz.x, sz.y)
        draw_texture_rect(tex, r, false)
    else:
        draw_rect(Rect2(player_pos - Vector2(6, 16), Vector2(12, 16)), Color("38bdf8"))

    for k in ["UP", "DOWN", "LEFT", "RIGHT"]:
        draw_rect(btns[k], Color(1, 1, 1, 0.25))
        draw_rect(btns[k], Color(1, 1, 1, 0.6), false)

    draw_set_transform(Vector2(8, 14), 0.0, Vector2(0.55, 0.55))
    draw_string(ui_font, Vector2.ZERO, status_text, Color.white)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
