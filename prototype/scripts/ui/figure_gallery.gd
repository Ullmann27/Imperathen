extends MarginContainer

signal closed

const ApprovedResidentView := preload("res://scripts/ui/approved_resident_view.gd")
const ParentWorkbench := preload("res://scripts/ui/parent_model_workbench.gd")
const Registry := preload("res://scripts/visuals/meshy_character_registry.gd")
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const Equipment := preload("res://scripts/visuals/meshy_equipment.gd")
const Origins := preload("res://scripts/strategy/origins.gd")
## Sections after the illustrated arrivals. Each lists only what has a
## complete Meshy file set and passes the cast tables that admit it in play.
const SECTIONS := [["people","Herkunft & Gefährten"],["village","Menschen aus Valdora"],["combat","Kämpfer"],
	["youth","Kinder aus Valdora"],["gear","Waffen & Ausrüstung"]]
const RESIDENTS := {"sextus":["Sextus","Dorfschmied · Valdora"], "vibius":["Vibius","Feldarbeiter · Valdora"],
	"julia":["Julia","Mutter des Jungen · Valdora"], "silvanus":["Silvanus","Vater des Jungen · Valdora"],
	"aurelia":["Aurelia","Heilerin · Valdora"], "decimus":["Decimus","Dorfverwalter · Valdora"],
	"cassia":["Cassia","Händlerin · Valdora"], "severus":["Severus","Wachausbilder · Valdora"],
	"magister_titus":["Magister Titus","Veteran und Ausbilder · Übungsplatz"],
	"gaius":["Gaius","Töpfer · Valdora"], "felix":["Felix","Fassbinder · Valdora"], "octavia":["Octavia","Weinbäuerin · Valdora"],
	"terentia":["Terentia Prima","Lagerverwalterin · Aquileia"], "philon":["Philon","Hafen von Ostia"],
	"rutilus":["Rutilus","Capua"], "malchio":["Malchio","Capua"],
	"hilarus":["Hilarus","Müller · Valdora"], "marcellus":["Marcellus","Lagerarbeiter · Valdora"],
	"leontius":["Leontius","Hirte · Valdora"], "cassian":["Cassian","Schreiber · Valdora"],
	"titus":["Titus","Wagenführer · Valdora"], "naso":["Naso","Ölhändler · Valdora"], "livia":["Livia","Händlerin · Valdora"]}
const COMBAT_ROLES := {"player":["Held","Kampfbesetzung · der Spieler als Erwachsener"],
	"legionary":["Legionär","Kampfbesetzung · Rom"], "raider":["Plünderer","Kampfbesetzung · Überfall"],
	"axe_fighter":["Axtkämpfer","Kampfbesetzung · Germanen"], "archer":["Bogenschütze","Kampfbesetzung · Rom"],
	"spearman":["Speerträger","Kampfbesetzung · Rom"], "officer":["Offizier","Kampfbesetzung · Rom"]}
const YOUTH_NAMES := {"story_player_youth":["Der Junge","Spielfigur der Kindheit · Valdora · 12 Jahre"],
	"story_marcus":["Marcus","Freund des Jungen · Valdora"]}
const GEAR_NAMES := {"weap_roman_gladius_pompeii":["Gladius (Typ Pompeji)","Kurzschwert · Rom"],
	"weap_roman_spatha":["Spatha","Langschwert · Rom"], "weap_roman_pugio":["Pugio","Dolch · Rom"],
	"weap_roman_pilum":["Pilum","Wurfspeer · Rom"], "gear_roman_scutum":["Scutum","Schild der Legion · Rom"],
	"gear_roman_cavalry_lance":["Reiterlanze","Reiterei · Rom"], "gear_roman_cavalry_oval_shield":["Ovalschild der Reiterei","Reiterei · Rom"],
	"gear_roman_signum":["Signum","Feldzeichen · Rom"], "weap_germanic_hand_axe":["Handaxt","Waffe · Germanen"],
	"gear_germanic_round_shield":["Rundschild","Schild · Germanen"], "weap_germanic_spear":["Speer","Waffe · Germanen"],
	"gear_sling":["Schleuder","Fernwaffe"]}
const ORIGIN_IDS := ["italia","germania","han","wa","vistula"]
const FRIENDS := {"italia":"marcus","germania":"albrun","han":"lin","wa":"aki","vistula":"mira"}
const GOLD := Color("#cdaa76")
const CREAM := Color("#f1e6cd")

var origin := "italia"
var age := 12
var from_journal := false
var current_id := "hero_italia"
var filter := "people"
var _ids: Array = []
var _filters: Array[String] = []
var _body := BoxContainer.new()
var _stage := PanelContainer.new()
var _image := TextureRect.new()
var _model_view := ApprovedResidentView.new()
var _missing := Label.new()
var _section := OptionButton.new()
var _picker := OptionButton.new()
var _title := Label.new()
var _caption := Label.new()
var _details := VBoxContainer.new()
var _frame: VBoxContainer
var _back: Button
var _workbench_launcher: Button
var _workbench: ParentWorkbench


static func arrival_ids(home: String, _years: int = 12) -> Array:
	var known_home := home if home in ORIGIN_IDS else "italia"
	return ["hero_" + known_home, FRIENDS[known_home]]


## Named residents with their own complete Meshy set (AdultCast.complete).
static func village_ids() -> Array:
	var result: Array = []
	for id: String in Registry.OWNER_STORY:
		if Cast.complete(id):
			result.append(id)
	return result


## Combat roles with their own complete Meshy set (AdultCast.combat_complete)
## on Meshy's own rig. A role on the self-built rig waits for its Meshy rig.
static func combat_ids() -> Array:
	var result: Array = []
	for role: String in Registry.COMBAT_CAST:
		if Cast.combat_complete(role) and Cast.combat_asset(role) not in ApprovedResidentView.SELF_BUILT_RIGS:
			result.append(ApprovedResidentView.COMBAT_PREFIX + role)
	return result


static func youth_ids() -> Array:
	var result: Array = []
	for asset: String in ApprovedResidentView.YOUTHS:
		if Registry.has_complete_set(asset):
			result.append(ApprovedResidentView.YOUTH_PREFIX + asset)
	return result


static func gear_ids() -> Array:
	var result: Array = []
	for asset: String in ApprovedResidentView.GEAR:
		if ResourceLoader.exists(Equipment.PATH % [asset, 0], "PackedScene"):
			result.append(ApprovedResidentView.GEAR_PREFIX + asset)
	return result


static func section_ids(group: String) -> Array:
	match group:
		"village":
			return village_ids()
		"combat":
			return combat_ids()
		"youth":
			return youth_ids()
		"gear":
			return gear_ids()
	var result: Array = []
	for home: String in ORIGIN_IDS:
		result.append_array(arrival_ids(home))
	return result


## Whether the stage shows a Meshy file for this entry instead of a portrait.
static func is_original(id: String) -> bool:
	return Registry.OWNER_STORY.has(id) or id.begins_with(ApprovedResidentView.COMBAT_PREFIX) \
		or id.begins_with(ApprovedResidentView.YOUTH_PREFIX) or id.begins_with(ApprovedResidentView.GEAR_PREFIX)


## The one LOD0 file the stage may show for an entry; empty for a portrait.
static func original_path(id: String) -> String:
	if Registry.OWNER_STORY.has(id):
		return Registry.PATH % [Registry.OWNER_STORY[id], 0]
	if id.begins_with(ApprovedResidentView.COMBAT_PREFIX):
		var asset := Cast.combat_asset(id.trim_prefix(ApprovedResidentView.COMBAT_PREFIX))
		return "" if asset.is_empty() else Registry.PATH % [asset, 0]
	if id.begins_with(ApprovedResidentView.YOUTH_PREFIX):
		return Registry.PATH % [id.trim_prefix(ApprovedResidentView.YOUTH_PREFIX), 0]
	if id.begins_with(ApprovedResidentView.GEAR_PREFIX):
		return Equipment.PATH % [id.trim_prefix(ApprovedResidentView.GEAR_PREFIX), 0]
	return ""


static func texture(id: String) -> Texture2D:
	# The original illustrated arrival portraits are the youth collection.
	# An old journal key cannot publish an uncast adult portrait by filename.
	for home: String in ORIGIN_IDS:
		if id == "hero_" + home or id == FRIENDS[home]:
			var path := "res://assets/portraits/%s.webp" % id
			return load(path) as Texture2D if ResourceLoader.exists(path,"Texture2D") else null
	return null


static func caption(id: String) -> Dictionary:
	var named: Array = []
	if RESIDENTS.has(id):
		named = RESIDENTS[id]
	elif id.begins_with(ApprovedResidentView.COMBAT_PREFIX):
		named = COMBAT_ROLES.get(id.trim_prefix(ApprovedResidentView.COMBAT_PREFIX), [])
	elif id.begins_with(ApprovedResidentView.YOUTH_PREFIX):
		named = YOUTH_NAMES.get(id.trim_prefix(ApprovedResidentView.YOUTH_PREFIX), [])
	elif id.begins_with(ApprovedResidentView.GEAR_PREFIX):
		named = GEAR_NAMES.get(id.trim_prefix(ApprovedResidentView.GEAR_PREFIX), [])
	if named.size() == 2:
		return {"name":named[0], "context":named[1]}
	for home in ORIGIN_IDS:
		var people: Dictionary = Origins.PEOPLES[home]
		if id == "hero_" + home:
			return {"name":"Hauptfigur · %s" % people.name, "context":"Illustration · Bei der Ankunft · 12 Jahre"}
		if id == FRIENDS[home]:
			return {"name":people.companion,"context":"Illustration · Bei der Ankunft · %s" % people.name}
	return {"name":"Figur", "context":""}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		add_theme_constant_override("margin_" + edge,16)
	_frame = VBoxContainer.new()
	_frame.add_theme_constant_override("separation",10)
	add_child(_frame)
	var header := HBoxContainer.new()
	_frame.add_child(header)
	var heading := Label.new()
	heading.text = "Figuren"
	heading.add_theme_font_size_override("font_size",30)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	_back = _button("Zurück",_go_back)
	_back.name = "GalleryBack"
	header.add_child(_back)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation",16)
	_frame.add_child(_body)
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.size_flags_stretch_ratio = 1.9
	var matte := StyleBoxFlat.new()
	matte.bg_color = Color("#272b28")
	matte.border_color = Color("#645d50")
	matte.set_border_width_all(1)
	_stage.add_theme_stylebox_override("panel",matte)
	_body.add_child(_stage)
	_image.name = "CurrentPortrait"
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_stage.add_child(_image)
	_stage.add_child(_model_view)
	_model_view.hide()
	_missing.text = "Bild noch nicht verfügbar"
	_missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_missing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stage.add_child(_missing)
	_details.add_theme_constant_override("separation",10)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(_details)
	_section.name = "PortraitCategory"
	_picker.name = "PortraitChoice"
	for menu in [_section,_picker]:
		menu.fit_to_longest_item = false
		menu.custom_minimum_size.y = 42
		menu.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_details.add_child(menu)
	for spec: Array in SECTIONS:
		if spec[0] == "people" or not section_ids(spec[0]).is_empty():
			_filters.append(spec[0])
			_section.add_item(spec[1])
	if from_journal:
		_filters.append("journal")
		_section.add_item("Mein Lebensweg")
	_section.item_selected.connect(func(index: int): _set_filter(_filters[index]))
	_picker.item_selected.connect(func(index: int): _select(index))
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_color_override("font_color",CREAM)
	_title.add_theme_font_size_override("font_size",22)
	_details.add_child(_title)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_color_override("font_color",GOLD)
	_details.add_child(_caption)
	var navigation := HBoxContainer.new()
	_details.add_child(navigation)
	for spec in [["‹ Vorige",-1],["Nächste ›",1]]:
		var delta := int(spec[1])
		var button := _button(spec[0],_step.bind(delta))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		navigation.add_child(button)
	if not from_journal and ParentWorkbench.available():
		_workbench_launcher = _button("Eltern-Werkstatt", _open_workbench)
		_details.add_child(_workbench_launcher)
	resized.connect(_resize)
	_resize()
	_set_filter(filter, current_id)
	_back.grab_focus.call_deferred()


func dismiss_workbench() -> bool:
	if not is_instance_valid(_workbench):
		return false
	_frame.remove_child(_workbench)
	_workbench.queue_free()
	_workbench = null
	_body.show()
	_back.text = "Zurück"
	_back.grab_focus.call_deferred()
	return true


func _go_back() -> void:
	if not dismiss_workbench():
		closed.emit()


func _open_workbench() -> void:
	if from_journal or not ParentWorkbench.available():
		_workbench_launcher.hide()
		return
	var workbench := ParentWorkbench.new()
	workbench.name = "ParentModelWorkbench"
	workbench.hide()
	_frame.add_child(workbench)
	if not workbench.present("Julia"):
		workbench.queue_free()
		_workbench_launcher.hide()
		return
	_workbench = workbench
	_workbench.source_unavailable.connect(_close_unavailable_workbench)
	_body.hide()
	_workbench.show()
	_back.text = "Zurück zu Figuren"
	_back.grab_focus.call_deferred()


func _close_unavailable_workbench() -> void:
	dismiss_workbench()
	_workbench_launcher.hide()


func _button(title: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 42
	button.pressed.connect(callable)
	return button


func _resize() -> void:
	_body.vertical = size.x < 610 and size.y > size.x
	_details.add_theme_constant_override("separation",5 if size.y < 500 else 10)


func _set_filter(group: String, prefer: String = "") -> void:
	filter = group if group in _filters else "people"
	_ids = arrival_ids(origin,age) if filter == "journal" else section_ids(filter)
	_section.select(_filters.find(filter))
	_picker.clear()
	for id in _ids:
		var label := String(caption(id).name)
		_picker.add_item(label)
	if _ids.is_empty():
		_model_view.clear_model()
		_image.texture = null
		_image.hide()
		_missing.text = "Keine Originalmodelle installiert"
		_missing.show()
		_title.text = ""
		_caption.text = ""
		return
	_select(maxi(0,_ids.find(prefer)))


func _step(delta: int) -> void:
	if not _ids.is_empty():
		_select(posmod(_picker.selected + delta,_ids.size()))


func _select(index: int) -> void:
	current_id = _ids[index]
	_picker.select(index)
	_image.texture = texture(current_id)
	_image.visible = _image.texture != null
	var modelled := is_original(current_id)
	var showing_model := _present(current_id) if modelled else false
	if not modelled:
		_model_view.clear_model()
	_missing.text = "Originalmodell nicht verfügbar" if modelled else "Porträt nicht verfügbar"
	_missing.visible = _image.texture == null and not showing_model
	if _image.texture != null and OS.is_debug_build() and OS.has_feature("android"):
		RenderingServer.frame_post_draw.connect(_report_drawn.bind(current_id,_image.texture),CONNECT_ONE_SHOT)
	var data := caption(current_id)
	_title.text = data.name
	_caption.text = data.context
	if showing_model:
		_caption.text += "\n" + _model_view.summary()
		var held: Array[String] = []
		for asset: String in _model_view.held_assets():
			held.append(String(GEAR_NAMES.get(asset, ["Meshy-Gegenstand"])[0]))
		if not held.is_empty():
			_caption.text += " · trägt " + ", ".join(held)


func _present(id: String) -> bool:
	if id.begins_with(ApprovedResidentView.COMBAT_PREFIX):
		return _model_view.present_combat(id.trim_prefix(ApprovedResidentView.COMBAT_PREFIX))
	if id.begins_with(ApprovedResidentView.YOUTH_PREFIX):
		return _model_view.present_youth(id.trim_prefix(ApprovedResidentView.YOUTH_PREFIX))
	if id.begins_with(ApprovedResidentView.GEAR_PREFIX):
		return _model_view.present_gear(id.trim_prefix(ApprovedResidentView.GEAR_PREFIX))
	return _model_view.present(id)

func _report_drawn(id: String, shown: Texture2D) -> void:
	if is_visible_in_tree() and current_id == id and _image.texture == shown:
		print("IMPERATHEN_GALLERY_PORTRAIT " + id)
