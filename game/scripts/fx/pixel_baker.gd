class_name PixelBaker
extends Node
## Runs the pixelize and relief shaders once per flat asset and keeps the small results.

const PIX := preload("res://shaders/pixelize.gdshader")
const REL := preload("res://shaders/relief.gdshader")

## name -> {"color": Texture2D, "relief": Texture2D, "dots": Vector2i}
static var sheets: Dictionary = {}

## jobs: [{name, path, dots: Vector2i, taps, line_keep, radius}]
func bake(jobs: Array, progress: Callable) -> void:
	var done := 0
	while done < jobs.size():
		var batch := jobs.slice(done, done + 6)
		var first: Array = []
		for j: Dictionary in batch:
			first.append(_pass(load(j.path), j.dots, PIX, {"dots": Vector2(j.dots), "taps": j.taps, "line_keep": j.get("line_keep", 0.34),
				"eye_a": j.get("eye_a", Vector4(-1, -1, -1, -1)), "eye_b": j.get("eye_b", Vector4(-1, -1, -1, -1))}))
		await _drawn()
		var second: Array = []
		var colors: Array = []
		for i in batch.size():
			var tex := ImageTexture.create_from_image(first[i].get_texture().get_image())
			colors.append(tex)
			second.append(_pass(tex, batch[i].dots, REL, {"radius": float(batch[i].get("radius", 7))}))
		await _drawn()
		for i in batch.size():
			sheets[batch[i].name] = {"color": colors[i], "dots": batch[i].dots,
				"relief": ImageTexture.create_from_image(second[i].get_texture().get_image())}
			first[i].queue_free()
			second[i].queue_free()
		done += batch.size()
		progress.call(float(done) / jobs.size())

func _drawn() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

func _pass(tex: Texture2D, dots: Vector2i, shader: Shader, params: Dictionary) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = dots
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = dots
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = shader
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	r.material = m
	vp.add_child(r)
	add_child(vp)
	return vp
