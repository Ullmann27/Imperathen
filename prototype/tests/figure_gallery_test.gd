extends SceneTree

const Gallery := preload("res://scripts/ui/figure_gallery.gd")
var failures := 0
var checks := 0
var strict := true
var game


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("Use disposable XDG_DATA_HOME and IMPERATHEN_ISOLATED_TEST=1.")
		quit(2)
		return
	strict = not "--fallback-only" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _frames() -> void:
	await process_frame
	await process_frame
	await process_frame


func _button(label: String) -> Button:
	for node in game.ui._screen.find_children("*","Button",true,false):
		if node.text == label:
			return node
	return null


func _click(label: String) -> void:
	var button := _button(label)
	_check(button != null and not button.disabled, "Available button: " + label)
	if button:
		button.pressed.emit()


func _run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(960,540)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _frames()
	game.ui.handle_back() # Intro to real, connected main menu.
	await _frames()
	var menu_state: Dictionary = game.model.data.duplicate(true)
	_click("Extras")
	await _frames()
	_click("Figuren")
	await _frames()
	var gallery = game.ui._screen.find_child("FigureGallery",true,false)
	_check(game.screen == "menu" and game.ui._view_state == "gallery","Gallery opens over main menu")
	var ids := {}
	for group in gallery._section.item_count:
		gallery._section.select(group)
		gallery._section.item_selected.emit(group)
		for i in gallery._picker.item_count:
			gallery._picker.select(i)
			gallery._picker.item_selected.emit(i)
			ids[gallery.current_id] = true
			var image: Texture2D = gallery._image.texture
			if gallery.current_id in Gallery.OWNER_IDS:
				var v = gallery._model_view
				var expected := "unit_legacy_blacksmith" if gallery.current_id == "sextus" else "unit_legacy_tunic_villager"
				if strict:
					_check(v.actor_id == gallery.current_id and v.model_path == "res://assets/meshy/characters/%s_0.glb" % expected and is_instance_valid(v.model), "The authenticated adult loads only their own LOD0 original")
					_check(image == null and not gallery._missing.visible and v.bounds.size.y > 0.01 and v._camera.size >= v.bounds.size.y, "Native gallery frame encompasses " + gallery.current_id)
				else:
					_check(image == null and gallery._missing.visible == not is_instance_valid(v.model),"Missing original stays visibly unavailable")
			elif strict:
				_check(image != null and image.get_width() >= 200 and image.get_height() >= 200 and not gallery._missing.visible,"Load real portrait " + gallery.current_id)
			else:
				_check(gallery._missing.visible == (image == null), "Missing artwork has a visible fallback")
	for home: String in Gallery.ORIGIN_IDS:
		for id: String in Gallery.arrival_ids(home):
			_check(ids.has(id), "Original illustrated youth identity remains accessible: " + id)
	for blocked: String in ["legionary","auxiliary_spear","archer","centurion","signifer","emperor","adult_italia","adult_marcus","caesar","brutus","absent_fixture"]:
		_check(not ids.has(blocked) and Gallery.texture(blocked) == null, "An old or unapproved key cannot display " + blocked)
	_check(ids.size() == 12 and ids.has("sextus") and ids.has("vibius"), "The five youth origin pairs and the two verified originals exhaust the gallery")
	var before: String = gallery.current_id
	_click("Nächste ›")
	_check(before != gallery.current_id,"Next changes image")
	_click("‹ Vorige")
	_check(before == gallery.current_id,"Previous restores image")
	root.size = Vector2i(480,840)
	await _frames()
	_check(gallery._body.vertical and gallery.current_id == before and gallery._stage.size.y > 150,"Portrait layout survives resize with room for art")
	root.size = Vector2i(960,540)
	await _frames()
	_click("Zurück")
	await _frames()
	_check(game.ui._view_state == "menu_extras" and game.model.data == menu_state,"Return to Extras without mutating campaign")
	_click("Zum Hauptmenü")
	await _frames()
	_check(game.ui._screen.find_child("OriginPicker",true,false) == null,"Uncast origins cannot be picked in the primary title flow")
	# Rejected even if an old caller directly assigns the policy input.
	game.ui.origin_id = "wa"
	_click("Neues Leben")
	if not game._village_cast_ready():
		await _frames()
		_check(game.screen == "cast_notice" and not game.session_started and game.model.data == menu_state, "Incomplete village cast shows its visible notice and leaves the campaign closed")
		_click("Zum Hauptmenü")
		await _frames()
		_check(game.screen == "menu","The casting notice returns to the real menu")
		# The current public menu cannot enter a rejected cast. Exercise the
		# normal journal renderer with an independent, complete world state.
		var fixture := preload("res://scripts/domain/world_model.gd").new()
		fixture.new_game("wa",true,true)
		game.ui.update_state(fixture.data)
		game.ui._show_journal(false)
		await _frames()
		for id: String in ["hero_wa","aki"]:
			_check(game.ui._screen.find_child("Journal_"+id,true,false) != null, "Archived Wa arrival " + id)
		_click("Aki")
		await _frames()
		gallery = game.ui._screen.find_child("FigureGallery",true,false)
		_check(gallery.current_id == "aki" and gallery._picker.item_count == 2, "Archived companion is the selected arrival illustration")
		_click("Zurück")
		await _frames()
		_check(game.ui._view_state == "journal","Archive gallery returns to its journal")
		fixture.new_game("italia",true,true)
		fixture.data.player.age = 18
		game.ui.update_state(fixture.data)
		game.ui._show_journal(false)
		await _frames()
		_check(game.ui._screen.find_child("Journal_hero_italia",true,false) != null and game.ui._screen.find_child("Journal_marcus",true,false) != null, "Adult journal preserves illustrated youth history")
		_check(game.ui._screen.find_child("Journal_adult_italia",true,false) == null and game.ui._screen.find_child("Journal_adult_marcus",true,false) == null, "Adult journal omits both rejected adult pictures")
		game.ui.show_dialog("Begegnung","Ein Gespräch.",[{"label":"Helfen","action":"companion_help"}])
		_check(game.ui._screen.find_child("Speaker_marcus",true,false) == null,"Adult encounter avoids a present-day youth portrait")
		_check(game.model.data == menu_state and not game.session_started,"Archive inspection has no effect on a live or saved campaign")
		_finish()
		return
	if game.ui._view_state == "dialog":
		_click("Neues Leben beginnen")
	await _frames()
	_check(game.model.data.origin_id == "wa" and game.model.data.player.age == 12,"New game retains selected origin and age")
	game._opening_skip()
	game._opening_next()
	await _frames()
	var unchosen: Dictionary = game.model.data.companion.duplicate(true)
	game.world.action_requested.emit("companion_interact",{})
	await _frames()
	var speaker: TextureRect = game.ui._screen.find_child("Speaker_aki",true,false)
	_check(game.screen == "dialog" and game.ui._view_state == "dialog","First encounter opens through the live world signal")
	_check(not strict or (speaker != null and speaker.texture != null),"Wa encounter shows Aki")
	_check(game.model.data.companion == unchosen,"Portrait display leaves the encounter undecided")
	_click("Ich komme später wieder")
	await _frames()
	game._pause()
	_click("Chronik")
	await _frames()
	var saved: Dictionary = game.model.data.duplicate(true)
	for id in ["hero_wa","aki"]:
		var portrait: TextureRect = game.ui._screen.find_child("Journal_"+id,true,false)
		_check(portrait != null and (not strict or portrait.texture != null),"Chronicle arrival portrait " + id)
	_check(game.ui._screen.find_child("Journal_adult_italia",true,false) == null,"Child chronicle excludes adult portraits")
	_click("Aki")
	await _frames()
	gallery = game.ui._screen.find_child("FigureGallery",true,false)
	_check(gallery.current_id == "aki" and gallery._picker.item_count == 2 and "Bei der Ankunft" in gallery._caption.text,"Journal opens the selected companion in the home collection")
	game._on_go_back_requested()
	await _frames()
	_check(game.ui._view_state == "journal" and game.screen == "paused" and game.model.data == saved,"Android Back returns to journal with session frozen")
	var adult_fixture := saved.duplicate(true)
	adult_fixture.origin_id = "italia"
	adult_fixture.player.age = 18
	game.ui.update_state(adult_fixture)
	game.ui._show_journal(false)
	await _frames()
	for id in ["hero_italia","marcus"]:
		_check(game.ui._screen.find_child("Journal_"+id,true,false) != null,"Adult chronicle retains illustrated arrival history " + id)
	for id in ["adult_italia","adult_marcus"]:
		_check(game.ui._screen.find_child("Journal_"+id,true,false) == null,"Adult chronicle omits rejected adult image " + id)
	_click("Figuren")
	await _frames()
	gallery = game.ui._screen.find_child("FigureGallery",true,false)
	_check(gallery._picker.item_count == 2 and game.model.data == saved,"Adult gallery presentation leaves the authority untouched")
	game.ui.show_dialog("Begegnung","Ein Gespräch.",[{"label":"Helfen","action":"companion_help"}])
	await _frames()
	_check(game.ui._screen.find_child("Speaker_marcus",true,false) == null,"Adult encounter avoids a present-day youth portrait")
	_finish()


func _finish() -> void:
	game.queue_free()
	await _frames()
	print("FIGURE_GALLERY_RESULT checks=%d failures=%d real_textures=%s" % [checks,failures,strict])
	quit(1 if failures else 0)
