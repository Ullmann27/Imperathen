extends Control
## Private Android test host. The arena scene is the unchanged game implementation.
const Arena := preload("res://scripts/world/marcus_arena.gd")
var arena: Arena
var background: ColorRect
var menu: CenterContainer
var start_button: Button

func _ready() -> void:
	background = ColorRect.new()
	background.color = Color("1c1917")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	menu = CenterContainer.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	menu.add_child(column)
	var heading := Label.new()
	heading.text = "IMPERATHEN · ARENA QA"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 34)
	column.add_child(heading)
	var info := Label.new()
	info.text = "Marcus-Soloübung · Keine Kampagne · Keine Spielstände"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(info)
	start_button = Button.new()
	start_button.text = "Marcus in der Arena spielen"
	start_button.custom_minimum_size = Vector2(365, 58)
	start_button.pressed.connect(open_arena)
	column.add_child(start_button)
	if not Arena.originals_installed():
		start_button.disabled = true
		info.text = "QA-Test nicht verfügbar · Originalressourcen fehlen"

func open_arena() -> void:
	if is_instance_valid(arena) or not Arena.originals_installed():
		return
	arena = Arena.new()
	arena.leave_requested.connect(close_arena)
	menu.hide()
	background.hide()
	add_child(arena)

func close_arena() -> void:
	if not is_instance_valid(arena):
		return
	remove_child(arena)
	arena.queue_free()
	arena = null
	menu.show()
	background.show()
