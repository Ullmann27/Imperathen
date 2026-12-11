extends SceneTree

const Gallery := preload("res://scripts/ui/figure_gallery.gd")
const Registry := preload("res://scripts/visuals/meshy_character_registry.gd")
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const Equipment := preload("res://scripts/visuals/meshy_equipment.gd")
## Owner decision of 05.12.2026: the gallery shows every finished Meshy figure
## and every Meshy weapon and gear item, each only through the table that
## admits it in play. These are the finished sets on disk today, each pinned
## to its own face independently of the registry.
const FINISHED_FIGURES := {"sextus":"unit_legacy_blacksmith", "vibius":"unit_legacy_tunic_villager",
	"julia":"story_julia", "silvanus":"story_silvanus", "aurelia":"story_aurelia", "decimus":"story_decimus",
	"cassia":"story_cassia", "severus":"story_severus", "magister_titus":"story_titus",
	"gaius":"story_gaius", "felix":"story_felix", "octavia":"story_octavia",
	"hilarus":"story_town_freedman", "marcellus":"story_town_servant", "leontius":"story_town_farmer",
	"cassian":"story_town_greying_man", "titus":"story_town_cloth_merchant", "naso":"story_town_townsman", "livia":"story_town_woman",
	"combat:player":"combat_hero", "combat:legionary":"combat_legionary", "combat:raider":"combat_raider",
	"combat:archer":"combat_archer", "combat:spearman":"combat_spearman", "combat:officer":"combat_officer",
	"youth:story_player_youth":"story_player_youth", "youth:story_marcus":"story_marcus"}
## Owner rule: only Meshy's own rig and Meshy's clips may move. The 15-bone
## armature of build_meshy_people.py and its generated clips are not allowed.
const MESHY_RIG := "SmartRigArmature"
const SELF_BUILT_RIG := "MeshyRig"
## The two residents the gallery held before 05.12.2026. Their files are still
## on the self-built rig (task #48), so they stand as a still, never animated.
const STILL_FIGURES := ["sextus","vibius"]
const GEAR_ITEMS := ["weap_roman_gladius_pompeii","weap_roman_spatha","weap_roman_pugio","weap_roman_pilum","gear_roman_scutum",
	"gear_roman_cavalry_lance","gear_roman_cavalry_oval_shield","gear_roman_signum","weap_germanic_hand_axe",
	"gear_germanic_round_shield","weap_germanic_spear","gear_sling"]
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
	var originals := _expected_originals()
	var shown_paths := {}
	for group in gallery._section.item_count:
		gallery._section.select(group)
		gallery._section.item_selected.emit(group)
		for i in gallery._picker.item_count:
			gallery._picker.select(i)
			gallery._picker.item_selected.emit(i)
			ids[gallery.current_id] = true
			var image: Texture2D = gallery._image.texture
			if originals.has(gallery.current_id):
				var v = gallery._model_view
				var expected: String = originals[gallery.current_id]
				_check(Gallery.original_path(gallery.current_id) == expected, "Gallery names the admitted file of " + gallery.current_id)
				if strict:
					_check(v.actor_id == gallery.current_id and v.model_path == expected and is_instance_valid(v.model) and v.model.scene_file_path == expected, "The authenticated original loads only its own LOD0 file: " + gallery.current_id)
					_check(image == null and not gallery._missing.visible and v.bounds.size.y > 0.01 and v._camera.size >= v.bounds.size.y, "Native gallery frame encompasses " + gallery.current_id)
					_check(gallery._title.text == Gallery.caption(gallery.current_id).name and gallery._title.text != "Figur" and gallery._caption.text.contains(v.summary()), "Named caption for " + gallery.current_id)
					var shown_text: String = gallery._caption.text
					_check(not shown_text.contains("weap_") and not shown_text.contains("gear_") and not shown_text.contains("Knochen") and not shown_text.contains("Clip"), "The caption speaks to the player, without asset ids or debug text: " + gallery.current_id)
					shown_paths[v.model_path] = true
					if gallery.current_id.begins_with("gear:"):
						_check(v.clip.is_empty() and v.model.find_children("*","AnimationPlayer",true,false).is_empty(), "Meshy item stands as a static prop: " + gallery.current_id)
					else:
						await _check_figure(v, expected, gallery.current_id)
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
	for id: String in originals:
		_check(ids.has(id), "Every admitted Meshy original is listed: " + id)
	if strict:
		for id: String in FINISHED_FIGURES:
			var own := Registry.PATH % [FINISHED_FIGURES[id], 0]
			_check(originals.get(id, "") == own and ids.has(id), "Finished Meshy figure is on show with its own face: " + id)
		for asset: String in GEAR_ITEMS:
			_check(ids.has("gear:" + asset), "Meshy item is on show: " + asset)
	# The cast tables stay the only admission: a complete family that no table
	# names, and a named family without its files, are not shown.
	_check(not shown_paths.has(Registry.PATH % ["unit_roman_signifer", 0]), "A complete family no cast table admits stays out of the gallery")
	# A combat role whose file is on the self-built rig is not shown at all,
	# found from the file itself rather than from the gallery's own list.
	for role: String in Registry.COMBAT_CAST:
		var file := Registry.PATH % [Registry.COMBAT_CAST[role], 0]
		if Cast.combat_complete(role) and _rig(file) != MESHY_RIG:
			_check(not ids.has("combat:" + role) and not shown_paths.has(file), "A combat figure without Meshy's rig stays out of the gallery: " + role)
			_check(not gallery._model_view.present_combat(role) and not is_instance_valid(gallery._model_view.model), "The view refuses a combat figure without Meshy's rig: " + role)
	if strict:
		_check(not ids.has("combat:axe_fighter") and not shown_paths.has(Registry.PATH % ["unit_germanic_axe_fighter", 0]), "The axe fighter on the self-built rig is not on show")
	for id: String in ["terentia","philon","rutilus","malchio"]:
		_check(Cast.complete(id) == ids.has(id), "A named original is listed only with its complete set: " + id)
	_check(ids.size() == 10 + originals.size() and ids.has("sextus") and ids.has("vibius"), "The five youth origin pairs and every admitted Meshy original exhaust the gallery")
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


## What the cast tables admit today, derived without the gallery's own lists.
func _expected_originals() -> Dictionary:
	var expected := {}
	for id: String in Registry.OWNER_STORY:
		if Cast.complete(id):
			expected[id] = Registry.PATH % [Registry.OWNER_STORY[id], 0]
	for role: String in Registry.COMBAT_CAST:
		var file := Registry.PATH % [Registry.COMBAT_CAST[role], 0]
		if Cast.combat_complete(role) and _rig(file) == MESHY_RIG:
			expected["combat:" + role] = file
	for asset: String in [Registry.PLAYER_YOUTH, Registry.YOUTH_FRIEND]:
		if Registry.has_complete_set(asset) and _rig(Registry.PATH % [asset, 0]) == MESHY_RIG:
			expected["youth:" + asset] = Registry.PATH % [asset, 0]
	for asset: String in GEAR_ITEMS:
		if ResourceLoader.exists(Equipment.PATH % [asset, 0], "PackedScene"):
			expected["gear:" + asset] = Equipment.PATH % [asset, 0]
	return expected


func _check_figure(v, path: String, id: String) -> void:
	var asset := path.get_file().trim_suffix("_0.glb")
	_check(Registry.has_complete_set(asset), "Listed figure has all four tiers: " + id)
	var skeletons: Array = v.model.find_children("*","Skeleton3D",true,false)
	var skeleton: Skeleton3D = skeletons[0] if not skeletons.is_empty() else null
	var skinned := false
	for mesh: MeshInstance3D in v.model.find_children("*","MeshInstance3D",true,false):
		if mesh.skin != null and skeleton != null and mesh.get_node_or_null(mesh.skeleton) == skeleton:
			skinned = true
	_check(skinned and skeleton != null and v.bone_count == skeleton.get_bone_count(), "Listed figure is skinned to the skeleton of its own file: " + id)
	var player := v.model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	var rig := String(skeleton.get_parent().name) if skeleton != null and skeleton.get_parent() != null else ""
	if rig == SELF_BUILT_RIG:
		# Nothing of the self-built rig moves: no clip is applied, every bone
		# keeps the rest of the file, and the caption says what it is.
		_check(id in STILL_FIGURES, "Only the residents held before stand on the self-built rig: " + id)
		var quiet := player == null or (not player.is_playing() and player.assigned_animation == &"")
		_check(v.still and v.clip.is_empty() and quiet and _at_rest(skeleton) and v.summary().contains("wartet auf Meshy-Rig"), "A resident on the self-built rig stands still in the rest pose of his file: " + id)
		await _frames()
		_check((player == null or not player.is_playing()) and _at_rest(skeleton), "The still stays still: " + id)
		return
	_check(rig == MESHY_RIG and _finger_joints(skeleton) > 0 and not v.still, "Listed figure stands on Meshy's own rig with finger joints: " + id)
	var idle: Animation = player.get_animation("idle") if player != null and player.has_animation("idle") else null
	_check(idle != null and v.clip == "idle" and player.assigned_animation == "idle" and player.is_playing()
		and idle.resource_path.begins_with(path + "::") and idle.get_track_count() > 0 and _drives_only(idle, player, skeleton)
		and player.get_animation_library_list().size() == 1 and player.has_animation_library(&""), "Listed figure plays the imported Meshy idle clip of its own file on its own rig: " + id)
	var start: float = player.current_animation_position if player != null else 0.0
	await _frames()
	_check(player != null and player.is_playing() and player.current_animation_position > start, "The imported idle advances: " + id)
	var loadout: Array = Equipment.LOADOUTS.get(asset, [])
	if not loadout.is_empty() and Equipment.has_complete_set(asset):
		var held: Array = []
		for attachment: Node3D in v.equipment:
			held.append(str(attachment.get_meta("asset_id", "")))
		var own: Array = []
		for item: Dictionary in loadout:
			own.append(str(item.asset))
		_check(held == own and v.model.is_ancestor_of(v.equipment[0]), "Combat figure holds its own Meshy loadout: " + id)


## The armature that holds the skeleton of a figure file, read from the file.
func _rig(path: String) -> String:
	if not ResourceLoader.exists(path, "PackedScene"):
		return ""
	var figure := (load(path) as PackedScene).instantiate() as Node3D
	var skeletons := figure.find_children("*","Skeleton3D",true,false)
	var rig := String(skeletons[0].get_parent().name) if not skeletons.is_empty() and skeletons[0].get_parent() != null else ""
	figure.free()
	return rig


func _at_rest(skeleton: Skeleton3D) -> bool:
	for bone in skeleton.get_bone_count():
		if not skeleton.get_bone_pose(bone).is_equal_approx(skeleton.get_bone_rest(bone)):
			return false
	return true


func _finger_joints(skeleton: Skeleton3D) -> int:
	var count := 0
	for bone in skeleton.get_bone_count():
		var joint := skeleton.get_bone_name(bone).to_lower()
		if joint.contains("finger") or joint.contains("thumb") or joint.contains("index"):
			count += 1
	return count


## Every track of the clip moves a bone of this very skeleton and nothing else.
func _drives_only(clip: Animation, player: AnimationPlayer, skeleton: Skeleton3D) -> bool:
	var base := player.get_node_or_null(player.root_node)
	if base == null:
		return false
	for track in clip.get_track_count():
		var target := clip.track_get_path(track)
		if base.get_node_or_null(NodePath(String(target).get_slice(":", 0))) != skeleton or target.get_subname_count() != 1:
			return false
		if skeleton.find_bone(String(target.get_subname(0))) < 0:
			return false
	return true


func _finish() -> void:
	game.queue_free()
	await _frames()
	print("FIGURE_GALLERY_RESULT checks=%d failures=%d real_textures=%s" % [checks,failures,strict])
	quit(1 if failures else 0)
