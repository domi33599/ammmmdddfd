class_name HumanSprite
extends PixelSprite
## 24x32 SD human with small whole-dot idle motion chosen from its behaviour clue.

var mood := "calm"
var _t := randf() * 10.0

static func create(human: Dictionary, dot_scale: int, in_ui := false) -> HumanSprite:
	var p := HumanSprite.new()
	p.mat.shader = LIT
	p.material = p.mat
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.show_sheet(human.appearance_id)
	p.size = Vector2(24, 32) * dot_scale
	p.custom_minimum_size = p.size
	p.mat.set_shader_parameter("ui_light", 1.0 if in_ui else 0.0)
	p.mat.set_shader_parameter("rim", 0.45 if in_ui else 0.7)
	p.mat.set_shader_parameter("volume", 0.4)
	p.mat.set_shader_parameter("bob_split", 0.8)
	for a: Dictionary in GameData.humans.appearances:
		if a.id == human.appearance_id:
			p.mat.set_shader_parameter("eye_a", eye(a, 0))
			p.mat.set_shader_parameter("eye_b", eye(a, 1))
	# Motion follows what the player can already read in the clue, never hidden traits.
	for c: Dictionary in GameData.traits_doc.clues:
		if c.text == human.public.clue:
			if "shy" in c.traits: p.mood = "anxious"
			elif "lively" in c.traits: p.mood = "lively"
			elif "musical" in c.traits: p.mood = "sway"
	return p

static func eye(appearance: Dictionary, i: int) -> Vector4:
	var e: Array = appearance.eyes[i]
	return Vector4(e[0], e[1], e[2], e[3])

func _process(delta: float) -> void:
	_t += delta
	var bob := 0.0
	var sway := 0.0
	match mood:
		"anxious":
			var burst := fmod(_t, 4.2) < 0.9
			sway = float(int(_t * 9.0) % 2) if burst else 0.0
			bob = 1.0 if fmod(_t, 4.2) > 1.2 and fmod(_t, 4.2) < 2.6 else 0.0
		"lively": bob = 1.0 if fmod(_t, 0.62) < 0.31 else 0.0
		"sway":
			sway = [0.0, 1.0, 0.0, -1.0][int(_t * 1.8) % 4]
		_: bob = 1.0 if fmod(_t, 1.8) < 0.9 else 0.0
	mat.set_shader_parameter("bob", bob)
	mat.set_shader_parameter("sway", sway)
	mat.set_shader_parameter("blink", 1.0 if fmod(_t, 3.4) < 0.14 else 0.0)
