class_name PixelSprite
extends TextureRect
## Shows one baked asset at an integer dot scale with the character light shader.

const LIT := preload("res://shaders/lit_sprite.gdshader")
var sheet := ""
var mat := ShaderMaterial.new()

static func make(sheet_name: String, dot_scale: int, in_ui := false) -> PixelSprite:
	var p := PixelSprite.new()
	p.mat.shader = LIT
	p.material = p.mat
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.show_sheet(sheet_name)
	var dots: Vector2 = PixelBaker.sheets[sheet_name].dots
	p.size = dots * dot_scale
	p.custom_minimum_size = p.size
	p.mat.set_shader_parameter("ui_light", 1.0 if in_ui else 0.0)
	return p

func show_sheet(sheet_name: String) -> void:
	sheet = sheet_name
	var s: Dictionary = PixelBaker.sheets[sheet_name]
	texture = s.color
	mat.set_shader_parameter("relief", s.relief)
	mat.set_shader_parameter("dots", Vector2(s.dots))
