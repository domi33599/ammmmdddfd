class_name LightRig
extends Node
## Moves the whole shop from noon to dusk to night through global shader parameters.

const KEYS := [ # ambient, sun (a = strength), lamp (a = strength), shadow, sky top, sky low, night
	{"ambient": Color(0.93, 0.91, 0.87), "sun": Color(1.0, 0.95, 0.8, 0.85), "lamp": Color(1.0, 0.85, 0.6, 0.18),
		"shadow": Color(0.62, 0.6, 0.72), "top": Color("9fb4b8"), "low": Color("dfd9c4"), "night": 0.0},
	{"ambient": Color(0.74, 0.63, 0.64), "sun": Color(1.0, 0.6, 0.38, 0.95), "lamp": Color(1.0, 0.77, 0.48, 0.55),
		"shadow": Color(0.44, 0.35, 0.53), "top": Color("5f5a88"), "low": Color("e08f86"), "night": 0.45},
	{"ambient": Color(0.43, 0.42, 0.56), "sun": Color(0.62, 0.52, 0.95, 0.55), "lamp": Color(1.0, 0.74, 0.42, 1.0),
		"shadow": Color(0.25, 0.24, 0.42), "top": Color("1b1a33"), "low": Color("553f6e"), "night": 1.0}]

var city: ShaderMaterial
var time := 0.0
var _tween: Tween

func go_to(t: float, seconds := 2.5) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(apply, time, t, seconds).set_trans(Tween.TRANS_SINE)

## t: 0 noon, 1 dusk, 2 night
func apply(t: float) -> void:
	time = t
	var i := mini(int(t), 1)
	var f := t - i
	var a: Dictionary = KEYS[i]
	var b: Dictionary = KEYS[i + 1]
	for k: String in ["ambient", "sun", "lamp", "shadow"]:
		RenderingServer.global_shader_parameter_set("g_" + k, a[k].lerp(b[k], f))
	RenderingServer.global_shader_parameter_set("g_night", lerpf(a.night, b.night, f))
	if city:
		city.set_shader_parameter("sky_top", a.top.lerp(b.top, f))
		city.set_shader_parameter("sky_low", a.low.lerp(b.low, f))
		city.set_shader_parameter("sun_pos", Vector2(150 + t * 175, 105 + 28 * sin(t * PI / 2 + 0.2)))
