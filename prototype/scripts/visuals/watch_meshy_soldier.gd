extends Node3D
## One man of the market street watch (city_watch_patrol.gd), shown as the
## owner's own Meshy fighter for his role (MeshyCharacters.COMBAT_CAST via
## AdultCast): the officer leads, legionaries and spearmen follow. These are
## the same commissioned figures that stand in the I-00 legion (i00_legion.gd).
## Casting decision by Heinz, 10.12.2026: these fighters may play the market
## watch (tests/adult_cast_inventory_test.gd, scope market_watch).
##
## The watch used to borrow the rejected company and frontier bodies of the
## battle formations (soldier_visual.gd). Those stay locked behind
## ADMITTED_FORMATION_CAST and are never loaded here.
##
## Each body keeps its own Meshy skeleton and its own Meshy clips: nothing is
## posed, keyed or animated by hand. The patrol only says which clip and where
## in it: a walking clip follows the ground the body actually covered divided
## by the figure's own measured stride (MeshyCharacters.OWNER_STRIDES), every
## other clip is advanced on the simulation clock at its recorded speed.

const Characters := preload("res://scripts/visuals/meshy_character_registry.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const MeshyRigRepair := preload("res://scripts/visuals/meshy_rig_repair.gd")
const CharacterMotion := preload("res://scripts/visuals/character_motion.gd")
## Patrol role (city_watch_patrol.gd) -> combat role of COMBAT_CAST.
const ROLES := {"officer": "officer", "spear": "spearman", "heavy": "legionary"}
const LOOPING := ["idle", "march"]
const BLEND := 0.2

var role := "heavy"
var detail := 1
var state := ""
var player: AnimationPlayer
var _body: Node3D


## Every figure the watch can field is installed with all four tiers.
static func cast_complete() -> bool:
	for combat: String in ROLES.values():
		if not AdultCast.combat_complete(combat):
			return false
	return true


func _ready() -> void:
	if _body == null:
		_replace_body()


func configure(new_role: String, _appearance_seed: int = 0) -> void:
	var resolved := new_role if ROLES.has(new_role) else "heavy"
	if resolved == role and _body != null:
		return
	role = resolved
	_replace_body()


func set_detail(level: int) -> void:
	level = clampi(level, 0, 3)
	if level == detail and _body != null:
		return
	detail = level
	_replace_body()


## The COMBAT_CAST figure that plays this man.
func asset() -> String:
	return AdultCast.combat_asset(str(ROLES.get(role, "legionary")))


## Metres one cycle of this figure's own walking clip covers on its feet.
func stride(clip: String = "march") -> float:
	return Characters.owner_stride(asset(), clip)


## Recorded length of one of this figure's own clips in seconds (0 if absent).
func clip_length(clip: String) -> float:
	if player == null or not player.has_animation(clip):
		return 0.0
	return player.get_animation(clip).length


## Shows the clip at the given share of its length. Looping clips wrap.
func present(pose: String, phase: float, _delta: float) -> void:
	if player == null:
		return
	var clip := pose if player.has_animation(pose) else "idle"
	if not player.has_animation(clip):
		return
	var looping := clip in LOOPING
	var length := player.get_animation(clip).length
	if length <= 0.0:
		return
	if state != clip or player.assigned_animation != clip:
		player.play(clip, BLEND if not state.is_empty() else 0.0)
		state = clip
	var target := (fposmod(phase, 1.0) if looping else clampf(phase, 0.0, 1.0)) * length
	var forward := target - player.current_animation_position
	if looping:
		forward = fposmod(forward, length)
	if forward < 0.0 or forward > length * 0.5:
		player.seek(target, true)
		player.advance(0.0)
	else:
		player.advance(forward)


func _replace_body() -> void:
	if _body != null:
		remove_child(_body)
		_body.free()
	_body = null
	player = null
	state = ""
	var figure := asset()
	if figure.is_empty() or not Characters.has_complete_set(figure):
		return
	var packed := load(Characters.tier_path(figure, detail)) as PackedScene
	if packed == null:
		return
	_body = packed.instantiate() as Node3D
	if _body == null:
		return
	# Meshy's auto-rigger ties some skin to helper bones no clip moves.
	MeshyRigRepair.repair(_body)
	_body.name = "MeshyFigure"
	add_child(_body)
	var players := _body.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	player = players[0] as AnimationPlayer
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# Private clip maps: the imported library is shared with every other user
	# of this file (the I-00 legion). Only the loop mode of a copy differs.
	for library_name: StringName in player.get_animation_library_list():
		var library := player.get_animation_library(library_name).duplicate() as AnimationLibrary
		for clip_name: StringName in library.get_animation_list():
			var mode := Animation.LOOP_LINEAR if str(clip_name) in LOOPING else Animation.LOOP_NONE
			var source := library.get_animation(clip_name)
			var playback := CharacterMotion.playback_animation(source, mode)
			if playback != source:
				library.remove_animation(clip_name)
				library.add_animation(clip_name, playback)
		player.remove_animation_library(library_name)
		player.add_animation_library(library_name, library)
