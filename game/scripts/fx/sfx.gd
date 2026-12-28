class_name Sfx
extends RefCounted

static var host: Node
static var muted := false

static func play(id: String) -> void:
	if muted or host == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/audio/%s.wav" % id)
	p.volume_db = -10.0
	p.finished.connect(p.queue_free)
	host.add_child(p)
	p.play()
