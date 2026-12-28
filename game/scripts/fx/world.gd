class_name World
extends Control
## The one fixed shop scene. Layout constants live here, apart from rules and art files.

signal human_clicked(id: String)
signal tool_clicked(id: String)

const DOT := 3                       # screen pixels per dot for scene and customers
const COUNTER_Y := 756
const CUSTOMER_FOOT := Vector2(960, 795)
const HUMAN_FOOT_Y := 922
const HUMAN_SCALE := 4
const LAMPS := [Vector2(115, 57), Vector2(320, 57), Vector2(524, 57)]
const WINDOWS := [Vector4(20, 74, 230, 181), Vector4(409, 74, 620, 181)]

var rig := LightRig.new()
var customer_layer := Control.new()
var human_layer := Control.new()
var tool_layer := Control.new()
var customer: PixelSprite
var _customer_key := ""
var _t := 0.0

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(rig)
	var city := _scene_rect("city", "res://shaders/city.gdshader", Vector2(0, -75))
	city.material.set_shader_parameter("window_ids", PixelBaker.sheets.city_windows.color)
	city.material.set_shader_parameter("neon_ids", PixelBaker.sheets.city_neon.color)
	rig.city = city.material
	_scene_rect("shop", "res://shaders/lit_scene.gdshader", Vector2.ZERO)
	_plain(customer_layer)
	var counter := _scene_rect("counter", "res://shaders/lit_scene.gdshader", Vector2(0, COUNTER_Y))
	counter.material.set_shader_parameter("volume", 0.5)
	_plain(tool_layer)
	_plain(human_layer)
	var air := ColorRect.new()
	air.size = Vector2(1920, 1080)
	air.mouse_filter = MOUSE_FILTER_IGNORE
	air.material = _mat("res://shaders/atmosphere.gdshader", {"lamps": PackedVector2Array(LAMPS), "windows": WINDOWS})
	add_child(air)
	_add_tool("observe", Vector2(396, 792))
	_add_tool("test", Vector2(516, 792))
	rig.apply(0.0)

func _plain(c: Control) -> void:
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(c)

func _mat(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m

func _scene_rect(sheet: String, shader: String, pos: Vector2) -> TextureRect:
	var s: Dictionary = PixelBaker.sheets[sheet]
	var r := TextureRect.new()
	r.texture = s.color
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = TEXTURE_FILTER_NEAREST
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.position = pos
	r.size = Vector2(s.dots) * DOT
	r.material = _mat(shader, {"relief": s.relief, "dots": Vector2(s.dots), "origin": pos / DOT,
		"lamps": PackedVector2Array(LAMPS), "windows": WINDOWS})
	add_child(r)
	return r

func _add_tool(id: String, pos: Vector2) -> void:
	var tool: Dictionary = GameData.traits_doc.tools[id]
	var p := PixelSprite.make(tool.icon, 3)
	p.position = pos
	p.mouse_filter = MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	p.tooltip_text = "%s — %s (%d G)\n누른 뒤 카운터의 인간을 고르세요." % [tool.name, tool.desc, int(GameData.balance.inspection_cost)]
	p.set_meta("tool", id)
	_hover(p)
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			tool_clicked.emit(id))
	tool_layer.add_child(p)

func _hover(p: PixelSprite) -> void:
	p.mouse_entered.connect(func() -> void: p.mat.set_shader_parameter("highlight", 1.0))
	p.mouse_exited.connect(func() -> void: p.mat.set_shader_parameter("highlight", 1.0 if p.get_meta("on", false) else 0.0))

func set_tool(active: String) -> void:
	for p: PixelSprite in tool_layer.get_children():
		p.set_meta("on", p.get_meta("tool") == active)
		p.mat.set_shader_parameter("highlight", 1.0 if p.get_meta("on") else 0.0)

func show_humans(list: Array, selected: String, deal_id: String) -> void:
	for c in human_layer.get_children():
		c.queue_free()
	for i in list.size():
		var h: Dictionary = list[i]
		var p := HumanSprite.create(h, HUMAN_SCALE)
		p.position = Vector2(960 + (i - (list.size() - 1) / 2.0) * 176 - p.size.x / 2, HUMAN_FOOT_Y - p.size.y).round()
		p.mouse_filter = MOUSE_FILTER_STOP
		p.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		p.tooltip_text = h.public.name + " — 눌러서 살펴보기"
		p.set_meta("on", h.id == selected)
		p.mat.set_shader_parameter("highlight", 1.0 if h.id == selected else 0.0)
		p.mat.set_shader_parameter("dim", 0.6 if deal_id != "" and deal_id != h.id else 0.0)
		_hover(p)
		p.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				human_clicked.emit(h.id))
		var shadow := ColorRect.new()
		shadow.color = Color(0.13, 0.1, 0.18, 0.45)
		shadow.size = Vector2(72, 8)
		shadow.position = Vector2(p.position.x + 12, HUMAN_FOOT_Y - 4)
		shadow.mouse_filter = MOUSE_FILTER_IGNORE
		human_layer.add_child(shadow)
		human_layer.add_child(p)

func show_customer(key: String, look: String) -> void:
	if key == _customer_key:
		return
	_customer_key = key
	if customer:
		customer.queue_free()
	customer = PixelSprite.make(look + "_neutral", DOT)
	customer.mat.set_shader_parameter("rim_width", 1)
	var a := GameData.customer_appearance(look)
	var target := (CUSTOMER_FOOT + Vector2(a.offset[0], a.offset[1]) * DOT - Vector2(customer.size.x / 2, customer.size.y)).round()
	customer.position = target + Vector2(0, 0)
	customer.modulate.a = 0.0
	customer.set_meta("look", look)
	customer.set_meta("base", target)
	customer_layer.add_child(customer)
	var tw := customer.create_tween()
	tw.tween_method(_place_customer.bind(customer, target), 1.0, 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _place_customer(k: float, c: PixelSprite, target: Vector2) -> void:
	if is_instance_valid(c):
		var steps := absf(sin(k * PI * 3.0)) * 12.0
		c.position = (target + Vector2(k * 420.0, steps)).snappedf(DOT)
		c.modulate.a = snappedf(1.0 - k * k, 0.2)

func set_mood(mood: String) -> void:
	if customer:
		customer.show_sheet("%s_%s" % [customer.get_meta("look"), mood])

func hide_customer() -> void:
	if _customer_key == "":
		return
	_customer_key = ""
	var c := customer
	customer = null
	var target: Vector2 = c.get_meta("base")
	var tw := c.create_tween()
	tw.tween_method(func(k: float) -> void: _place_customer(-k, c, target), 0.0, 1.0, 0.6)
	tw.tween_callback(c.queue_free)

func _process(delta: float) -> void:
	_t += delta
	if customer:
		customer.mat.set_shader_parameter("bob", 1.0 if fmod(_t, 3.0) < 1.4 else 0.0)
