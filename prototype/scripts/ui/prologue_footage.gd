extends Control
## Optional authenticated production footage beneath the same narrator, captions and choices.
## The stage and Main own the cutscene clock. A late/missing film reveals that live stage.
const INSERTS := {
	"i00_detail":{"path":"res://assets/cinematic/valdora_films/botschaft.ogv","start":0.0,"seconds":5.0}
}
var screen := VideoStreamPlayer.new()
var _key := ""
var _consumed := false
var _paused := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.expand = true
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	screen.finished.connect(func(): screen.hide())
	resized.connect(_cover)
	screen.hide()
	_cover()

func _cover() -> void:
	var scale_factor := maxf(size.x/16.0,size.y/9.0)
	screen.size = Vector2(16,9)*scale_factor
	screen.position = (size-screen.size)*.5

func reset() -> void:
	_key = ""
	_consumed = false
	screen.stop()
	screen.hide()
	screen.stream = null

func pause_cut(value: bool) -> void:
	_paused = value
	screen.paused = value

func cue(beat: Dictionary, fraction: float, reduce_motion: bool) -> void:
	var id := str(beat.get("id",""))
	if id != _key:
		reset()
		_key = id
	if reduce_motion or not INSERTS.has(id):
		if screen.visible: screen.hide()
		if screen.is_playing(): screen.stop()
		return
	var spec: Dictionary = INSERTS[id]
	var elapsed := (fraction-float(spec.start))*float(beat.duration)
	if elapsed < 0: return
	if elapsed >= float(spec.seconds):
		if screen.visible:
			screen.hide()
			screen.stop()
		_consumed = true
		return
	if _consumed: return
	_consumed = true
	# A resumed, substantially advanced cut returns directly to the live camera.
	# Ogg Theora offers no reliable random access on all Android decoders.
	if elapsed>.45 or not ResourceLoader.exists(spec.path): return
	var asset := load(str(spec.path)) as VideoStream
	if asset == null: return
	screen.stream = asset
	screen.show()
	screen.play()
	screen.paused = _paused
