extends Node3D
## Presentation of a domain person. The enclosing body owns collision and movement.

const COLORS := {"italia":"a45c47","germania":"809081","han":"ad9865","wa":"e0d1b7","vistula":"797b78"}
const COMPANION_COLORS := {"italia":"ddd0ab","germania":"91907a","han":"8197a4","wa":"d4c7ac","vistula":"ac6853"}
const HAIR := {"italia":["",""],"germania":["","braid"],"han":["knot","knot"],"wa":["tie","tie"],"vistula":["braid","braid"]}
const COMPANIONS := {"italia":"marcus","germania":"albrun","han":"lin","wa":"aki","vistula":"mira"}
const LOOPS := ["idle","march","run","talk","work","retreat"]
## Clips of Meshy's animation library that stand in turn for one of the game's
## clips, where the figure's file carries them (order of use; "idle" twice so
## the plain stance stays the usual one).
const CIVIL_YOUTH_FILES := "res://assets/characters/hero_meshy_italia_civil_"
const CIVIL_YOUTH_LIBRARY := "hero_meshy_italia_civil"
## "work": Meshy library clips that stay in place (catalog root_travel_m under
## 0.19 m), in turn, for figures whose own file has no work clip (the fruit
## basket pick left out: without a basket the arms spread and a shawl opens,
## render 05.12.2026); before them
## an own procedural arm cycle (imported_work) stood in (05.12.2026).
const CLIP_VARIANTS := {"idle": ["idle", "idle", "idle2"], "talk": ["talk", "talk2", "talk3"], "work": ["work", "collect_object", "male_bend_over_pick_up"]}
## Standing with nothing to do: bought Meshy actions take turns with the plain
## stance, each played once through: a scratch at the head (Confused Scratch),
## a stretch of both arms (Idle 2), breathing and looking about, calm stances.
## Chosen on the rendered image; fighting stances and raised hands left out.
## Widened 06.12.2026 with more of the bought library, again chosen on the
## rendered image (Decimus with mantle, Aurelia with skirt; scratchpad
## idlecheck): calm stances Idle 7, 9 and 11, a shrug, looking about puzzled,
## a hand to the hip. Left out after the image: the crouched and boxing
## stances (Idle 5, 8, 10, 13), the raised waving hand (Idle 15), a lean with
## the arm stretched out (Idle 1), drinking without a cup, the headache, the
## happy sway.
const IDLE_BREAKS := ["idle", "idle_3", "confused_scratch", "idle2", "short_breathe_and_look_around", "idle", "idle_7", "idle_4", "idle_2", "shrug", "idle2",
	"long_breathe_and_look_around", "idle_9", "idle", "idle_6", "look_around_dumbfounded", "idle_11", "hand_on_hip_gesture", "idle", "idle_12"]
## Breaks a figure leaves out: a mantle or shawl bound to the arms opens like
## a wing when both arms go up in the stretch (seen on the render, 04.12.2026).
const IDLE_BREAK_SKIP := {"story_severus": ["idle_2"], "story_decimus": ["idle_2"], "story_julia": ["idle_2"]}
## The player's youth: his file's own stance is motion capture (ACCAD). He
## takes these Meshy stances and breaks only where his own file carries them,
## ordered on his own Meshy rig: carried over from the library through his
## bridge they turn his feet sideways (seen on the render, 04.12.2026).
const YOUTH_IDLE_BREAKS := ["idle_3", "idle_6", "confused_scratch", "idle_12", "short_breathe_and_look_around", "idle_4", "idle_2", "idle_6", "long_breathe_and_look_around"]
## The player as the Meshy village boy (05.12.2026). His own file carries idle,
## look, march, run, wave, catch_breath and kneel; every other clip the game
## asks of him is a clip of Meshy's animation library carried over to his rig
## (MeshyMotions), in turn where several are listed. Measured on his rig: all
## stand in place except the fall (scratchpad boyprobe, 05.12.2026).
const PLAYER_YOUTH_CLIPS := {"talk": ["talk_with_hands_open", "talk_with_right_hand_open", "talk_with_left_hand_raised"],
	"gather": ["male_bend_over_pick_up"], "work": ["male_bend_over_pick_up"], "attack": ["right_jab_from_guard"],
	"train": ["punch_combo"], "block": ["block2"], "hit": ["face_punch_reaction"], "death": ["dying_backwards"]}
## His fist and kick techniques, each a Meshy library clip: [clip, second the
## technique starts from (guard), second the blow lands, second the guard is
## back, foot that leaves the floor]. The clip plays at its own speed from the
## guard to the guard (11.12.2026): the technique lasts as long as that part of
## the clip, and the domain's contact frames and hit window are measured on the
## clip as shown (melee_strike_bake.gd, kits youth_meshy and hero_meshy).
## Before, the clip was stretched or squeezed (0.50x-1.81x) so its blow landed
## in the middle of the wool-tunic boy's active window. Landing seconds measured
## on his rig: the striking hand, elbow or foot furthest forward. The grown
## player on his own Meshy figure (combat_hero, Meshy's rig) strikes with the
## same library clips. Meshy has no headbutt; the boy does not offer it
## (YouthOutfit.MESHY_WITHOUT_CLIP).
## elbow_strike swings his left elbow across the chest twice: forward from
## left to right (centre at 0.66 s, 0.47 m ahead, drawn back from 0.27 s) and
## back again (centre at 1.05 s). The left elbow was timed on the return
## swing and started at 0.60 s, inside the forward swing, so the shown blow
## landed 0.06 s into the technique, 0.40 s before its contact (11.12.2026).
## It plays the drawn back forward swing now; the return swing is not part of
## it.
const PLAYER_YOUTH_TECHNIQUES := {
	"jab_left": ["left_jab_from_guard", 0.25, 0.567, 1.25, ""],
	"jab_right": ["right_jab_from_guard", 0.25, 0.65, 1.25, ""],
	"hook_left": ["left_hook_from_guard", 0.0, 0.283, 1.0, ""],
	"hook_right": ["right_upper_hook_from_guard", 0.4, 0.767, 1.5, ""],
	"uppercut_left": ["left_uppercut_from_guard", 0.1, 0.4, 1.1, ""],
	"uppercut_right": ["right_uppercut_from_guard", 0.3, 0.667, 1.0, ""],
	"elbow_left": ["elbow_strike", 0.27, 0.66, 0.9, ""],
	"elbow_right": ["elbow_strike", 1.1, 1.433, 2.0, ""],
	"front_kick": ["boxing_guard_right_straight_kick", 0.4, 0.767, 1.25, "R"],
	"side_kick": ["spartan_kick", 0.25, 0.667, 1.25, "R"],
	"high_kick": ["step_in_high_kick", 0.1, 0.583, 1.25, "L"]}
## Parked at the clip's own speed (11.12.2026, owner decision open): measured as
## shown, step_in_high_kick fails two unchanged melee checks. Its kicking foot
## never touches the floor (lowest sole vertex 5.3 cm above it for the boy, 1.1
## cm and rising for the grown player), so the bake counts 7.4/9.3 cm of air
## travel as support slip; and the unchanged clip itself keeps the pelvis 3.6
## cm (boy) and 4.0 cm (grown player) outside the stance line (limit 2 cm). It
## keeps the route it had: the boy's clip timed onto the shared technique clock
## with the wool-tunic boy's contact, the grown player's measured pose.
const NATURAL_TEMPO_PARKED := ["high_kick"]
# Company-authored locomotion cycles: one full cycle advances this many metres
# (art/soldiers/build.py STRIDES, shared by the battle soldiers).
const COMPANY_STRIDES := {"march":1.30,"run":1.75,"retreat":1.48}
const FacialMotion := preload("res://scripts/visuals/facial_motion.gd")
const LineMoods := preload("res://scripts/story/line_moods.gd")
const HeadGaze := preload("res://scripts/visuals/head_gaze.gd")
const PoseDress := preload("res://scripts/visuals/pose_dress.gd")
const SocialFocus := preload("res://scripts/visuals/social_focus.gd")
const ResidentIdentity := preload("res://scripts/visuals/resident_identity.gd")
const CharacterMotion := preload("res://scripts/visuals/character_motion.gd")
const Motion18Profile := preload("res://scripts/visuals/motion18_profile.gd")
## Start/stop/brake/turn-in-place phases come from the one shared pure
## transition in LocomotionGraph; this presentation only maps them onto the
## existing clips. The enclosing body keeps its own movement authority.
const LocomotionPhases := preload("res://scripts/character_core/locomotion_graph.gd")
signal locomotion_phase_changed(previous: int, current: int)
## Raw rad/s, same split as CharacterCore's TURN state.
const PHASE_TURN_THRESHOLD := 0.22
const START_BLEND := 0.14
const BRAKE_SETTLE_BLEND := 0.30
const TURN_RELEASE_BLEND := 0.18
const YouthSoleContact := preload("res://scripts/visuals/youth_sole_contact.gd")
const AuthoredGround := preload("res://scripts/visuals/authored_ground.gd")
const HandPose := preload("res://scripts/visuals/hand_pose.gd")
const PartyGear := preload("res://scripts/visuals/party_gear.gd")
const PracticeGear := preload("res://scripts/visuals/practice_gear.gd")
const ResidentFootwear := preload("res://scripts/visuals/resident_footwear.gd")
const ServiceGear := preload("res://scripts/visuals/service_gear.gd")
const GearVisuals := preload("res://scripts/visuals/gear_visuals.gd")
const MeshyCharacters := preload("res://scripts/visuals/meshy_character_registry.gd")
## A figure on its own Meshy clips has its sole down while the ankle is at most
## this far above its standing height (world_foot_supported).
const OWN_SOLE_DOWN_M := 0.015
const MeshyMotions = preload("res://scripts/visuals/meshy_motion_library.gd")
const ForearmTwist = preload("res://scripts/visuals/forearm_twist.gd")
const MeshyRigRepair = preload("res://scripts/visuals/meshy_rig_repair.gd")
const HandCare = preload("res://scripts/visuals/hand_care.gd")
const HandleHook = preload("res://scripts/visuals/handle_hook.gd")
## The neighbour's basket as it is carried: its size, and where its handle
## stands above the rim, in the basket's own metres.
const BASKET_SIZE := 0.75
## Metres in Gaius's posed wrist frame. All four original skins share this
## basket contact; the four knuckles follow its measured wicker arc.
const GAIUS_BASKET_CONTACT := Vector3(.027142, .074443, -.019830)
const GAIUS_BASKET_KNUCKLES := {"Index":-9.49,"Middle":19.11,"Ring":14.42,"Pinky":-17.60}
const BASKET_HANDLE_FROM_M := 0.19
const BASKET_HANDLE_HALF_M := 0.067
## Half the width of a hand on the handle, in world metres.
const BASKET_HAND_HALF_M := 0.03
const MeshyEquipment := preload("res://scripts/visuals/meshy_equipment.gd")
const RaiderStrike := preload("res://scripts/domain/raider_strike.gd")
const MarcusModel := preload("res://scripts/visuals/marcus_model.gd")
const MESHY_YOUTH_PATH := "res://assets/characters/hero_meshy_italia_%d.glb"
const YouthOutfit := preload("res://scripts/visuals/youth_outfit.gd")
const CombatRules := preload("res://scripts/domain/combat_actions.gd")
## Outfits of the same original youth: identical 35-joint rig, MoCap clips and
## sole calibration, each with its own LOD meshes and retarget report. The
## original Meshy look ("armoured") stays the default; "civil" is the D-032 wool
## tunic for the campaign start (tools/characters/build_youth_civil_outfit.py).
## A later outfit adds an entry here and a rule in youth_outfit.gd.
const MESHY_YOUTH_OUTFITS := YouthOutfit.RESOURCES
# ACCAD measured cycle distance, retargeted to the original 1.50 m youth.
# The retarget report and the source-specific test verify these values.
const YOUTH_MOCAP_STRIDES := {"march":1.36795,"run":2.38253}
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const FRONTIER_PATH := "res://assets/characters/frontier_%s_%d.glb"
const PARENT_PATH := "res://assets/characters/frontier_parent_%s_%d.glb"
const APPEARANCES := ["civilian_man", "civilian_woman", "elder", "legionary", "officer", "spearman", "archer"]
const CLOTH_TINTS := [Color(1.0, 1.0, 1.0), Color(0.72, 0.90, 1.10), Color(1.10, 0.75, 0.60), Color(0.75, 1.05, 0.79), Color(1.15, 1.06, 0.76), Color(0.76, 0.73, 0.84)]
const RESIDENT_HEIGHTS := [0.97, 1.03, 1.0, 0.95, 1.04, 0.99]
const LOD_DISTANCES := [11.0,23.0,44.0]
const ENEMY_CUE_BLENDS := {"block":0.32,"hit":0.18,"attack":0.12}
## The combat cast's own Meshy reactions (combat_*.glb carry 22 clips each),
## taken in turn per blow or fall instead of one clip for every hit. Measured
## on their pelvis tracks (10.12.2026): hit and hit_reaction_b stay in place
## and end standing; hit_reaction drifts 1.0 m sideways and stays out, the
## stance would pull the body back across the floor. death falls 0.65 m
## forward and dying_backwards 0.85 m backward, both end lying (pelvis about
## 0.2 m above the floor). knock_down stays out: its root starts 1.4 m from
## the body and ends 2.1 m away, so the body would jump at its first frame
## (seen in the rendered check of 10.12.2026).
const COMBAT_REACTIONS := {"hit": ["hit", "hit_reaction_b"], "death": ["death", "dying_backwards"]}
## A reaction clip whose root starts farther than this from its rest place
## would make the body jump on its first frame.
const REACTION_START_LIMIT := 0.15
const COMBAT_CAST_FILES := "res://assets/meshy/characters/combat_"
## Beyond the pelvis drift a fallen body still reaches shoulders and crown.
const FALL_BODY_REACH := 0.9
## A fall is tested at this height above the figure's floor: low enough for
## benches and walls, above the ground the body lands on.
const FALL_PROBE_HEIGHT := 0.35
const ENEMY_RECOVER_BLEND := 0.16
const ENEMY_STEP_OFF_PHASE := 0.32
const OVERLAY_FADE_FROM := deg_to_rad(120.0)
const OVERLAY_FADE_TO := deg_to_rad(170.0)
const OVERLAY_RATE := deg_to_rad(240.0)
const CROWD_LOD_DISTANCES := [6.0,15.0,30.0]
static var scenes := {}
## Detail tiers loading on a worker thread ahead of the camera: {path: true}.
static var _tier_loads := {}
## Live VillagePerson nodes. When the last one goes (scene change, quit),
## every background clip carry-over and tier load is settled first.
static var _live_people := 0
## Library clips a conversation uses (conversation_performance.gd), carried
## over ahead of the rest.
const CONVERSATION_CLIPS := ["listening_gesture", "agree_gesture", "talk_with_right_hand_open", "talk_with_hands_open", "talk_with_left_hand_raised"]
static var materials := {}
static var _far_foot_contacts := {}
var role := "player"
var home := "italia"
var age := 12
var identity := "player"
var profile := "balanced"
var detail := -1
var body: Node3D
var animator: AnimationPlayer
var _animation_sources: Dictionary = {}
var active_model_path := ""
var clip := "idle"
var _file_clip := "idle"
var _variant_turn := 0
var _variant_left := 0.0
## Which of the figure's own reaction clips the next blow or fall takes.
var _reaction_turn := -1
var phase := 0.0
var speed := 0.0
var _remaining := 0.0
var _check_lod := 0.0
var _posed := false
var _blade: MeshInstance3D
var _face := FacialMotion.new()
var _gaze := HeadGaze.new()
var _social_focus := SocialFocus.new()
var _cloth_targets: Array[Dictionary] = []
var _cloth_weight := Vector2.ZERO
var _pose_dress := PoseDress.new()
var _motion := CharacterMotion.new()
var _motion18 := Motion18Profile.new()
var _motion18_id := ""
var _motion18_elapsed := 0.0
var _motion18_weight := 0.0
var _motion18_stopping := false
var _motion18_bones := 0

var _gait_comparison: RefCounted
var _carrying_jug := false
var _carrying_basket := false
## Arm hold weight for the jug; eases pickup/set-down over CARRY_BLEND_TIME.
var _carry_weight := 0.0
const CARRY_BLEND_TIME := 0.22
const ResidentActivity := preload("res://scripts/visuals/resident_activity.gd")
var _resident_prop_kind := ""
var _resident_prop: Node3D
var _hands := HandPose.new()
var _grasp_memory := {}
var _grasp_tick := 0
## What the hands work on. The head turns to it for as long as the owner of
## the action repeats the call every frame; no call, no gaze.
var _work_gaze := Vector3.INF
var _work_gaze_goal := Vector3.INF
var _work_gaze_age := 99
var _work_anchor := Vector3.INF
var _work_lean := 0.0
## Measurement switch (before/after); production keeps it on.
var work_gaze_enabled := true
var _turn_rate := 0.0
var _automatic_turn_rate := true
var _previous_motion_yaw := INF
var _stride_turn_rate := 0.0
var locomotion_phase: int = LocomotionPhases.Phase.IDLE
var _phase_acceleration := 0.0
var _phase_previous_speed := 0.0
var _phase_has_previous := false
var _turn_contacts_active := false
var _terrain_floor_offset := 0.0
var _combat_id := ""
var _combat_progress := 0.0
var _combat_duration := 0.0
var _combat_external := false
var _authored_combat_anchors: Dictionary = {}
## Transient presentation before the existing domain attack starts. Neither
## this pose nor its crossfade books stamina, time, contact or damage.
var _combat_preparing := ""
const COMBAT_ENTRY_SECONDS := 0.12
var _has_sword := false
var _has_shield := false
var _lod_profile := ""
var face_seed := 0
var appearance_id := ""
var appearance_variation := 0
## Catalog identity only for named Italian adult residents; no new save fields.
var resident_id := ""
var _city_role := ""
var _city_wealth := -1
var look: Dictionary = {}
var _resident_tempo := 1.0
var _resident_walk_style := preload("res://scripts/visuals/resident_walk_style.gd").new()
var _loaned_gear := false
var _gear_nodes: Array[Node3D] = []
var meshy_asset_id := ""
var _meshy_youth := false
## Outfit actually shown, and the one the game asked for (they differ only
## when the requested variant is not installed in this build).
var youth_outfit := "armoured"
var requested_youth_outfit := "armoured"
var _conversation_focused := false
## Film actors retain the original near rig until the director releases them.
var _cinematic_detail := false
var _armed_style := ""
## Retimed raider blow: the clip's measured contact frame is reached after
## _strike_windup seconds, then the follow-through plays at its own speed.
var _strike_windup := 0.0
var _strike_contact := 0.0
var _strike_elapsed := 0.0
var _armed_sequence := 0
var _service_gear := false
var _service_nodes: Array[Node3D] = []
var _market_gear: Array = []
var _market_nodes: Array[Node3D] = []
var _service_external := false
var _motion_identity := ""
var _npc_floor_frame := -1
var _npc_floor_at := Transform3D.IDENTITY
var _npc_floor_drop := INF
var _npc_floor_contact := KinematicCollision3D.new()
## The controlled arena Marcus also plants his original boots through a standing practice cue.
var fit_marcus_arena_floor := false
## 0..1: both hands held out palm up (see _apply_presenting_hands).
var presenting_hands := 0.0
## The training arena keeps its own Marcus; the village friend is another figure.
var arena_marcus := false
var youth_ground_floor_y := INF
var _youth_soles := YouthSoleContact.new()
var _overlay_offsets: Array[Quaternion] = []
var _overlay_rig := 0
var _overlay_style := ""
var _overlay_phase := 0.0


func _init() -> void:
	_live_people += 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_live_people = maxi(0, _live_people - 1)
		if _live_people == 0:
			settle_background_work()


## Collects every background job this script started (Meshy clip carry-overs,
## tier loads), so nothing is left for Godot's exit to wait on.
static func settle_background_work() -> void:
	MeshyMotions.settle_all()
	for wanted: String in _tier_loads.keys():
		_collect_tier(wanted, true)
	_tier_loads.clear()


func _ready() -> void:
	add_to_group("village_people")
	_sync_gaze_physics()


func configure(kind: String, origin: String, years: int) -> void:
	if role == kind and home == origin and age == years and body:
		return
	if role != kind or home != origin:
		set_resident_prop("")
		clear_gaze_target()
	role = kind
	_sync_gaze_physics()
	resident_id = ""
	meshy_asset_id = ""
	look = {}
	_resident_tempo = 1.0
	home = origin
	age = years
	identity = COMPANIONS.get(home,"marcus") if role == "companion" else ("hero_"+home if role == "player" else role)
	if role == "companion" and home == "italia" and age < 18 and not arena_marcus and MeshyCharacters.youth_friend_installed():
		meshy_asset_id = MeshyCharacters.YOUTH_FRIEND
	if role == "player" and _meshy_youth and YouthOutfit.runtime_outfit(home, age, requested_youth_outfit) == YouthOutfit.MESHY:
		youth_outfit = YouthOutfit.MESHY
		meshy_asset_id = MeshyCharacters.PLAYER_YOUTH
	_reload(maxi(0,detail))


func configure_appearance(new_appearance: String, variation: int = 0) -> void:
	var selected := new_appearance if new_appearance in APPEARANCES else ""
	var selected_variation := posmod(variation, 18)
	if selected == appearance_id and selected_variation == appearance_variation and face_seed == variation and body:
		return
	resident_id = ""
	look = {}
	_resident_tempo = 1.0
	appearance_id = selected
	face_seed = variation
	appearance_variation = selected_variation
	if not appearance_id.is_empty():
		identity = "resident_%s_%d" % [appearance_id, appearance_variation]
	_reload(maxi(0, detail))


func configure_meshy(stable_id: String) -> bool:
	# Keep authored child/player identity and retain the current live fallback
	# until a complete imported derivative set exists.
	var selected := stable_id if age >= 18 and role not in ["player", "companion"] and MeshyCharacters.owner_asset_allowed(stable_id, resident_id) and MeshyCharacters.has_complete_set(stable_id) and MeshyEquipment.has_complete_set(stable_id) else ""
	if age >= 18 and not selected.is_empty() and not AdultCast.accepts(resident_id, MeshyCharacters.PATH % [selected, 0]) and not _combat_accepts(MeshyCharacters.PATH % [selected, 0]):
		selected = ""
	# A rejected override must not remove the already loaded named original.
	# Explicit clearing and the other Meshy actor routes retain their contract.
	if selected.is_empty() and not stable_id.is_empty() and _uses_owner_civilian():
		return false
	if selected != meshy_asset_id:
		meshy_asset_id = selected
		_reload(maxi(0, detail))
	return not selected.is_empty()


## A named adult who is no village resident (a trainer, an officer): shown only
## as his own approved figure. Without that figure nobody stands in for him.
func configure_named_adult(named_id: String, years: int) -> bool:
	configure("resident", "italia", years)
	if years < 18 or not AdultCast.complete(named_id):
		return false
	resident_id = named_id
	meshy_asset_id = str(MeshyCharacters.OWNER_STORY[named_id])
	identity = "resident_" + named_id
	_reload(maxi(0, detail))
	return is_instance_valid(body)


func configure_meshy_youth(enabled: bool = true, outfit: String = "") -> bool:
	# Exact adolescent identity; this is not an adult or companion morph.
	# An empty outfit keeps the current request (the armoured original by default).
	if not outfit.is_empty():
		requested_youth_outfit = outfit if MESHY_YOUTH_OUTFITS.has(outfit) else "armoured"
	var shown := YouthOutfit.runtime_outfit(home, age, requested_youth_outfit)
	var selected := enabled and role=="player" and not shown.is_empty()
	# The Meshy boy is a figure on Meshy's rig: his id gives him the library
	# clips, the measured ground and the hand limits of the other Meshy figures.
	var asset := MeshyCharacters.PLAYER_YOUTH if selected and shown == YouthOutfit.MESHY else ""
	var asset_changed := role == "player" and (asset != meshy_asset_id and (not asset.is_empty() or meshy_asset_id == MeshyCharacters.PLAYER_YOUTH))
	if selected!=_meshy_youth or (selected and shown!=youth_outfit) or asset_changed:
		_meshy_youth = selected
		youth_outfit = shown
		if asset_changed:
			meshy_asset_id = asset
		if selected or is_instance_valid(body):
			_reload(maxi(0,detail))
	return selected


static func youth_outfit_installed(outfit: String) -> bool:
	return YouthOutfit.installed(outfit)


func youth_path(level: int) -> String:
	return String(MESHY_YOUTH_OUTFITS[youth_outfit].path) % level


func configure_resident(origin: String, years: int, new_appearance: String, variation: int = 0, camera: Camera3D = null, actor_uid: String = "", city_role: String = "", city_wealth: int = -1) -> void:
	# Resident population builders already know the complete identity. Configure
	# it atomically so they never load an unused generic body or a near LOD first.
	var selected := new_appearance if new_appearance in APPEARANCES else ""
	var selected_variation := posmod(variation, 18)
	var seed_value := variation if actor_uid.is_empty() else actor_uid.hash()
	var named_id := actor_uid.trim_prefix("vil:")
	# A named figure is either drawn from the resident identities or brings
	# its own approved model with its own look.
	if origin != "italia" or years < 18 or not (ResidentIdentity.has_person(named_id) or MeshyCharacters.OWNER_STORY.has(named_id)):
		named_id = ""
	var assigned_asset := MeshyCharacters.story_asset(named_id, origin, years, selected)
	# Existing military call sites may still select their own vetted model.
	# Do not carry the old person's Meshy body into a new resident identity.
	if assigned_asset.is_empty() and named_id == resident_id and face_seed == seed_value and not MeshyCharacters.is_owner_civilian(meshy_asset_id):
		assigned_asset = meshy_asset_id
	var changed := face_seed != seed_value or role != "resident" or home != origin or age != years or appearance_id != selected or appearance_variation != selected_variation or resident_id != named_id or meshy_asset_id != assigned_asset or _city_role != city_role or _city_wealth != city_wealth
	if role != "resident":
		clear_gaze_target()
	role = "resident"
	_sync_gaze_physics()
	face_seed = seed_value
	home = origin
	age = years
	appearance_id = selected
	appearance_variation = selected_variation
	identity = "resident_%s_%d" % [appearance_id, appearance_variation] if not appearance_id.is_empty() else "resident"
	resident_id = named_id
	meshy_asset_id = assigned_asset
	look = {} if resident_id.is_empty() else ResidentIdentity.look(resident_id, appearance_id, appearance_variation, age)
	_city_role = city_role
	_city_wealth = city_wealth
	if resident_id.is_empty() and not city_role.is_empty() and actor_uid.begins_with("c") and actor_uid.substr(1).is_valid_int():
		look = ResidentIdentity.city_look(actor_uid,appearance_id,variation,age,city_role,city_wealth)
	# A catalog entry may not replace the live roster anatomy or equipment.
	if str(look.get("kind", "")) != appearance_id:
		look = {}
	_resident_tempo = 1.0
	if not look.is_empty():
		var stable_id := str(look.get("id",resident_id))
		identity = "resident_" + stable_id
		var stable := float(absi(stable_id.hash()) % 100003) / 100003.0
		_resident_tempo = 0.92 + 0.16 * fposmod(stable * 7.31, 1.0)
		if not body and clip == "idle" and not _posed:
			phase = stable
	if not changed and body:
		refresh_lod(camera)
		return
	var level := detail if detail >= 0 else 2
	if is_instance_valid(camera) and is_inside_tree() and camera.is_inside_tree():
		level = _distance_lod(global_position.distance_to(camera.global_position))
		_lod_profile = profile
	_reload(level)


func _frontier_identity() -> String:
	# The new civilian anatomy is adult. Existing youth characters keep their
	# original age route and cannot accidentally receive an adult resident mesh.
	if age < 18:
		return ""
	if not appearance_id.is_empty():
		return appearance_id
	if home == "italia":
		return {"mentor": "officer", "recruit": "spearman", "enemy": "legionary"}.get(role, "")
	return ""


func _path(level: int) -> String:
	# Marcus is a separate authored identity, never the private player model.
	if role == "companion" and meshy_asset_id == MeshyCharacters.YOUTH_FRIEND:
		return MeshyCharacters.tier_path(meshy_asset_id, level)
	# The arena Marcus never stands in for the village boy: without the boy's
	# own figure he is absent, not replaced.
	if role == "companion" and home == "italia" and age < 18 and not arena_marcus:
		return ""
	if role == "companion" and home == "italia" and MarcusModel.installed():
		return MarcusModel.PATH % level
	if age >= 18:
		if AdultCast.complete(resident_id):
			# The roster decides the anatomy: a named figure stands only where it
			# was cast, by configure_resident through story_asset (the roster's
			# appearance is the figure's) or by configure_named_adult. A roster
			# entry of another kind is not shown as that person; like every adult
			# without a figure of their own, it stays absent.
			if meshy_asset_id != str(MeshyCharacters.OWNER_STORY[resident_id]):
				return ""
			var adult_path := MeshyCharacters.tier_path(MeshyCharacters.OWNER_STORY[resident_id], level)
			return adult_path if AdultCast.accepts(resident_id, adult_path) else ""
		return _combat_cast_path(level)
	if role == "regional_worker":
		var worker_name := home + "_farmer" if home in ["han", "wa"] else "farmer"
		return "res://assets/landscape/" + worker_name + ".glb"
	if role not in ["player", "companion"] and not meshy_asset_id.is_empty():
		var meshy_path := MeshyCharacters.path_for(meshy_asset_id, age, level)
		if not meshy_path.is_empty():
			return meshy_path
	if home == "italia":
		# A missing or unassigned youth does not stand for a named character.
		# The original player outfit and the original companion bind separately.
		if role == "player" and _meshy_youth and age >= 12 and youth_outfit_installed(youth_outfit):
			return youth_path(level)
		return ""
	return _legacy_path(level)


## Combat roles this unnamed adult may fill (MeshyCharacters.COMBAT_CAST).
## Named residents never fill one; the first role is the default figure.
func combat_roles() -> Array[String]:
	var roles: Array[String] = []
	if age < 18 or (not resident_id.is_empty() and MeshyCharacters.OWNER_STORY.has(resident_id)):
		return roles
	if role == "player" and home == "italia":
		roles.append("player")
	elif role in ["enemy", "recruit", "mentor"] and home == "italia":
		roles.append("legionary")
	elif role == "enemy" and home == "germania":
		roles.append_array(["raider", "axe_fighter"])
	return roles


func _combat_accepts(path: String) -> bool:
	for combat: String in combat_roles():
		if AdultCast.combat_complete(combat) and AdultCast.accepts_combat(combat, path):
			return true
	return false


func _combat_cast_path(level: int) -> String:
	# An explicitly chosen combat figure first (the axe fighter), then the
	# role's own commissioned figure. Without it the fighter is absent.
	if not meshy_asset_id.is_empty():
		var chosen := MeshyCharacters.tier_path(meshy_asset_id, level)
		if _combat_accepts(chosen):
			return chosen
	var roles := combat_roles()
	if roles.is_empty() or not AdultCast.combat_complete(roles[0]):
		return ""
	return MeshyCharacters.tier_path(AdultCast.combat_asset(roles[0]), level)


func _legacy_path(level: int) -> String:
	if role in ["mentor","recruit","enemy"]:
		var equipment := "officer" if role == "mentor" else ("spear" if role == "recruit" else "heavy")
		if level >= 2:
			return "res://assets/village_characters/%s_%d.glb" % [equipment,level]
		var lod: String = ["near","mid"][level]
		return "res://assets/soldiers/%s_%s.glb" % [equipment,lod]
	return "res://assets/village_characters/villager_%d.glb" % level


func _reload(level: int) -> void:
	_gaze.restore()
	_motion18.restore()
	# Every caller (including resident reconfiguration) must respect the
	# director's near-rig pin, not just the periodic distance update.
	level = 0 if _cinematic_detail else clampi(level, 0, 3)
	var saved_phase := phase
	var previous_path := active_model_path
	var contacts := _motion.capture_world_contacts() if body and _motion_identity==identity else {}
	var transition := _motion.capture_lod_transition() if body and _motion_identity==identity and level!=detail else {}
	var previous_scale := body.scale if body else Vector3.ONE
	var previous_detail := detail
	var path := _path(level)
	if path.is_empty():
		_withhold_body(level)
		return
	var replacement := _instantiate(path)
	if not replacement and is_instance_valid(body) and _motion_identity == identity and previous_detail >= 0:
		# A broken import of another tier is not a request to change the
		# person. Keep a working instance of the same family and retry via
		# the normal distance policy; never replace it with a legacy head.
		var old_suffix := "_%d.glb" % previous_detail
		var new_suffix := "_%d.glb" % level
		if previous_path.ends_with(old_suffix) and path.ends_with(new_suffix) and previous_path.trim_suffix(old_suffix) == path.trim_suffix(new_suffix):
			push_warning("Character LOD unavailable; retaining working model: " + path)
			return
	if not replacement and age < 18 and home != "italia" and path != _legacy_path(level):
		path = _legacy_path(level)
		replacement = _instantiate(path)
	if not replacement:
		if age >= 18 or home == "italia":
			_withhold_body(level)
		push_warning("Character model unavailable: " + path)
		return
	var previous_suffix := "_%d.glb" % previous_detail
	var next_suffix := "_%d.glb" % level
	var same_family := previous_path.ends_with(previous_suffix) and path.ends_with(next_suffix) and previous_path.trim_suffix(previous_suffix) == path.trim_suffix(next_suffix)
	var keep_motion18 := not _motion18_id.is_empty() and _motion_identity == identity and same_family and role == "resident" and age >= 18
	if not keep_motion18:
		_clear_motion18()
	# Load and validate before removing the current model. A failed optional
	# asset must not make a visible actor disappear during a quality transition.
	_blade = null
	if body:
		remove_child(body)
		body.free()
	_gear_nodes.clear()
	_service_nodes.clear()
	_market_nodes.clear()
	detail = level
	body = replacement
	active_model_path = path
	body.name = "Model"
	body.rotation.y = PI
	var size_factor := 1.0
	if role in ["player","companion"]:
		size_factor = 1.14 if age >= 18 else 1.0
		if role == "companion": size_factor *= 0.97
		# The friend's own figure is built at his height, and so is every
		# Meshy figure (story and combat cast): the old adult enlargement of
		# the youth body must not stretch a person built at their own size.
		if meshy_asset_id == MeshyCharacters.YOUTH_FRIEND or path.begins_with("res://assets/meshy/characters/"): size_factor = 1.0
	elif active_model_path.begins_with("res://assets/characters/frontier_") and _frontier_identity() in ["civilian_man", "civilian_woman", "elder"]:
		size_factor = 1.14 * float(look.get("height", RESIDENT_HEIGHTS[appearance_variation % RESIDENT_HEIGHTS.size()]))
	body.scale = Vector3.ONE * size_factor
	add_child(body)
	body.position.y = -0.9
	# A figure on its own clips has no foot solver to find the ground: under a
	# collision body its soles belong at the foot of that body's capsule.
	var carried_by := get_parent() as CharacterBody3D
	if carried_by != null and meshy_asset_id in [MeshyCharacters.YOUTH_FRIEND, MeshyCharacters.PLAYER_YOUTH]:
		for shape: Node in carried_by.get_children():
			if shape is CollisionShape3D and (shape as CollisionShape3D).shape is CapsuleShape3D:
				body.position.y = (shape as CollisionShape3D).position.y - ((shape as CollisionShape3D).shape as CapsuleShape3D).height * 0.5 - position.y
				break
	# Military frontier exports stand on soles above their origin (see
	# authored_ground.gd). Procedural civilians use the world-foot solver and
	# the original youth its own sole contact; neither is shifted here.
	if active_model_path.begins_with("res://assets/characters/frontier_") and _frontier_identity() in ["legionary", "officer", "spearman", "archer"]:
		body.position.y -= AuthoredGround.sole_lift(active_model_path, body) * body.scale.y
	animator = body.find_child("AnimationPlayer",true,false) as AnimationPlayer
	_animation_sources.clear()
	if animator and not meshy_asset_id.is_empty():
		# Meshy's own clips do not stand on the floor as delivered.
		MeshyMotions.ground_own(animator, body.find_child("Skeleton3D", true, false) as Skeleton3D, meshy_asset_id)
	elif animator and not _own_fighter().is_empty():
		# Nor do the commissioned fighters' (their fighting stances 2-4 cm deep).
		MeshyMotions.ground_own(animator, body.find_child("Skeleton3D", true, false) as Skeleton3D, _own_fighter())
	# Wrists and fingers stay within what a hand can do, in the motion library and in blends too.
	HandCare.attach(body.find_child("Skeleton3D", true, false) as Skeleton3D, meshy_asset_id)
	# The forearm turns along its length with the hand (figures built with the joints for it).
	ForearmTwist.attach(body.find_child("Skeleton3D", true, false) as Skeleton3D)
	if animator:
		animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for animation_name: StringName in animator.get_animation_list():
			_animation_sources[str(animation_name)] = animator.get_animation(animation_name)
		# Imported scenes share libraries and animations. Own the small name
		# maps; copy an animation only if this actor needs another loop mode.
		for library_name: StringName in animator.get_animation_library_list():
			var library := animator.get_animation_library(library_name).duplicate() as AnimationLibrary
			animator.remove_animation_library(library_name)
			animator.add_animation_library(library_name, library)
		_close_own_loops()
	for shape: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		_style(shape)
	if role == "resident" and active_model_path.begins_with("res://assets/characters/frontier_"):
		ResidentFootwear.apply(body, active_model_path)
	_hands.bind(body, active_model_path)
	if active_model_path.begins_with("res://assets/characters/frontier_") and (level < 2 or not look.is_empty()):
		preload("res://scripts/visuals/roman_faces.gd").apply(body, face_seed, look)
	_face.bind(body, identity)
	# The boy, Julia and Silvanus have their own face (FacialMotion.PERSONAS);
	# every other figure keeps the shared one.
	_face.set_persona(meshy_asset_id if active_model_path.begins_with("res://assets/meshy/characters/") else "")
	_bind_cloth_sway()
	var imported_youth := active_model_path.begins_with("res://assets/characters/hero_meshy_italia_")
	var civilian_motion := role in ["player", "companion", "regional_worker"] or (role == "resident" and _frontier_identity() in ["", "civilian_man", "civilian_woman", "elder"])
	_gait_comparison = null
	var stride_scale := 1.0
	if role in ["resident", "regional_worker"]:
		# Stable across reloads and LODs. Both the foot trajectory and the
		# playback clock receive this scale through CharacterMotion.gait_stride.
		var seed_value := face_seed if role == "resident" else home.hash()
		stride_scale = lerpf(0.97, 1.03, float(posmod(seed_value, 101)) / 100.0)
		if _frontier_identity() == "elder":
			stride_scale *= 0.96
	# The grown player on his own commissioned figure (combat_hero) walks, runs
	# and stands on that figure's own Meshy clips, like the boy and the soldiers
	# (11.12.2026): the civilian solver replaced his run by 130 degrees.
	_motion.bind(body, civilian_motion and not imported_youth and not _uses_owner_civilian() and _own_fighter().is_empty(), identity, stride_scale)
	_motion.settle_npc_landing = role in ["resident", "regional_worker", "companion"]
	_motion.landing_contact_tolerance = OWN_SOLE_DOWN_M if _maps_own_gait_events() else -1.0
	_pose_dress.clear()
	if resident_id == "julia":
		_pose_dress.bind(body)
	var keep_gaze := _motion_identity == identity and not previous_path.is_empty()
	var eye_offsets := MarcusModel.eye_offsets(age >= 18) if MarcusModel.owns(path) else {}
	_gaze.bind(_motion.skeleton if is_instance_valid(_motion.skeleton) else null, keep_gaze, eye_offsets)
	var youth_motion := String(MESHY_YOUTH_OUTFITS[youth_outfit].motion) if imported_youth and MESHY_YOUTH_OUTFITS.has(youth_outfit) else ""
	_youth_soles.bind(body if imported_youth else null, detail, youth_motion)
	_motion_identity = identity
	_motion.restore_world_contacts(contacts)
	# The external tracks target this authored hero family. Never reuse them
	# on a differently weighted Meshy or frontier character by bone name alone.
	_motion.external_gestures = active_model_path.begins_with("res://assets/characters/hero_quality_")
	# Reattach loaned gear before evaluating an existing shield pose on the
	# new skeleton. LOD changes must not silently erase a valid guard.
	_sync_loaned_gear()
	_sync_service_gear()
	_sync_market_gear()
	PartyGear.sync(self, get_meta("party_equipment", {}))
	_play(clip,saved_phase,0)
	_face.pose("attack" if not _combat_id.is_empty() else clip,saved_phase,detail)
	if not _combat_id.is_empty():
		_sample_combat_pose(_combat_id, _combat_progress)
		_hands.set_grip(0.18 + 0.82 * smoothstep(0.0, 0.15, _combat_progress) * (1.0 - smoothstep(0.82, 1.0, _combat_progress)))
	if active_model_path.begins_with("res://assets/meshy/characters/"):
		MeshyEquipment.attach(body, meshy_asset_id, detail)
	if not contacts.is_empty():
		_plant_contacts(0.0)
		# A replacement pose is not another simulation tick. The root may
		# already have moved while phase still names the previous stance.
		# Keep the rendered contact, but preserve its real release history.
		_motion.restore_world_contacts(contacts)
	# Restore the exact displayed crossfade pose only between tiers of the
	# same character family, after sampling and contact reconstruction.
	# Keep the original transition clock; never restart it on each LOD swap.
	if same_family and previous_scale.is_equal_approx(body.scale):
		_motion.restore_lod_transition(transition)
	if keep_motion18:
		if _motion18.bind(_motion.skeleton, _motion18_id, "npc:adult"):
			_motion18_bones = _motion18.apply(_motion18_elapsed, _motion18_weight)
		else:
			_clear_motion18()
	if keep_gaze and not _posed:
		_apply_gaze(0.0)
	_update_pose_dress()
	# Retaining every hero PackedScene would also retain every embedded texture
	# tier. Live instances keep their own references; inactive tiers may unload.
	if path.begins_with("res://assets/characters/hero_quality_") or previous_path.begins_with("res://assets/characters/hero_quality_"):
		for cached_path: String in scenes.keys():
			if cached_path.begins_with("res://assets/characters/hero_quality_") and cached_path != path:
				scenes.erase(cached_path)
	if MarcusModel.owns(path) or MarcusModel.owns(previous_path):
		for cached_path: String in scenes.keys():
			if MarcusModel.owns(cached_path) and cached_path != path:
				scenes.erase(cached_path)
	if path.begins_with("res://assets/characters/hero_meshy_italia_") or previous_path.begins_with("res://assets/characters/hero_meshy_italia_"):
		for cached_path: String in scenes.keys():
			if cached_path.begins_with("res://assets/characters/hero_meshy_italia_") and cached_path!=path:
				scenes.erase(cached_path)
	elif path.begins_with("res://assets/characters/frontier_"):
		var family := "res://assets/characters/frontier_" + _frontier_identity() + "_"
		for cached_path: String in scenes.keys():
			if cached_path.begins_with(family) and cached_path != path:
				scenes.erase(cached_path)
	elif path.begins_with("res://assets/meshy/characters/"):
		var family := MeshyCharacters.family_prefix(meshy_asset_id)
		for cached_path: String in scenes.keys():
			if cached_path.begins_with(family) and cached_path != path:
				scenes.erase(cached_path)
	_warm_library_clips()


## Library clips this figure may play are carried over to its body on worker
## threads now, the conversation's first, so that the frame which first plays
## one does not stop for it (17-68 ms each, several figures at once).
func _warm_library_clips() -> void:
	var asset := _library_asset()
	if not animator or asset.is_empty() or asset == CIVIL_YOUTH_LIBRARY or not is_instance_valid(_motion.skeleton):
		return
	var urgent: Array = CONVERSATION_CLIPS.duplicate()
	for action: String in ["talk", "wave"]:
		urgent.append_array(_variant_list(action))
	MeshyMotions.prepare(animator, _motion.skeleton, asset, urgent, true)
	var later: Array = []
	for action: String in ["idle", "work", "march", "run"]:
		later.append_array(_variant_list(action))
	MeshyMotions.prepare(animator, _motion.skeleton, asset, later)


## A role change can reuse a live node. Release the previous person's rig and
## attachments before that node represents someone whose model is still missing.
func _withhold_body(level: int) -> void:
	detail = level
	active_model_path = ""
	if not is_instance_valid(body):
		return
	_clear_motion18()
	set_resident_prop("")
	_gaze.bind(null)
	_motion = CharacterMotion.new()
	_face = FacialMotion.new()
	_hands = HandPose.new()
	_pose_dress = PoseDress.new()
	_cloth_targets.clear()
	_animation_sources.clear()
	_gear_nodes.clear()
	_market_nodes.clear()
	_service_nodes.clear()
	_blade = null
	animator = null
	_motion_identity = ""
	remove_child(body)
	body.free()
	body = null


func _instantiate(path: String) -> Node3D:
	_collect_tier(path, true)
	if not scenes.has(path):
		if not ResourceLoader.exists(path, "PackedScene"):
			return null
		var scene := load(path) as PackedScene
		if not scene:
			return null
		scenes[path] = scene
	var instance: Node = (scenes[path] as PackedScene).instantiate()
	if instance is Node3D:
		# Skin on Meshy helper bones no clip moves follows the real limb (Titus, archers).
		MeshyRigRepair.repair(instance)
		return instance as Node3D
	instance.free()
	scenes.erase(path)
	return null


func _style(shape: MeshInstance3D) -> void:
	if not shape.mesh: return
	var part := String(shape.name)
	if part.begins_with("Garment_"):
		shape.visible = part == "Garment_"+home
	if part.begins_with("Hair_"):
		var style: String = HAIR.get(home,["",""])[int(role=="companion")]
		shape.visible = part == "Hair_"+style
	if part == "PracticeBlade":
		_blade = shape
		shape.visible = false
	for key in ["Mature","Companion"]:
		var slot := shape.find_blend_shape_by_name(key)
		if slot >= 0:
			shape.set_blend_shape_value(slot,float(age >= 18 if key == "Mature" else role == "companion"))
	for i in range(shape.mesh.get_surface_count()):
		var source := shape.mesh.surface_get_material(i) as StandardMaterial3D
		if not source: continue
		if "CharacterPalette" in source.resource_name:
			source.vertex_color_use_as_albedo = true
		elif source.resource_name == "PortraitSkin":
			var face_id := identity
			if role == "resident": face_id = "hero_" + home
			if age >= 18 and home == "italia": face_id = "adult_marcus" if role == "companion" else "adult_italia"
			if not materials.has(face_id):
				var face := source.duplicate() as StandardMaterial3D
				face.vertex_color_use_as_albedo = false
				face.albedo_texture = load("res://assets/village_characters/faces/%s.webp" % face_id)
				face.roughness = 0.77
				materials[face_id] = face
			shape.set_surface_override_material(i,materials[face_id])
		elif active_model_path.begins_with("res://assets/characters/frontier_") and source.resource_name in ["FrontierCloth", "HeroHair", "FrontierGreyHair"]:
			var key := "%d/frontier/%d" % [source.get_instance_id(), appearance_variation]
			if not look.is_empty():
				key += "/" + str(look.get("id",resident_id))
			var mat: StandardMaterial3D
			if materials.has(key):
				mat = (materials[key] as WeakRef).get_ref() as StandardMaterial3D
			if not mat:
				mat = source.duplicate() as StandardMaterial3D
				if not look.is_empty() and source.resource_name == "FrontierCloth" and not look.get("soldier", false):
					var dye: Color = look.wear.tunic
					mat.albedo_color *= dye
				elif not look.is_empty() and source.resource_name in ["HeroHair", "FrontierGreyHair"]:
					# Existing hair textures already contain strand shading. Use a
					# bounded tint rather than multiplying by a near-black dye.
					var hair: Color = look.hair.color
					var grey := clampf(float(look.hair.grey), 0.0, 1.0)
					mat.albedo_color *= hair.lerp(Color.WHITE, 0.55).lerp(Color(0.90, 0.88, 0.85), grey)
				elif source.resource_name == "FrontierCloth":
					mat.albedo_color *= CLOTH_TINTS[appearance_variation % CLOTH_TINTS.size()]
				elif source.resource_name == "HeroHair":
					var hair_variant := floori(float(appearance_variation) / 6.0) % 3
					mat.albedo_color *= [Color(0.60, 0.52, 0.44), Color(1.0, 0.88, 0.68), Color(0.72, 0.76, 0.76)][hair_variant]
				else:
					mat.albedo_color *= Color(0.84, 0.86, 0.84) if appearance_variation % 2 else Color(1.15, 1.13, 1.09)
				# Inactive LOD textures may unload; live actor overrides own the
				# material. A cache must not retain all four texture tiers forever.
				materials[key] = weakref(mat)
			shape.set_surface_override_material(i, mat)
		elif source.resource_name in ["Civilian_Linen","Overgarment"] or (role == "enemy" and not active_model_path.begins_with("res://assets/characters/frontier_") and not active_model_path.begins_with("res://assets/meshy/characters/")):
			var key := "%d/%s/%s" % [source.get_instance_id(),home,role]
			if not materials.has(key):
				var mat := source.duplicate() as StandardMaterial3D
				var color := Color(COLORS.get(home,"b88753"))
				if role == "companion": color = Color(COMPANION_COLORS.get(home,"ddd0ab"))
				if role == "enemy": color = Color("#a78f79")
				mat.albedo_color = color
				materials[key] = mat
			shape.set_surface_override_material(i,materials[key])


func drive(metres_per_second: float, turn_radians_per_second: float = INF) -> void:
	speed = maxf(0.0, metres_per_second) if is_finite(metres_per_second) else 0.0
	_automatic_turn_rate = not is_finite(turn_radians_per_second)
	_turn_rate = clampf(turn_radians_per_second, -3.0, 3.0) if is_finite(turn_radians_per_second) else 0.0
	if _combat_id.is_empty() and _combat_preparing.is_empty() and not _service_external:
		_posed = false
		# Work and speech are stationary activities. An actual moving body
		# must not glide while its previous gesture is still playing.
		if clip in ["work", "talk"] and speed >= 0.10:
			_conversation_focused = false
			_remaining = 0.0
			var next := _locomotion_clip()
			_play(next, _step_off_phase(next), 0.13)


func set_equipment(sword: bool, shield: bool = false) -> void:
	_has_sword = sword
	_has_shield = shield
	_update_weapon_visibility()


func set_service_gear(enabled: bool) -> void:
	var allowed := enabled and role == "player" and age >= 18
	if allowed == _service_gear:
		return
	_service_gear = allowed
	_has_sword = allowed
	_has_shield = allowed
	if not allowed:
		_service_external = false
	_sync_service_gear()
	_update_weapon_visibility()


func set_market_gear(pieces: Array) -> void:
	var allowed: Array = pieces.duplicate(true) if role == "player" and age >= 18 else []
	if allowed == _market_gear:
		return
	_market_gear = allowed
	_sync_market_gear()


func _sync_market_gear() -> void:
	if not body or (_market_gear.is_empty() and _market_nodes.is_empty()):
		return
	_market_nodes = GearVisuals.attach(body, _market_gear if role == "player" and age >= 18 else [], detail)


func _sync_service_gear() -> void:
	if not body:
		return
	if _service_gear and role == "player" and age >= 18 and _service_nodes.is_empty():
		_service_nodes = ServiceGear.attach(body)
	_update_weapon_visibility()


func _update_weapon_visibility() -> void:
	var authorized := role == "player" and age >= 18
	var armed_action := clip in ["attack","train","block"]
	if is_instance_valid(_blade):
		_blade.visible = _has_sword and authorized and armed_action and (_service_nodes.is_empty() or not _service_gear)
	for node: Node3D in _service_nodes:
		if is_instance_valid(node):
			node.visible = _service_gear and authorized and armed_action


func sample_service_combat(style: String, normalized: float) -> bool:
	if not _service_gear or not _can_armed_style(style):
		return false
	# This sampled pose is owned by the domain clock. Rendering cannot advance
	# the attack independently, even if physics or draw rates differ.
	var accepted := sample_armed_pose(style,normalized)
	_service_external = accepted
	return accepted


func needs_combat_preparation(technique: String) -> bool:
	return technique in CharacterMotion.TECHNIQUES and (_uses_youth_mocap() or not _youth_strike(technique).is_empty())


## The player's Meshy library clip for a technique (PLAYER_YOUTH_TECHNIQUES),
## or []: the Meshy boy, and the grown player on his own Meshy figure.
func _youth_strike(technique: String) -> Array:
	var asset := _strike_library_asset() if role == "player" and animator else ""
	if asset.is_empty() or (asset != MeshyCharacters.PLAYER_YOUTH and technique in NATURAL_TEMPO_PARKED):
		return []
	return PLAYER_YOUTH_TECHNIQUES.get(technique, [])


## Under which name the player carries a strike clip over to his own rig: the
## Meshy boy by his id; the grown player on combat_hero (Meshy's rig, his own
## pick-up calibrates the library) by that figure's id; else none.
func _strike_library_asset() -> String:
	if meshy_asset_id == MeshyCharacters.PLAYER_YOUTH and _uses_owner_civilian():
		return meshy_asset_id
	if age >= 18 and _own_fighter() == str(MeshyCharacters.COMBAT_CAST.player):
		return _own_fighter()
	return ""


## Carries the strike clip over to the player's rig on first use.
func _take_strike_clip(strike: Array) -> bool:
	if strike.is_empty():
		return false
	var key := str(strike[0])
	if animator.has_animation(key):
		# Carried over earlier (conversation layer): its source must be known.
		if not _animation_sources.has(key):
			_animation_sources[key] = animator.get_animation(key)
	elif is_instance_valid(_motion.skeleton) and MeshyMotions.ensure(animator, _motion.skeleton, _strike_library_asset(), key):
		_animation_sources[key] = animator.get_animation(key)
	return animator.has_animation(key)


## Seconds the technique lasts on its own clip: guard to guard at the clip's
## own speed. A parked technique (NATURAL_TEMPO_PARKED) keeps the shared clock.
static func youth_strike_length(technique: String, strike: Array) -> float:
	if technique in NATURAL_TEMPO_PARKED:
		return maxf(0.05, float(CombatRules.TECHNIQUES.get(technique, {}).get("duration", 1.0)))
	return float(strike[3]) - float(strike[1])


## Second of the strike clip for the domain's progress of the technique: the
## clip at its own speed from the guard to the guard. A parked technique keeps
## the timing it had: its blow lands in the middle of the active window.
static func youth_strike_seconds(technique: String, strike: Array, progress: float) -> float:
	if technique not in NATURAL_TEMPO_PARKED:
		return lerpf(float(strike[1]), float(strike[3]), clampf(progress, 0.0, 1.0))
	var rule: Dictionary = CombatRules.TECHNIQUES.get(technique, {})
	var duration := maxf(0.05, float(rule.get("duration", 1.0)))
	var contact := clampf(float(rule.get("windup", 0.0)) + float(rule.get("active", 0.0)) * 0.5, 0.01, duration - 0.01)
	var t := clampf(progress, 0.0, 1.0) * duration
	if t <= contact:
		return lerpf(float(strike[1]), float(strike[2]), t / contact)
	return lerpf(float(strike[2]), float(strike[3]), (t - contact) / (duration - contact))


## The collision owner first stops the body, then asks this existing pose
## owner to settle into the measured first frame. The attack command follows
## only after combat_preparation_ready; active frames never contain a blend.
func prepare_combat(technique: String) -> bool:
	if not needs_combat_preparation(technique) or not _combat_id.is_empty():
		return false
	if _combat_preparing == technique:
		return true
	_gaze.suspend()
	_align_collision_feet()
	_motion.capture_transition(COMBAT_ENTRY_SECONDS)
	_authored_combat_anchors = _canonical_combat_support(technique)
	_motion.reset_world_contacts()
	_combat_preparing = technique
	_service_external = false
	_conversation_focused = false
	_posed = true
	_sample_combat_pose(technique, 0.0, true)
	_ground_youth()
	return true


func combat_preparation_ready(technique: String) -> bool:
	return _combat_preparing == technique and _motion._transition_remaining <= 0.0


func cancel_combat_preparation() -> void:
	if not _combat_preparing.is_empty():
		cancel_action()


func _canonical_combat_support(technique: String = "") -> Dictionary:
	# A frame-zero source reference makes replay, save/resume, LOD and live
	# entry use the same measured support. Capturing the last running frame
	# instead moved both the rendered hand and its pelvis away from the table.
	var strike := _youth_strike(technique)
	if _take_strike_clip(strike):
		# The Meshy boy keeps his feet where the clip's guard puts them: a
		# stepping jab lands from the guard without walking off his spot.
		animator.play(str(strike[0]), 0.0)
		animator.seek(float(strike[1]), true)
		animator.advance(0.0)
		return _motion.capture_authored_support()
	animator.play("idle", 0.0)
	animator.seek(0.0, true)
	animator.advance(0.0)
	return _motion.capture_authored_support()


func sample_combat(technique: String, normalized: float) -> void:
	_set_cloth_sway(Vector2.ZERO)
	_gaze.suspend()
	_align_collision_feet()
	if not technique in CharacterMotion.TECHNIQUES or not is_finite(normalized):
		return
	_service_external = false
	_armed_style = ""
	_conversation_focused = false
	if _combat_id != technique or normalized + 0.00001 < _combat_progress:
		if needs_combat_preparation(technique):
			if _combat_preparing != technique or _authored_combat_anchors.is_empty():
				_authored_combat_anchors = _canonical_combat_support(technique)
			_motion.capture_transition(0.0)
			_motion.reset_world_contacts()
		else:
			_authored_combat_anchors = {}
	if _combat_id.is_empty():
		if not needs_combat_preparation(technique):
			_play("idle", 0.0, 0.0)
	_combat_preparing = ""
	_combat_id = technique
	_combat_progress = clampf(normalized, 0.0, 1.0)
	_combat_external = true
	_posed = true
	clip = technique
	phase = _combat_progress
	if _blade:
		_blade.visible = false
	_sample_combat_pose(technique, _combat_progress)
	_hands.set_grip(0.18 + 0.82 * smoothstep(0.0, 0.15, _combat_progress) * (1.0 - smoothstep(0.82, 1.0, _combat_progress)))
	_face.pose("attack", _combat_progress, detail)
	_ground_youth()


func cue_combat(technique: String, duration: float) -> void:
	if not technique in CharacterMotion.TECHNIQUES or not is_finite(duration) or duration <= 0.0:
		return
	sample_combat(technique, 0.0)
	_combat_duration = duration
	_combat_external = false
	_posed = false


func cancel_action() -> void:
	_strike_windup = 0.0
	_combat_preparing = ""
	_authored_combat_anchors.clear()
	_service_external = false
	_conversation_focused = false
	_combat_id = ""
	_combat_duration = 0.0
	_combat_progress = 0.0
	_combat_external = false
	_remaining = 0.0
	_posed = false
	_play("idle", 0.0, 0.12)


func strike_contact_seconds() -> float:
	var length := animator.get_animation("attack").length if animator and animator.has_animation("attack") else 0.8
	return RaiderStrike.clip_contact_seconds(active_model_path, length)


func cue_strike(seconds_to_contact: float) -> float:
	# Presentation of a domain-timed raider blow. The wind-up is stretched or
	# compressed so the weapon's contact frame coincides with the rule tick
	# that resolves the blow; the follow-through keeps the clip's own speed.
	cue("attack")
	if clip != "attack" or not animator or animator.current_animation == "" or not is_finite(seconds_to_contact) or seconds_to_contact <= 0.0:
		return 0.0
	var length := animator.current_animation_length
	_strike_contact = clampf(strike_contact_seconds(), 0.05, length)
	_strike_windup = seconds_to_contact
	_strike_elapsed = 0.0
	_remaining = _strike_windup+length-_strike_contact
	return _strike_windup


func strike_progress() -> Dictionary:
	return {"active":_strike_windup > 0.0 and clip == "attack", "elapsed":_strike_elapsed, "windup":_strike_windup,
		"contact":_strike_contact, "clip_time":animator.current_animation_position if animator and animator.current_animation != "" else 0.0}


func _strike_clip_time(elapsed: float) -> float:
	return RaiderStrike.clip_time(elapsed, _strike_windup, _strike_contact)


func cue(action: String, preferred_style: String = "") -> void:
	if action == "death" and clip == "death": return
	_combat_preparing = ""
	_authored_combat_anchors.clear()
	_strike_windup = 0.0
	_service_external = false
	if action != "talk":
		_conversation_focused = false
	_combat_id = ""
	_combat_external = false
	_posed = false
	_armed_style = ""
	if action in ["attack", "train"] and _can_armed_style("cut_inward"):
		var variants := CharacterMotion.ARMED_ATTACKS if not _has_meshy_axe() else ["cut_inward","cut_outward","overhead","turn_cut"]
		_armed_style = preferred_style if preferred_style in variants and _can_armed_style(preferred_style) else str(variants[_armed_sequence % variants.size()])
		_armed_sequence = (_armed_sequence + 1) % variants.size()
	elif action == "block" and _can_armed_style("guard_front"):
		_armed_style = preferred_style if preferred_style in CharacterMotion.SHIELD_GUARDS else "guard_front"
	if COMBAT_REACTIONS.has(action):
		_next_reaction(action)
	_play(action,0,_cue_blend(action))
	_remaining = animator.current_animation_length if animator and animator.current_animation != "" else 0.8


## The next of the figure's own reaction clips. A fall only goes where the
## body has room to land: a wall or bench along its measured drift passes the
## turn to the next fall of the figure's file.
func _next_reaction(action: String) -> void:
	# Each figure starts its own way into the round (by its node name, so a
	# run repeats), so a group struck together does not fall as one.
	_reaction_turn = absi(str(name).hash()) % 6 if _reaction_turn < 0 else _reaction_turn+1
	if action != "death":
		return
	var options: Array = []
	for name: String in _variant_list(action):
		if _can_stand_in(name):
			options.append(name)
	for step in options.size():
		if _fall_has_room(str(options[(_reaction_turn+step) % options.size()])):
			_reaction_turn += step
			return


## Whether the floor along a fall clip's own pelvis travel, plus the upper
## body lying beyond it, is free of world geometry (collision layer 1).
func _fall_has_room(name_in_file: String) -> bool:
	var drift := fall_drift(name_in_file)
	if drift.length() < .05 or not is_inside_tree():
		return true
	var space := get_world_3d().direct_space_state
	var from := global_position+Vector3.UP*FALL_PROBE_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(from, from+drift+drift.normalized()*FALL_BODY_REACH, 1)
	query.collide_with_areas = false
	return space.intersect_ray(query).is_empty()


## Where the body lies at the end of a fall clip of the figure's own file:
## the root bone's horizontal offset from its rest place, in world space.
func fall_drift(name_in_file: String) -> Vector3:
	if not animator or not animator.has_animation(name_in_file):
		return Vector3.ZERO
	return root_offset(name_in_file, animator.get_animation(name_in_file).length)


## Horizontal offset of the root bone from its rest place at a clip second,
## in world space; zero without a skeleton or a root position track.
func root_offset(name_in_file: String, seconds: float) -> Vector3:
	if not animator or not animator.has_animation(name_in_file) or not is_instance_valid(_motion.skeleton):
		return Vector3.ZERO
	var skeleton: Skeleton3D = _motion.skeleton
	var root := -1
	for bone in skeleton.get_bone_count():
		if skeleton.get_bone_parent(bone) < 0:
			root = bone
			break
	if root < 0:
		return Vector3.ZERO
	var animation := animator.get_animation(name_in_file)
	var bone_name := skeleton.get_bone_name(root)
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_POSITION_3D or str(animation.track_get_path(track).get_concatenated_subnames()) != bone_name:
			continue
		var travel := animation.position_track_interpolate(track, clampf(seconds, 0.0, animation.length))-skeleton.get_bone_rest(root).origin
		return (skeleton.global_basis*travel).slide(Vector3.UP)
	return Vector3.ZERO


## Heading of the root bone at a clip second against its rest, in radians about
## the figure's up axis (positive: to the figure's left, as rotation.y); zero
## without a skeleton or a root rotation track. Meshy's turn clips carry their
## turn here while the figure itself keeps its facing.
func root_turn(name_in_file: String, seconds: float) -> float:
	# A library clip is measured on this rig, as library_clip_length takes it.
	_take_library_clip(name_in_file)
	if not animator or not animator.has_animation(name_in_file) or not is_instance_valid(_motion.skeleton):
		return 0.0
	var skeleton: Skeleton3D = _motion.skeleton
	var root := -1
	for bone in skeleton.get_bone_count():
		if skeleton.get_bone_parent(bone) < 0:
			root = bone
			break
	if root < 0:
		return 0.0
	var animation := animator.get_animation(name_in_file)
	var bone_name := skeleton.get_bone_name(root)
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D or str(animation.track_get_path(track).get_concatenated_subnames()) != bone_name:
			continue
		var turned := Basis(animation.rotation_track_interpolate(track, clampf(seconds, 0.0, animation.length)))
		# The rest-to-pose rotation, expressed in the figure's own frame.
		var frame := global_basis.inverse() * skeleton.global_basis
		var change := (frame * turned) * (frame * skeleton.get_bone_rest(root).basis).inverse()
		var ahead := change * Vector3.FORWARD
		return atan2(-ahead.x, -ahead.z) if Vector2(ahead.x, ahead.z).length() > 0.01 else 0.0
	return 0.0


## Length of a motion-library clip this figure can play, once taken over to
## its rig; zero when the figure has no such clip.
func library_clip_length(action: String) -> float:
	_take_library_clip(action)
	return animator.get_animation(action).length if animator and animator.has_animation(action) else 0.0


func _has_meshy_axe() -> bool:
	return meshy_asset_id == "unit_germanic_axe_fighter" and active_model_path.begins_with("res://assets/meshy/characters/unit_germanic_axe_fighter_")


func _can_armed_style(style: String) -> bool:
	if not _motion.available:
		return false
	if style in CharacterMotion.SHIELD_GUARDS:
		# Only a real attached shield qualifies; a flag alone is not a prop.
		return (_loaned_gear and not _gear_nodes.is_empty()) or (_service_gear and _service_nodes.size() == 2 and age >= 18) or _has_meshy_axe()
	if style in CharacterMotion.ARMED_ATTACKS:
		return age >= 18 and ((_has_sword and role == "player" and (is_instance_valid(_blade) or (_service_gear and _service_nodes.size() == 2))) or (_has_meshy_axe() and style != "thrust"))
	return false


func sample_armed_pose(style: String, normalized: float) -> bool:
	if not _can_armed_style(style) or not is_finite(normalized):
		return false
	_conversation_focused = false
	_combat_id = ""
	_combat_external = false
	_posed = true
	_armed_style = style
	_play("block" if style in CharacterMotion.SHIELD_GUARDS else "attack",normalized,0.0)
	_face.pose(clip,phase,detail)
	return true


func cue_unarmed(action: String) -> bool:
	# Compatibility for authored presentation cues. Actual hits and the live
	# action clock remain in the model and reach us through sample_combat.
	if not CharacterMotion.TIMING.has(action) or not animator or not _motion.available:
		return false
	var strike := _youth_strike(action)
	cue_combat(action, youth_strike_length(action, strike) if strike.size() == 5 else float(CharacterMotion.TIMING[action].z))
	return true


func set_loaned_gear(enabled: bool) -> void:
	_loaned_gear = enabled
	_sync_loaned_gear()


func _sync_loaned_gear() -> void:
	if not body: return
	if _loaned_gear and _gear_nodes.is_empty():
		_gear_nodes = PracticeGear.attach(body)
	for node: Node3D in _gear_nodes:
		if is_instance_valid(node): node.visible = _loaned_gear


func _cue_blend(action: String) -> float:
	# The player's own guard answers at once. An attacker's guard and flinch
	# cross the same distance in a time the eye can follow: measured at the
	# 0.12 s default, his shield hand travelled 0.10 m and his forearm turned
	# 20.6 degrees within single 60-Hz frames.
	return float(ENEMY_CUE_BLENDS.get(action,0.12)) if role == "enemy" else 0.12


func reset_motion() -> void:
	# A teleport, load or film cut has no visible pickup to ease.
	_carry_weight = 1.0 if _carrying_jug else 0.0
	_strike_windup = 0.0
	_combat_preparing = ""
	_authored_combat_anchors.clear()
	_previous_motion_yaw = INF
	_stride_turn_rate = 0.0
	_motion.reset_world_contacts()
	reset_locomotion_phase()
	_service_external = false
	_conversation_focused = false
	_combat_id = ""
	_combat_external = false
	_combat_progress = 0.0
	_remaining = 0
	speed = 0
	_posed = false
	_play("idle",0,0)
	_face.pose("idle",0,detail)


func set_conversation_focus(enabled: bool) -> void:
	if enabled == _conversation_focused:
		return
	if enabled:
		if clip == "death":
			return
		drive(0.0)
		_conversation_focused = true
		cue("talk")
	else:
		_conversation_focused = false
		if clip == "talk":
			cancel_action()


func keep_talking() -> void:
	if speed >= 0.06 or not _combat_id.is_empty() or _posed or clip == "death":
		return
	if _remaining > 0.0 and clip not in ["idle", "march", "run", "talk"]:
		return
	if clip != "talk":
		cue("talk")
	_remaining = maxf(_remaining, 0.30)


func keep_working() -> void:
	# Work hints can arrive from state refreshes as well as the physics clock.
	# They must never overwrite locomotion, a sampled combat pose, or a reaction.
	if speed >= 0.10 or not _combat_id.is_empty() or _posed or clip == "death":
		return
	if _remaining > 0.0 and clip not in ["idle", "march", "run", "work"]:
		return
	if clip != "work":
		cue("work")
	_remaining = 0.3


func _locomotion_clip() -> String:
	var stop_threshold := 0.06 if clip in ["march", "run", "retreat"] else 0.10
	# The company retreat is an authored travelling cycle, not a one-shot pose.
	# Once played it continues while the body actually moves, then stops.
	if clip == "retreat" and animator and animator.has_animation("retreat"):
		return "retreat" if speed >= stop_threshold else "idle"
	var run_threshold := 2.25 if clip == "run" else 2.55
	return "idle" if speed < stop_threshold else ("march" if speed < run_threshold else "run")


## A jog has a flight phase where a walk has double support. Carrying the
## phase unchanged from run into march declared a foot that was just leaving
## the ground a loaded mid-stance walking foot; the crossfade then dragged
## that planted sole forward (20° brake: 16.9 cm drift). Map the gait events
## instead: run stance onto march stance and run flight onto the march
## toe-off, per half cycle, so both feet keep their opposition.
func _brake_carry_phase(run_phase: float) -> float:
	var run_stance := _contact_stance("run")
	var march_stance := _contact_stance("march")
	var half := fposmod(run_phase, 0.5)
	var mapped := half * march_stance / run_stance if half <= run_stance else march_stance + (half - run_stance) * 0.1
	return fposmod(run_phase - half + mapped, 1.0)


## Marcus' own Meshy walk and run hold a sole for very different shares of
## the cycle (0.44 / 0.163) and put the left foot down at different points
## (MeshyCharacters.OWNER_CONTACTS). Carrying the share counted from the right
## heel strike unchanged from his walk into his run turned a sole in early
## walking stance into one at the run's toe-off; the crossfade then dragged it
## 15-45 cm over the ground (companion_turn_motion, 10.12.2026). The gait
## events are mapped instead: strike, toe-off and swing of each foot keep their
## order and their share of the window in the other clip. Only Marcus, whose
## two clips carry these measurements; other figures keep the plain carry.
func _maps_own_gait_events() -> bool:
	return meshy_asset_id == MeshyCharacters.YOUTH_FRIEND and _uses_owner_civilian() \
		and _owner_contact("march").size() == 3 and _owner_contact("run").size() == 3


## Right strike, right toe-off, left strike, left toe-off and the next right
## strike as shares of one cycle counted from the right heel strike.
func _gait_events(action: String) -> Array[float]:
	var stance := _contact_stance(action)
	var left := _left_contact_offset(action)
	return [0.0, stance, left, left + stance, 1.0]


func _gait_event_phase(from_action: String, to_action: String, from_phase: float) -> float:
	var source := _gait_events(from_action)
	var target := _gait_events(to_action)
	var at := fposmod(from_phase, 1.0)
	for index in 4:
		if source[index] > source[index + 1] or target[index] > target[index + 1]:
			# Overlapping windows: no ordered events to map.
			return at
	for index in 4:
		if at <= source[index + 1]:
			var share := (at - source[index]) / maxf(0.00001, source[index + 1] - source[index])
			return fposmod(lerpf(target[index], target[index + 1], share), 1.0)
	return at


## Share of one stride a foot bears weight, per figure family and gait.
func _contact_stance(action: String) -> float:
	var stance := 0.40 if action == "run" else (0.51 if action == "retreat" else 0.58)
	if _motion.civilian:
		stance = 0.32 if action == "run" else 0.53
	elif active_model_path.contains("meshy/") or active_model_path.begins_with("res://assets/characters/hero_meshy_italia_"):
		stance = 0.40 if action == "run" else 0.56
	if _uses_youth_mocap() and action in ["march", "run"]:
		stance = 0.35 if action == "run" else 0.56
	# A figure on its own Meshy clips: the share measured on those clips.
	var own := _owner_contact(action)
	if own.size() == 3:
		stance = float(own[1])
	if _gait_comparison != null and _gait_comparison.stance.has(action):
		stance = float(_gait_comparison.stance[action])
	return stance


## The figure's own measured contact timing (MeshyCharacters.OWNER_CONTACTS),
## or [] where its clip follows the game's convention.
func _owner_contact(action: String) -> Array:
	if action not in ["march", "run"]:
		return []
	if _uses_owner_civilian():
		return MeshyCharacters.owner_contact(meshy_asset_id, action)
	var fighter := _own_fighter_gait()
	return [] if fighter.is_empty() else MeshyCharacters.owner_contact(fighter, action)


## The commissioned fighter (MeshyCharacters.COMBAT_CAST) whose own Meshy walk
## and run this figure plays, or "". These clips were timed with the old
## company soldiers' convention (1.75 m a running cycle, right heel at phase 0,
## a sole held 40 % of it), where their own run covers 2.8 m and holds a sole
## 16-17 % from 0.51 s: the foot lock held the feet in the air and pulled the
## legs apart (11.12.2026). The grown player on combat_hero walks on his own
## clips too.
func _own_fighter_gait() -> String:
	return "" if _motion.civilian else _own_fighter()


## The commissioned fighter (MeshyCharacters.COMBAT_CAST) this figure is shown
## as, or "".
func _own_fighter() -> String:
	if not active_model_path.begins_with(COMBAT_CAST_FILES):
		return ""
	var stem := active_model_path.get_file().get_basename()
	return stem.substr(0, stem.rfind("_"))


## Clip phase of the right heel strike: the foot lock counts its stance from
## there (right strike = 0). 0 where the clip already follows that
## convention. Meshy's own walks strike a quarter cycle later.
func _contact_offset(action: String) -> float:
	var own := _owner_contact(action)
	if own.size() != 3 or not animator or not animator.has_animation(action):
		return 0.0
	var length := animator.get_animation(action).length
	return fposmod(float(own[0]) / length, 1.0) if length > 0.0 else 0.0


## Share of the cycle from the right heel strike to the left one: half a cycle
## by convention, measured where the figure's own run is uneven.
func _left_contact_offset(action: String) -> float:
	var own := _owner_contact(action)
	if own.size() != 3 or not animator or not animator.has_animation(action):
		return 0.5
	var length := animator.get_animation(action).length
	return fposmod((float(own[2]) - float(own[0])) / length, 1.0) if length > 0.0 else 0.5


## Meshy's own walk and run of the boy end one key before their first key:
## looping, they jumped a whole key interval at the wrap in no time. The wrap
## gets its measured playback time back (MeshyCharacters.OWNER_LOOP_GAPS);
## Godot interpolates there between Meshy's last and first key. Only the
## actor's playback copy changes; library resources and original clips stay put.
func _close_own_loops() -> void:
	if not animator.has_animation_library(&""):
		return
	var library := animator.get_animation_library(&"")
	for action: String in ["march", "run"]:
		var gap := MeshyCharacters.owner_loop_gap(meshy_asset_id, action)
		if gap <= 0.0 or not library.has_animation(action):
			continue
		var animation := library.get_animation(action)
		if animation.has_meta("meshy_loop_closed"):
			continue
		var playback := animation.duplicate() as Animation
		if playback == null:
			continue
		playback.set_meta("meshy_loop_closed", gap)
		playback.loop_mode = Animation.LOOP_LINEAR
		playback.length += gap
		library.remove_animation(action)
		library.add_animation(action, playback)
		_animation_sources[action] = playback


func _step_off_phase(action: String) -> float:
	if action not in ["march", "run"]:
		return 0.0
	if _gait_comparison != null:
		return float(_gait_comparison.stance[action]) * 0.5
	if role == "enemy" and _owner_contact(action).is_empty():
		return ENEMY_STEP_OFF_PHASE
	# Standing soles are beneath the hips, not at a forward heel strike.
	# Enter at mid-stance so the first planted foot supports only half a
	# stride. Starting at phase zero locked that same under-hip foot for an
	# entire stance, putting it beyond reach during acceleration and turns.
	if _uses_youth_mocap():
		return 0.175 if action == "run" else 0.28
	# Counted from the clip's own right heel strike (Meshy's own clips).
	return fposmod((0.16 if action == "run" else 0.265) + _contact_offset(action), 1.0)


func _uses_youth_mocap() -> bool:
	# Never attach these source-specific tracks to another skin or adult rig.
	return active_model_path.begins_with("res://assets/characters/hero_meshy_italia_") and is_instance_valid(animator) and animator.has_animation("jab_right")


func _sample_combat_pose(technique: String, progress: float, preparing: bool = false) -> void:
	var strike := _youth_strike(technique)
	if _take_strike_clip(strike):
		# The Meshy boy: Meshy's clip at the domain's exact phase.
		var key := str(strike[0])
		_playback_animation(key, false)
		if animator.current_animation != key:
			animator.play(key, 0.0)
		animator.seek(youth_strike_seconds(technique, strike, progress), true)
		animator.advance(0.0)
		_motion.stabilize_authored_support(_authored_combat_anchors, str(strike[4]), true)
	elif _uses_youth_mocap() and animator.has_animation(technique):
		# The domain owns elapsed time and contact windows. Use that exact
		# phase, not an independently advancing cosmetic attack timer.
		var animation := _playback_animation(technique,false)
		if animator.current_animation != technique:
			animator.play(technique,0.0)
		animator.seek(clampf(progress,0.0,1.0)*animation.length,true)
		animator.advance(0.0)
		_motion.stabilize_authored_support(_authored_combat_anchors, "R" if technique.ends_with("kick") else "")
	else:
		_motion.combat(technique,progress)
	if preparing:
		_motion.blend_transition()


func set_gait_comparison(profile_path: String) -> bool:
	_gait_comparison = null
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		return false
	if active_model_path != MarcusModel.PATH % 0 and active_model_path != "res://assets/characters/hero_meshy_italia_civil_0.glb":
		return false
	var candidate := preload("res://scripts/visuals/gait_comparison.gd").new()
	if not candidate.bind(profile_path, active_model_path, _motion.skeleton):
		return false
	_gait_comparison = candidate
	return true


func get_gait_comparison_receipt() -> Dictionary:
	return _gait_comparison.sampled.duplicate() if _gait_comparison != null else {}


func locomotion_stride(action: String) -> float:
	# One complete cycle advances this distance in world metres. It must match
	# the actual imported family, including attached Meshy and legacy soldiers;
	# using the old villager stride for these rigs made their planted feet slide.
	var model_scale := maxf(body.scale.y, 0.01) if body else 1.0
	if _gait_comparison != null and _gait_comparison.strides.has(action):
		return float(_gait_comparison.strides[action]) * model_scale
	if _uses_youth_mocap() and YOUTH_MOCAP_STRIDES.has(action):
		return float(YOUTH_MOCAP_STRIDES[action])*model_scale
	if _uses_owner_civilian() and MeshyCharacters.owner_stride(meshy_asset_id, action) > 0.0:
		return MeshyCharacters.owner_stride(meshy_asset_id, action) * model_scale
	var fighter := _own_fighter_gait()
	if not fighter.is_empty() and MeshyCharacters.owner_stride(fighter, action) > 0.0:
		return MeshyCharacters.owner_stride(fighter, action) * model_scale
	if _motion.available and _motion.civilian:
		return maxf(0.01, _motion.gait_stride(action, speed / model_scale, _stride_turn_rate) * model_scale)
	var soldier_gait := active_model_path.begins_with("res://assets/soldiers/") or active_model_path.begins_with("res://assets/meshy/characters/") or active_model_path.begins_with("res://assets/characters/hero_meshy_italia_")
	soldier_gait = soldier_gait or (active_model_path.begins_with("res://assets/characters/frontier_") and _frontier_identity() in ["legionary", "officer", "spearman", "archer"])
	for family: String in ["heavy", "officer", "spear"]:
		soldier_gait = soldier_gait or active_model_path.begins_with("res://assets/village_characters/" + family + "_")
	var stride := float(COMPANY_STRIDES.get(action, 1.75)) if soldier_gait else (1.10 if action == "march" else 1.49)
	return stride * model_scale


var _dialog_performance := preload("res://scripts/visuals/conversation_performance.gd").new()


## seconds is the line's clock (the layer's window); body_seconds, where the
## caller keeps one across lines (village talks, a port visit), the body's own
## continuous clock, so the body neither restarts nor freezes with each line.
func sample_dialogue_performance(is_speaker: bool, cue_id: String, seconds: float, span: float, body_seconds := -1.0) -> bool:
	if not _resident_prop_kind.is_empty() or _carrying_jug or _carrying_basket or _service_external or _has_sword or _has_shield or not _combat_id.is_empty():
		return false
	if _library_asset().is_empty() or speed > .12:
		return false
	sample_dialogue_body(is_speaker, body_seconds if body_seconds >= 0.0 else seconds)
	# The layer is told which Meshy clip the body already plays, so it never
	# doubles the same gesture on top of it.
	var body_length := animator.current_animation_length if animator and not str(animator.current_animation).is_empty() else 0.0
	# The line's feeling (owner request 11.12.2026) chooses the gesture and the face.
	var mood := LineMoods.of(cue_id, is_speaker)
	_dialog_performance.sample(animator,_motion.skeleton,_library_asset(),is_speaker,cue_id,seconds,span,_file_clip,body_length,mood)
	var smile := 0.0
	if is_speaker and meshy_asset_id == "story_rutilus" and cue_id == "capua_rutilus_hearth":
		smile = smoothstep(.20, .64, seconds) * (1.0 - smoothstep(.89, 1.48, seconds))
	_face.sample_dialogue_expression(seconds, is_speaker, "joke" in cue_id or "react_help" in cue_id, _dialog_performance.last_weight, smile, cue_id, mood)
	_apply_gaze(1.0/60)
	_update_pose_dress()
	return true


## The dialogue body at Meshy's own speed (1.0x): the figure's first talk clip
## or its plain stance, looped when the line is longer than the clip (own talk
## and idle loops close within 5 mm, measured 05.12.2026), never compressed.
func dialogue_phase(action: String, seconds: float) -> float:
	var name_in_file := _clip_variant(action)
	_take_library_clip(name_in_file)
	if animator and not animator.has_animation(name_in_file):
		# The same stand-in _play falls back to.
		name_in_file = "idle"
	if not animator or not animator.has_animation(name_in_file):
		return 0.0
	var length := animator.get_animation(name_in_file).length
	return fposmod(maxf(seconds, 0.0) / length, 1.0) if length > 0.05 else 0.0


## Speaker and listener take turns (village talks): the change between the
## figure's talk and its stance crossfades like a change of variant.
const DIALOGUE_ROLE_BLEND := 0.35


func sample_dialogue_body(is_speaker: bool, seconds: float) -> void:
	var action := "talk" if is_speaker else "idle"
	# Always the first talk or the plain stance, never a leftover idle break.
	_variant_turn = 0
	var in_dialogue := _posed and clip in ["talk", "idle"] and _combat_id.is_empty()
	sample_pose(action, dialogue_phase(action, seconds), DIALOGUE_ROLE_BLEND if in_dialogue else 0.0)


func sample_pose(action: String, normalized: float, blend := 0.0) -> void:
	_set_cloth_sway(Vector2.ZERO)
	if action in CharacterMotion.TECHNIQUES:
		sample_combat(action, normalized)
		return
	_combat_preparing = ""
	_authored_combat_anchors.clear()
	_armed_style = ""
	_conversation_focused = false
	_combat_id = ""
	_combat_external = false
	_posed = true
	_play(action,normalized,blend)
	_face.pose(action,normalized,detail)
	_apply_motion(true)
	_update_pose_dress()


func _play(action: String, normalized: float, blend: float) -> void:
	if action == "idle" and clip != "idle":
		# Coming to a stand starts with the plain stance; breaks come later.
		_variant_turn = 0
	_gaze.restore()
	_motion18.restore()
	if action != "attack":
		_strike_windup = 0.0
	var continuous_gait := action in ["march", "run"] and clip in ["idle", "march", "run"]
	var name_in_file := _clip_variant(action)
	_take_library_clip(name_in_file)
	# A change of variant inside the same clip is a change of pose all the same.
	# The same clip asked again with a blend keeps a crossfade still running
	# (sampled dialogue frames after a speaker/listener change); without one
	# it stays the snap it always was.
	var changed := action != clip or name_in_file != _file_clip
	if changed or blend <= 0.0:
		_motion.capture_transition(blend if changed else 0.0, continuous_gait)
	clip = action
	_file_clip = name_in_file
	_variant_left = 0.0
	if action not in ["attack","train","block"]:
		_armed_style = ""
	_update_weapon_visibility()
	phase = clampf(normalized,0,1)
	if not animator: return
	if not animator.has_animation(name_in_file):
		name_in_file = "attack" if action == "train" else "idle"
	if not animator.has_animation(name_in_file): return
	var looping := action in LOOPS or (name_in_file == action and _library_loops(action))
	if name_in_file != action and _animation_sources.has(name_in_file):
		# A library clip standing in for the game's clip keeps Meshy's own loop
		# flag: a single break (a scratch, a stretch) holds its last frame
		# until the next stance takes over instead of jumping back to its start.
		looping = bool((MeshyMotions.catalog().get(name_in_file, {}) as Dictionary).get("loop", false))
	var animation := _playback_animation(name_in_file, looping)
	# A reaction runs once; the next blow, not the clip's end, takes the next one.
	if _clip_variant_count(action) > 1 and not COMBAT_REACTIONS.has(action):
		_variant_left = animation.length * (1.0 - phase)
	# Every bound CharacterMotion rig already owns the skeletal crossfade.
	# Let the imported clip produce its unblended destination pose; otherwise
	# the native mixer and the saved skeletal transition blend it twice.
	# Rigs without the shared bone adapter retain their native fallback.
	animator.play(name_in_file,0.0 if _motion.available else blend)
	animator.seek(phase*animation.length,true)
	animator.advance(0)
	_apply_motion()
	_update_pose_dress()


## The clip in the model's file that stands for one of the game's clips. A
## figure with several standing or talking clips from the animation library
## takes them in turn; the game's own clip name stays what it was.
func _clip_variant(action: String) -> String:
	if not animator:
		return action
	var listed := _variant_list(action)
	if action == "idle" and _takes_idle_breaks() and not _idle_breaks_free():
		# Busy (a load, a word, a sword, a pose): the stance without breaks.
		# A film figure keeps the plain stance: Idle 2's stretch with its look
		# aside is a gesture its shot does not author (VID-A E4/E5, Julia
		# looked away from her bread; regie Messlatte 6).
		listed = CLIP_VARIANTS.idle if _uses_owner_civilian() and not _cinematic_detail else []
	var options: Array = []
	for name: String in listed:
		if _can_stand_in(name):
			options.append(name)
	var turn := maxi(_reaction_turn, 0) if COMBAT_REACTIONS.has(action) else _variant_turn
	return action if options.is_empty() else str(options[turn % options.size()])


func _clip_variant_count(action: String) -> int:
	if not animator:
		return 1
	var seen := {}
	for name: String in _variant_list(action):
		if _can_stand_in(name):
			seen[name] = true
	return maxi(1, seen.size())


## Whether a listed stance can stand in for the game's clip on this figure.
## The youth only with clips of his own file, never through the bridge.
func _can_stand_in(name: String) -> bool:
	if name in (IDLE_BREAK_SKIP.get(meshy_asset_id, []) as Array):
		return false
	if _library_asset() == CIVIL_YOUTH_LIBRARY:
		return animator.has_animation(name) and not _animation_sources.has(name)
	return can_play(name)


func _variant_list(action: String) -> Array:
	if role == "player" and meshy_asset_id == MeshyCharacters.PLAYER_YOUTH and PLAYER_YOUTH_CLIPS.has(action) and not animator.has_animation(action):
		return PLAYER_YOUTH_CLIPS[action]
	if COMBAT_REACTIONS.has(action) and active_model_path.begins_with(COMBAT_CAST_FILES):
		return COMBAT_REACTIONS[action]
	if action == "idle" and _takes_idle_breaks():
		return YOUTH_IDLE_BREAKS if _library_asset() == CIVIL_YOUTH_LIBRARY else IDLE_BREAKS
	if CLIP_VARIANTS.has(action) and _uses_owner_civilian():
		return CLIP_VARIANTS[action]
	if action == "wave" and _uses_owner_civilian() and not animator.has_animation("wave"):
		# Meshy's own one-handed wave from the library (move_sets ambient.greet).
		return ["wave_one_hand"]
	return []


## A clip of Meshy's animation library the figure's own file does not carry:
## carried over to this figure's body the first time it is asked for.
func _take_library_clip(action: String) -> void:
	var asset := _library_asset()
	if not animator or asset.is_empty() or not is_instance_valid(_motion.skeleton):
		return
	if animator.has_animation(action):
		# Carried over earlier by the conversation layer: the body may use it
		# too, so its source must be known (_playback_animation reads it).
		if not _animation_sources.has(action):
			_animation_sources[action] = animator.get_animation(action)
		return
	# The game's own fighting techniques keep the display their hits are measured on.
	if action in CharacterMotion.TECHNIQUES:
		return
	if MeshyMotions.ensure(animator, _motion.skeleton, asset, action):
		_animation_sources[action] = animator.get_animation(action)


## Under which name this figure takes clips of the motion library: a figure on
## Meshy's rig by its own id, the civil youth through his bridge; else none.
func _library_asset() -> String:
	if _uses_owner_civilian():
		return meshy_asset_id
	if active_model_path.begins_with(CIVIL_YOUTH_FILES):
		return CIVIL_YOUTH_LIBRARY
	return ""


func _library_loops(action: String) -> bool:
	return not _library_asset().is_empty() and bool((MeshyMotions.catalog().get(action, {}) as Dictionary).get("loop", false))


## Whether this figure can play a clip: from its own file or from the library.
func can_play(action: String) -> bool:
	if animator and animator.has_animation(action):
		return true
	var asset := _library_asset()
	return not asset.is_empty() and MeshyMotions.can_carry(animator, asset) and MeshyMotions.has_clip(action)


## A raised hand for someone who comes near: the figure's own wave or Meshy's
## library wave; figures without either speak.
func greet() -> void:
	if animator and _uses_owner_civilian() and speed < 0.06 and (animator.has_animation("wave") or _clip_variant("wave") != "wave"):
		cue("wave")
	else:
		cue("talk")


func _playback_animation(name_in_file: String, looping: bool) -> Animation:
	var mode := Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	var animation := animator.get_animation(name_in_file)
	if animation.loop_mode == mode:
		return animation
	# Always resolve from the imported source, even after this clip has used
	# another variant. Returning to idle must recover the shared idle resource.
	animation = CharacterMotion.playback_animation(_animation_sources[name_in_file], mode)
	if animator.get_animation(name_in_file) != animation:
		var slash := name_in_file.find("/")
		var library_name := name_in_file.substr(0, slash) if slash >= 0 else ""
		var animation_name := name_in_file.substr(slash + 1)
		var library := animator.get_animation_library(library_name)
		library.remove_animation(animation_name)
		library.add_animation(animation_name, animation)
	return animation


func set_jug_carry(enabled: bool) -> void:
	set_handle_carry(enabled, false)


func set_handle_carry(jug: bool, basket: bool) -> void:
	var enabled := jug or basket
	_gaze.restore()
	if _carrying_jug == enabled and _carrying_basket == basket:
		return
	_carrying_jug = enabled
	_carrying_basket = basket
	if not _combat_id.is_empty() or _service_external:
		return
	# Resample once so release also removes the last held arm pose.
	if animator and animator.has_animation(clip):
		animator.seek(clampf(phase,0.0,1.0)*animator.current_animation_length,true)
		animator.advance(0.0)
	_apply_motion()


## Existing authored objects follow the actual left wrist. The prop stays
## outside the replaceable Model node, so an LOD swap never loses its owner.
func set_resident_prop(kind: String) -> void:
	var next := kind if role == "resident" and ResidentActivity.PROPS.has(kind) else ""
	if next == _resident_prop_kind:
		return
	_resident_prop_kind = next
	if is_instance_valid(_resident_prop):
		_resident_prop.free()
	_resident_prop = null
	if next.is_empty():
		return
	var path := str(ResidentActivity.PROPS[next])
	if not ResourceLoader.exists(path,"PackedScene"):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var instance := packed.instantiate()
	if not instance is Node3D:
		instance.free()
		return
	_resident_prop = instance as Node3D
	_resident_prop.name = "DailyActivityProp"
	_resident_prop.set_meta("activity_prop", next)
	add_child(_resident_prop)
	_resident_prop.hide()


func _sync_resident_prop() -> void:
	if not is_instance_valid(_resident_prop):
		return
	_resident_prop.hide()
	if role != "resident" or (not _motion.civilian and not _uses_owner_civilian()) or not _motion.available or not _combat_id.is_empty() or _service_external or _posed or clip not in ["idle","march","talk"]:
		return
	var skeleton := _motion.skeleton
	if not is_instance_valid(skeleton):
		return
	var hand := skeleton.find_bone("Hand_L")
	if hand < 0:
		return
	_motion.carry_left()
	_hands.set_grip(.65)
	if _resident_prop_kind == "basket" and HandleHook.fits(skeleton):
		_hang_basket_from_hook(skeleton)
		return
	var correction := skeleton.get_bone_global_rest(hand).basis.orthonormalized().inverse()
	var pose := skeleton.global_transform * skeleton.get_bone_global_pose(hand)
	var offset := Vector3(0,-.24,.055)
	var size := .75
	match _resident_prop_kind:
		"water":
			offset = Vector3(0,-.34,.06)
			size = .9
		"amphora":
			offset = Vector3(0,-.32,.075)
			size = .55
		"cup":
			offset = Vector3(0,-.07,.055)
			size = .82
	_resident_prop.global_transform = Transform3D((pose.basis*correction).orthonormalized().scaled(Vector3.ONE*size),pose*(correction*offset))
	_resident_prop.show()


## A hand with finger joints carries the basket by its handle: the fingers
## close to a hook and the handle lies in it where their skin bears it
## (handle_hook.gd). The basket hangs plumb under the hand.
func _hang_basket_from_hook(skeleton: Skeleton3D) -> void:
	var hand := skeleton.find_bone("Hand_L")
	var upright := skeleton.global_basis.orthonormalized()
	var scale := skeleton.global_basis.get_scale().y
	_motion.reach_world_wrist("L", skeleton.to_global(skeleton.get_bone_global_pose(hand).origin), upright * HandleHook.turn(skeleton, "L"))
	var gaius := meshy_asset_id == "story_gaius"
	HandleHook.close(skeleton, "L", GAIUS_BASKET_KNUCKLES if gaius else {})
	skeleton.force_update_all_bone_transforms()
	var handle: Dictionary = HandleHook.handle(_resident_prop, "basket", BASKET_HANDLE_FROM_M, BASKET_HANDLE_HALF_M)
	var crook: Vector3
	if gaius:
		crook = skeleton.get_bone_global_pose(hand) * (GAIUS_BASKET_CONTACT / scale)
		upright *= Basis(Vector3.UP,deg_to_rad(5.10)) * Basis(Vector3.BACK,deg_to_rad(-2.63))
	else:
		var line := PackedVector3Array()
		for point: Vector3 in handle.line:
			if absf(point.x - Vector3(handle.middle).x) * BASKET_SIZE <= BASKET_HAND_HALF_M:
				line.append((point - Vector3(handle.middle)) * BASKET_SIZE / scale)
		crook = HandleHook.crook(skeleton, body, "L", active_model_path, line, float(handle.radius) * BASKET_SIZE / scale)
	var basis := upright.scaled(Vector3.ONE * BASKET_SIZE)
	_resident_prop.global_transform = Transform3D(basis, skeleton.to_global(crook) - basis * Vector3(handle.middle))
	_resident_prop.show()


## Whether this figure closes its hands on real finger joints.
func hand_joints() -> bool:
	return _hands.jointed() and _motion.available and is_instance_valid(_motion.skeleton)


## World frame of a hand that lays its fingers across a bar through `at`
## (axis: the bar's direction) or its open palm on a surface (axis zero).
## palm: the way the palm faces. The hand continues the arm from the shoulder.
func hand_frame(side: String, at: Vector3, axis: Vector3, palm: Vector3, along: Vector3 = Vector3.ZERO, prefer: Vector3 = Vector3.ZERO) -> Basis:
	var skeleton := _motion.skeleton
	# `along` fixes where the fingers point for a handle that moves in the
	# hand; without it they continue the arm from the shoulder.
	var reach := along if along.length_squared() > 0.000001 else at - skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Arm_" + side)).origin)
	var normal := palm.normalized()
	var fingers := reach - normal * reach.dot(normal)
	if axis.length_squared() > 0.000001:
		var bar := axis.normalized()
		fingers = reach - bar * reach.dot(bar)
		if fingers.length_squared() < 0.0001:
			fingers = bar.cross(palm)
		fingers = fingers.normalized()
		normal = bar.cross(fingers).normalized()
		# `prefer`: the side of the bar the palm already lies on.
		if normal.dot(prefer if prefer.length_squared() > 0.000001 else palm) < 0.0:
			normal = -normal
	if fingers.length_squared() < 0.0001:
		fingers = normal.cross(Vector3.UP) if absf(normal.y) < 0.9 else normal.cross(Vector3.RIGHT)
	fingers = fingers.normalized()
	var inward := normal * _hands.bend(side)
	return Basis(fingers.cross(inward), fingers, inward).orthonormalized()


func _grasp_frame(side: String, grasp: Dictionary) -> Basis:
	# The palm keeps the side of a bar it has taken: the hint decides only
	# where the hand first meets the handle, never while it holds it.
	var memory: Dictionary = _grasp_memory.get(side, {})
	var prefer := Vector3.ZERO
	if not memory.is_empty() and int(memory.tick) == _grasp_tick - 1 and Vector3(memory.at).distance_to(grasp.at) < 0.15:
		prefer = memory.normal
	var axis: Vector3 = grasp.get("axis", Vector3.ZERO)
	var along: Vector3 = _hooked_fingers(side, grasp.at, axis) if grasp.get("hooked", false) else grasp.get("along", Vector3.ZERO)
	# A handle tipped by the wrist: the hand keeps the hold it took and turns with it.
	if grasp.has("turned"):
		var turned: Basis = grasp.turned
		along = turned * _hooked_fingers(side, grasp.taken_at, turned.inverse() * axis)
	var frame := hand_frame(side, grasp.at, axis, grasp.palm, along, prefer)
	var kept := frame if axis.length_squared() > 0.000001 else Basis()
	var barred := axis.length_squared() > 0.000001
	var blend := float(grasp.get("blend", 0.0))
	if grasp.has("to_palm"):
		var to_axis: Vector3 = grasp.get("to_axis", Vector3.ZERO)
		var to_along: Vector3 = _hooked_fingers(side, grasp.at, to_axis) if grasp.get("to_hooked", false) else grasp.get("to_along", Vector3.ZERO)
		var next := hand_frame(side, grasp.at, to_axis, grasp.to_palm, to_along, prefer)
		if to_axis.length_squared() > 0.000001:
			kept = next
			barred = true
		if blend > 0.0:
			frame = Basis(frame.get_rotation_quaternion().slerp(next.get_rotation_quaternion(), clampf(blend, 0.0, 1.0)))
	if barred:
		_grasp_memory[side] = {"tick": _grasp_tick, "at": grasp.at, "normal": kept.z * _hands.bend(side)}
	return frame


## Fingers of a hand hooked on a bar: hanging from a wrist above it while the
## bar is below the shoulder, continuing the raised arm once the bar is lifted
## to shoulder height, where a wrist above it would be out of reach.
func _hooked_fingers(side: String, at: Vector3, axis: Vector3) -> Vector3:
	var skeleton := _motion.skeleton
	var reach := at - skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Arm_" + side)).origin)
	var bar := axis.normalized()
	var across := reach - bar * reach.dot(bar)
	# Only a bar that also lies across the arm gives the raised hand a direction.
	var raised := smoothstep(-0.05, 0.15, reach.y) * smoothstep(0.03, 0.2, across.length())
	if raised <= 0.0:
		return Vector3.DOWN
	return Vector3.DOWN.lerp(across.normalized(), raised).normalized()


## World direction from this hand's shoulder to the other one: toward the
## middle of the body.
func hand_medial(side: String) -> Vector3:
	var skeleton := _motion.skeleton
	var here := skeleton.get_bone_global_pose(skeleton.find_bone("Arm_" + side)).origin
	var there := skeleton.get_bone_global_pose(skeleton.find_bone("Arm_" + ("R" if side == "L" else "L"))).origin
	return (skeleton.global_basis * (there - here)).normalized()


## Each hand: {hold} and, when it is on something, {at, axis, palm, weight,
## bearing}: the handle lies in the crook of the closed fingers (bearing 0)
## or the load on the open palm (bearing 1). A hand holds only what its
## fingers have closed on; being near a handle is not a grip.
func apply_hand_grasps(left: Dictionary, right: Dictionary, lean_degrees: float = 0.0) -> void:
	if role != "player" or not hand_joints() or not _combat_id.is_empty() or _service_external:
		return
	if lean_degrees > 0.0:
		_motion.water_upper_body(lean_degrees)
	var skeleton := _motion.skeleton
	var size := skeleton.global_basis.get_scale().y
	_grasp_tick += 1
	var errors := Vector2.ZERO
	var wrists := {"left": Vector3.INF, "right": Vector3.INF}
	for side: String in ["L", "R"]:
		var grasp := left if side == "L" else right
		if not grasp.has("at") or not Vector3(grasp.at).is_finite():
			continue
		var frame := _grasp_frame(side, grasp)
		var wrist: Vector3 = grasp.at - frame * (_hands.contact_centre(side, float(grasp.get("bearing", 0.0)), float(grasp.get("span", 0.0))) * size)
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone("Hand_" + side)).basis.orthonormalized()
		var error := _motion.reach_world_wrist(side, wrist, frame * rest.inverse(), float(grasp.get("weight", 1.0)))
		wrists["left" if side == "L" else "right"] = wrist
		if side == "L":
			errors.x = error
		else:
			errors.y = error
	_hands.spans = Vector2(float(left.get("span", 0.0)), float(right.get("span", 0.0)))
	# A Meshy hand closes its fingers only while it really holds (hand_pose.gd).
	# Update legacy grip morphs without seeding a generic finger pose on Meshy.
	# Its fingers must follow this hand's requested hold, or keep the clip.
	_hands.set_grip(.72)
	_hands.engaged = true
	_hands.set_sides(float(left.get("hold", 0.1)), float(right.get("hold", 0.1)))
	_hands.engaged = false
	set_meta("water_wrist_residual_m", errors)
	set_meta("hand_wrist_targets", wrists)
	_work_lean = lean_degrees
	_work_anchor = _gaze.anchor_world()


## Where the crook of a hand's closed fingers is right now, in world space.
func hand_crook(side: String, span: float = 0.0) -> Vector3:
	var skeleton := _motion.skeleton
	return skeleton.global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone("Hand_" + side)) * _hands.contact_centre(side, 0.0, span))


## Late water-interaction layer, after the authored locomotion pose. This uses
## the fitted live rig rather than replacing the character or scaling its arms.
## hold: closure of the left and right hand, 0 open to 1 closed around what
## it carries. A hand only holds what its fingers have closed on.
func apply_water_wrists(left: Vector3, right: Vector3, orientation: Basis, weights: Vector2 = Vector2.ONE, lean_degrees: float = 0.0, hold: Vector2 = Vector2(.72, .72)) -> void:
	if role != "player" or not _motion.available or not _combat_id.is_empty() or _service_external:
		return
	if lean_degrees > 0.0:
		_motion.water_upper_body(lean_degrees)
	var left_error := _motion.reach_world_wrist("L",left,orientation,weights.x) if left.is_finite() else 0.0
	var right_error := _motion.reach_world_wrist("R",right,orientation,weights.y) if right.is_finite() else 0.0
	# Update legacy grip morphs without seeding a generic finger pose on Meshy.
	# Its fingers must follow this hand's requested hold, or keep the clip.
	_hands.set_grip(.72)
	_hands.engaged = true
	_hands.set_sides(hold.x, hold.y)
	_hands.engaged = false
	set_meta("water_wrist_residual_m",Vector2(left_error,right_error))


## Where a hand with real finger joints points right now, in the skeleton's
## own space: {"wrist", "fingers", "thumb", "palm"} - palm is the direction
## the inside of the hand faces. Empty for a hand without finger joints.
func finger_hand(side: String) -> Dictionary:
	var rig := _motion.skeleton
	if not is_instance_valid(rig):
		return {}
	var word := "Left" if side == "L" else "Right"
	var hand := rig.find_bone("Hand_" + side)
	var middle := rig.find_bone(word + "HandMiddle1")
	var thumb := rig.find_bone(word + "HandThumb1")
	if hand < 0 or middle < 0 or thumb < 0:
		return {}
	var wrist := rig.get_bone_global_pose(hand).origin
	var fingers := (rig.get_bone_global_pose(middle).origin - wrist).normalized()
	var to_thumb := rig.get_bone_global_pose(thumb).origin - wrist
	to_thumb = (to_thumb - fingers * to_thumb.dot(fingers)).normalized()
	var palm := to_thumb.cross(fingers) if rig.get_bone_global_rest(hand).origin.x < 0.0 else fingers.cross(to_thumb)
	return {"wrist": wrist, "fingers": fingers, "thumb": to_thumb, "palm": palm.normalized()}


## Film pose for a figure with real fingers: both forearms come up in front of
## the belly, palms up - the right hand shows what lies on it, the left one
## bears what stands on it. Shoulders, elbows and wrists turn; nothing is stretched.
## Hold both hands out from this frame on. What lies on a palm is placed from
## the live pose in the same frame; waiting for the next pose update left the
## first picture of a hand insert aimed at the hanging hand.
func present_hands(amount: float) -> void:
	var raised := amount > 0.0 and presenting_hands <= 0.0
	presenting_hands = amount
	if raised:
		_apply_presenting_hands()


func _apply_presenting_hands() -> void:
	if presenting_hands <= 0.0 or not _motion.available or clip not in ["idle", "talk", "look"]:
		return
	var rig := _motion.skeleton
	for side: String in ["L", "R"]:
		var word := "Left" if side == "L" else "Right"
		var hand := rig.find_bone("Hand_" + side)
		var middle := rig.find_bone(word + "HandMiddle1")
		var thumb := rig.find_bone(word + "HandThumb1")
		if hand < 0 or middle < 0 or thumb < 0:
			return
		# The figure looks along the skeleton's +Z; its own outside is where the arm hangs.
		var out := signf(rig.get_bone_global_rest(hand).origin.x)
		var rest_wrist := rig.get_bone_global_rest(hand).origin
		var rest_fingers := (rig.get_bone_global_rest(middle).origin - rest_wrist).normalized()
		var rest_thumb := rig.get_bone_global_rest(thumb).origin - rest_wrist
		var rest_frame := Basis(rest_fingers, rest_fingers.cross(rest_thumb).normalized(), rest_fingers.cross(rest_fingers.cross(rest_thumb)).normalized())
		var fingers := Vector3(-out * (0.34 if side == "L" else 0.16), 0.06, 1.0).normalized()
		var to_thumb := Vector3(out, 0.10, 0.0)
		var frame := Basis(fingers, fingers.cross(to_thumb).normalized(), fingers.cross(fingers.cross(to_thumb)).normalized())
		var turn := frame * rest_frame.inverse()
		rig.force_update_all_bone_transforms()
		var shoulder := rig.get_bone_global_pose(rig.find_bone("Arm_" + side)).origin
		var arm: float = rig.get_bone_rest(rig.find_bone("Forearm_" + side)).origin.length() + rig.get_bone_rest(hand).origin.length()
		var wrist := shoulder + Vector3(-out * (0.10 if side == "L" else 0.04), -0.56 if side == "L" else -0.50, 0.50) * arm
		_motion.reach_world_wrist(side, rig.to_global(wrist), rig.global_basis.orthonormalized() * turn, smoothstep(0.0, 1.0, presenting_hands))


func _apply_jug_carry() -> void:
	if _carry_weight > 0.0 and role == "player" and clip in ["idle","march","run","talk"] and _combat_id.is_empty() and not _service_external:
		_motion.carry_left(smoothstep(0.0, 1.0, _carry_weight))
		_hands.engaged = true
		_hands.set_grip(lerpf(0.18, .65, _carry_weight))
		# The jug hangs from the left hand; the right one stays loose.
		_hands.set_sides(lerpf(0.1, 1.0, _carry_weight), 0.3 if clip == "run" else 0.1)
		_hands.engaged = false
		if hand_joints():
			# Fingers lie across the upright handle, the palm toward the jug.
			var skeleton := _motion.skeleton
			var hand := skeleton.find_bone("Hand_L")
			var wrist := skeleton.to_global(skeleton.get_bone_global_pose(hand).origin)
			var inside := -skeleton.global_basis.x.normalized() * signf(skeleton.get_bone_global_rest(hand).origin.x)
			var frame := hand_frame("L", hand_crook("L"), skeleton.global_basis.y, inside)
			if _carrying_basket:
				var axis := global_basis.z.slide(Vector3.UP).normalized()
				frame = hand_frame("L", hand_crook("L"), axis, inside, Vector3.DOWN)
			_motion.reach_world_wrist("L", wrist, frame * skeleton.get_bone_global_rest(hand).basis.orthonormalized().inverse(), smoothstep(0.0, 1.0, _carry_weight))


## Marcus as his own figure: the village child, or the separate family kept
## for the arena and the grown man. Never the player's body.
func is_marcus_figure() -> bool:
	return MarcusModel.owns(active_model_path) or (meshy_asset_id == MeshyCharacters.YOUTH_FRIEND and _uses_owner_civilian())


func _uses_owner_civilian() -> bool:
	return MeshyCharacters.is_owner_civilian(meshy_asset_id) and active_model_path.begins_with(MeshyCharacters.family_prefix(meshy_asset_id))


## Adult, explicit contextual gesture. Historical clips cannot enter this NPC path.
func play_motion18(id: String) -> bool:
	if Motion18Profile.IDENTITIES.get(id) != "npc:adult":
		return false
	if role != "resident" or age < 18 or _posed or _service_external or not _combat_id.is_empty() or not _combat_preparing.is_empty() or not _motion.available or speed > 0.12:
		return false
	if id == _motion18_id and not _motion18_stopping:
		return true
	_gaze.restore()
	if not _motion18.bind(_motion.skeleton, id, "npc:adult"):
		_clear_motion18()
		return false
	_motion18_id = id
	_motion18_elapsed = 0.0
	_motion18_weight = 0.0
	_motion18_bones = 0
	_motion18_stopping = false
	return true


func stop_motion18() -> void:
	_motion18_stopping = true


func motion18_receipt() -> Dictionary:
	if _motion18_id.is_empty():
		return {}
	return {"id": _motion18_id, "elapsed": _motion18_elapsed, "weight": _motion18_weight, "bones": _motion18_bones}


func _clear_motion18() -> void:
	_motion18.restore()
	_motion18_id = ""
	_motion18_weight = 0.0
	_motion18_elapsed = 0.0
	_motion18_bones = 0
	_motion18_stopping = false


func _advance_motion18(delta: float) -> void:
	if _motion18_id.is_empty() or delta <= 0.0:
		return
	if role != "resident" or age < 18 or speed > 0.12 or clip not in ["idle", "talk", "work", "gather"]:
		stop_motion18()
	const BLEND := 0.20
	if _motion18_stopping:
		_motion18_weight = move_toward(_motion18_weight, 0.0, delta / BLEND)
	else:
		var end := _motion18.duration()
		_motion18_elapsed = minf(_motion18_elapsed + delta, end)
		var ease := smoothstep(0.0, BLEND, _motion18_elapsed) * smoothstep(0.0, BLEND, end - _motion18_elapsed)
		_motion18_weight = ease * 0.70
	if _motion18_weight <= 0.0:
		_clear_motion18()
	else:
		_motion18_bones = _motion18.apply(_motion18_elapsed, _motion18_weight)


func _apply_motion(review: bool = false) -> void:
	_resident_walk_style.sampled_clip = ""
	if _gait_comparison != null and clip in ["march", "run"]:
		_gait_comparison.apply(_motion.skeleton, clip, phase)
		_motion.blend_transition()
		_apply_jug_carry()
		return
	if _uses_owner_civilian():
		# These are the actual fitted and tested imported body clips. Never
		# replace them with the procedural base-rig pose at the same time.
		if not review and not _posed and role == "resident" and clip == "march" and detail <= 1 \
				and not _conversation_focused and _resident_prop_kind.is_empty() and not _has_sword and not _has_shield:
			_resident_walk_style.apply(animator, _motion.skeleton, meshy_asset_id, phase, speed)
		_motion.blend_transition()
		_apply_presenting_hands()
		return
	if active_model_path.begins_with("res://assets/characters/hero_meshy_italia_"):
		# Preserve the fitted adolescent rig's authored limb and sword clips.
		_motion.blend_transition()
		# Loose fingers at rest, a closed hand around the hilt it carries.
		_hands.held.y = 0.92 if _has_sword else -1.0
		_hands.spans = Vector2.ZERO
		_hands.set_sides(0.3 if clip == "run" else 0.1, 0.3 if clip == "run" else 0.1)
		_apply_jug_carry()
		return
	if clip in ["attack","train","block"] and _can_armed_style(_armed_style):
		if _has_meshy_axe() and _armed_style in CharacterMotion.ARMED_ATTACKS:
			_apply_imported_axe_pose()
		else:
			_motion.armed_pose(_armed_style,phase,_can_armed_style("guard_front"))
		_hands.set_grip(0.95)
	elif clip in ["idle", "march", "run", "talk"]:
		_hands.set_grip(0.18 if clip != "run" else 0.34)
		if _motion.civilian:
			_motion.locomotion(clip, phase, -1.0 if review and clip in ["march", "run"] else speed / maxf(body.scale.y, 0.01), _turn_rate, _stride_turn_rate)
		else:
			_motion.imported_ambient(clip, phase)
	elif clip in ["attack", "train"] and role in ["player", "companion"] and not _has_sword:
		_hands.set_grip(0.18 + 0.82 * sin(phase * PI))
		_motion.combat("jab_right", phase)
	elif clip in ["work", "gather"] and animator and not animator.has_animation(_file_clip):
		# Only where no Meshy clip plays (legacy rigs without a work track).
		_hands.set_grip(0.34)
		_motion.imported_work(phase)
	else:
		_hands.set_grip(0.18)
	_motion.blend_transition()
	_apply_jug_carry()


func _apply_imported_axe_pose() -> void:
	# Preserve the imported actor's own skin-compatible attack as the base.
	# Its coat/arm seam has different weights than the authored hero. Apply
	# a conservative local-space overlay instead of replacing every joint.
	# Resample the base on each call so the overlay cannot accumulate.
	var rig := _motion.skeleton
	if not is_instance_valid(rig) or not animator or not animator.has_animation("attack"):
		return
	var animation := animator.get_animation("attack")
	animator.seek(clampf(phase, 0.0, 1.0) * animation.length, true)
	animator.advance(0)
	var base_positions: Array[Vector3] = []
	var base_rotations: Array[Quaternion] = []
	var base_scales: Array[Vector3] = []
	for bone in rig.get_bone_count():
		base_positions.append(rig.get_bone_pose_position(bone))
		base_rotations.append(rig.get_bone_pose_rotation(bone))
		base_scales.append(rig.get_bone_pose_scale(bone))
	if not _motion.armed_pose(_armed_style, phase, true):
		return
	const OVERLAY_WEIGHT := 0.15
	# Blow in progress on this rig: the overlay may only move as far as the
	# clip time that has passed allows. A stateless sample (review, gallery,
	# first frame of a blow, replacement rig) takes the overlay exactly.
	var count := rig.get_bone_count()
	var clip_seconds := (phase-_overlay_phase)*animation.length
	var following := _overlay_rig == rig.get_instance_id() and _overlay_style == _armed_style and _overlay_offsets.size() == count and clip_seconds >= 0.0 and clip_seconds <= 0.1
	var allowance := OVERLAY_RATE*clip_seconds
	if not following:
		_overlay_offsets.resize(count)
	for bone in count:
		rig.set_bone_pose_position(bone, base_positions[bone].lerp(rig.get_bone_pose_position(bone), OVERLAY_WEIGHT))
		# A slerp takes the shorter arc. Where the imported and the overlay
		# rotation pass 180 degrees apart, that arc flips sides between two
		# frames and a fixed share of it throws the joint by up to 54 degrees
		# (measured on the overhead blow). Fade the share out before the
		# flip, so the overlay stays continuous through it.
		var imported := base_rotations[bone]
		var overlay := rig.get_bone_pose_rotation(bone)
		var share := OVERLAY_WEIGHT*(1.0-smoothstep(OVERLAY_FADE_FROM,OVERLAY_FADE_TO,imported.angle_to(overlay)))
		var offset := imported.inverse()*imported.slerp(overlay, share)
		if following:
			# The procedural target itself can turn a forearm over within one
			# frame on this rig (shortest-arc aim past the rest axis). The
			# share of it shown here follows at a bounded rate instead.
			var shown: Quaternion = _overlay_offsets[bone]
			var change := shown.angle_to(offset)
			offset = shown.slerp(offset, minf(1.0, allowance/change)) if change > 0.00001 else shown
		_overlay_offsets[bone] = offset
		rig.set_bone_pose_rotation(bone, (imported*offset).normalized())
		rig.set_bone_pose_scale(bone, base_scales[bone])
	_overlay_rig = rig.get_instance_id()
	_overlay_style = _armed_style
	_overlay_phase = phase
	rig.force_update_all_bone_transforms()


func _distance_lod(distance: float) -> int:
	var factor := float({"low":0.55,"balanced":0.86,"high":1.15,"very_high":1.5}.get(profile,1.0))
	var distances: Array = CROWD_LOD_DISTANCES if role == "resident" else LOD_DISTANCES
	var level := 0
	for threshold: float in distances:
		if distance >= threshold * factor: level += 1
	return level


# Private ownership transfer from Main's single dialogue player. Preserve
# facial expressions, body locomotion and the existing imported model.
func _set_speech_mouth_authority(enabled: bool) -> void:
	_face._set_audio_jaw_owner(enabled)


func set_cinematic_detail(enabled: bool) -> void:
	if _cinematic_detail == enabled:
		return
	_cinematic_detail = enabled
	if enabled and body and detail != 0:
		_reload(0)
	elif not enabled:
		# The normal distance policy may resume on the next process tick.
		_lod_profile = ""


## Whether there is anybody to see. Someone whose own figure is not installed
## has no body, and nobody stands in for them.
func shown() -> bool:
	return is_instance_valid(body)


func refresh_lod(camera: Camera3D) -> void:
	if not is_instance_valid(camera) or not body: return
	if _cinematic_detail:
		if detail != 0:
			_reload(0)
		return
	var distance := global_position.distance_to(camera.global_position)
	var factor := float({"low":0.55,"balanced":0.86,"high":1.15,"very_high":1.5}.get(profile,1.0))
	var distances: Array = CROWD_LOD_DISTANCES if role == "resident" else LOD_DISTANCES
	var level := _distance_lod(distance)
	var same_profile := profile == _lod_profile
	_lod_profile = profile
	# A narrow dead band prevents repeated asset loads when walking along a LOD
	# boundary. An explicit graphics-profile change is applied without delay.
	if same_profile and detail >= 0:
		if level > detail and distance < float(distances[detail]) * factor * 1.10:
			return
		if level < detail and distance > float(distances[detail - 1]) * factor * 0.90:
			return
	if level != detail:
		_reload(level)
		return
	# The next tier toward the camera loads on a worker thread while the camera
	# is still a quarter of the way off its boundary, so the switch finds it
	# ready (a near tier takes 260-330 ms from storage on the main thread).
	var coming := _distance_lod(distance * 0.75)
	if coming == level:
		coming = _distance_lod(distance * 1.25)
	if coming != level:
		_prefetch_tier(coming)


## Starts loading a detail tier of this figure on a worker thread.
func _prefetch_tier(level: int) -> void:
	if level < 0 or level > 3 or level == detail:
		return
	var wanted := _path(level)
	if wanted.is_empty() or scenes.has(wanted) or _tier_loads.has(wanted) or not wanted.begins_with("res://assets/meshy/characters/"):
		return
	# One worker per tier, no sub-threads: with sub-threads Godot 4.7 left
	# dependency tasks behind that loaded an empty path at exit and kept the
	# exit waiting on the worker pool for ever (06.12.2026, headless tests).
	if ResourceLoader.load_threaded_request(wanted, "PackedScene", false) == OK:
		_tier_loads[wanted] = true


## A tier loaded on a worker thread joins the scene cache; `wait` takes it
## even before the worker is done (the switch needs it now).
static func _collect_tier(wanted: String, wait: bool) -> void:
	if not _tier_loads.has(wanted):
		return
	var status := ResourceLoader.load_threaded_get_status(wanted)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not wait:
		return
	if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
		var scene := ResourceLoader.load_threaded_get(wanted) as PackedScene
		if scene != null:
			scenes[wanted] = scene
	_tier_loads.erase(wanted)


func _process(delta: float) -> void:
	if not is_instance_valid(body):
		return
	_terrain_floor_offset = 0.0
	_carry_weight = move_toward(_carry_weight, 1.0 if _carrying_jug else 0.0, maxf(0.0, delta) / CARRY_BLEND_TIME)
	_gaze.restore()
	_motion18.restore()
	if not _motion18_id.is_empty() and (_posed or _service_external or not _combat_id.is_empty() or not _combat_preparing.is_empty()):
		_clear_motion18()
	_align_collision_feet()
	# NPC controllers report the measured travel speed but do not all supply
	# angular speed. Observe their completed body rotation; never rotate or
	# move the collision body from this presentation layer.
	var current_yaw := global_rotation.y
	if _automatic_turn_rate and is_finite(_previous_motion_yaw) and delta > 0.0:
		_turn_rate = clampf(angle_difference(_previous_motion_yaw, current_yaw) / delta, -3.0, 3.0)
	_previous_motion_yaw = current_yaw
	# Shorten immediately for a sharp curve, recover the full stride gradually
	# when the body aligns. An instantaneous .68 -> 1.0 stride expansion would
	# throw an airborne foot forward on the frame the controller stops turning.
	_stride_turn_rate = maxf(absf(_turn_rate), _stride_turn_rate * exp(-8.0 * maxf(0.0, delta)))
	_motion.advance(delta)
	_check_lod -= delta
	if _check_lod <= 0:
		_check_lod = 0.32
		var previous_detail := detail
		refresh_lod(get_viewport().get_camera_3d())
		if detail != previous_detail and not _motion18_id.is_empty():
			_gaze.restore()
			_motion18.restore()
	if not _combat_preparing.is_empty():
		_sample_combat_pose(_combat_preparing, 0.0, true)
		_ground_youth()
		return
	if not _combat_id.is_empty():
		_set_cloth_sway(Vector2.ZERO)
		if is_instance_valid(_resident_prop):
			_resident_prop.hide()
		if not _combat_external and _combat_duration > 0.0:
			_combat_progress = minf(1.0, _combat_progress + delta / _combat_duration)
			phase = _combat_progress
			_sample_combat_pose(_combat_id, _combat_progress)
			_hands.set_grip(0.18 + 0.82 * smoothstep(0.0, 0.15, _combat_progress) * (1.0 - smoothstep(0.82, 1.0, _combat_progress)))
			_face.advance(delta, "attack", detail)
			if _combat_progress >= 1.0:
				cancel_action()
		_ground_youth()
		return
	if _posed or _service_external:
		_set_cloth_sway(Vector2.ZERO)
		if is_instance_valid(_resident_prop):
			_resident_prop.hide()
		_ground_youth()
		# A film-posed face with its own blink rhythm keeps blinking.
		_face.tick_posed(delta, detail)
		# Cinematic talk poses remain manually sampled; explicit social gaze
		# is applied only after the authored pose. Combat samples stay pure.
		if not _service_external and is_instance_valid(_social_focus.target()):
			_apply_gaze(delta)
		_update_pose_dress()
		return
	_update_locomotion_phase(delta)
	if clip != "death":
		_remaining = maxf(0,_remaining - delta)
		if _remaining <= 0 and not (_conversation_focused and clip == "talk"):
			var next := _locomotion_clip()
			if next != clip:
				# Gait events carry over, not clip time: counted from each
				# clip's own right heel strike (0 for the convention's clips).
				var carry_phase := fposmod(phase - _contact_offset(clip) + _contact_offset(next), 1.0) if clip in ["march", "run"] and next in ["march", "run"] else 0.0
				if clip == "run" and next == "march":
					carry_phase = fposmod(_brake_carry_phase(fposmod(phase - _contact_offset("run"), 1.0)) + _contact_offset("march"), 1.0)
				if clip == "march" and next == "run" and _maps_own_gait_events():
					carry_phase = fposmod(_gait_event_phase("march", "run", fposmod(phase - _contact_offset("march"), 1.0)) + _contact_offset("run"), 1.0)
				if next in ["march", "run"] and clip not in ["march", "run"]:
					carry_phase = _step_off_phase(next)
				_play(next, carry_phase, _locomotion_blend(next, 0.20 if _uses_youth_mocap() else (ENEMY_RECOVER_BLEND if role == "enemy" and clip in ENEMY_CUE_BLENDS else 0.13)))
	if animator and animator.is_playing():
		var advance := delta
		if clip in ["march","run","retreat"]:
			var stride := locomotion_stride(clip)
			advance *= speed * animator.current_animation_length / stride
		elif role == "resident" and clip == "idle":
			advance *= _resident_tempo
		elif clip == "attack" and _strike_windup > 0.0:
			advance = _strike_clip_time(_strike_elapsed+delta)-_strike_clip_time(_strike_elapsed)
			_strike_elapsed += delta
		animator.advance(advance)
		if _variant_left > 0.0 and _clip_variant_count(clip) > 1 and not _posed:
			_variant_left -= advance
			if _variant_left <= 0.0:
				# The clip has run once through: the next one of its kind takes over.
				_variant_turn += 1
				if _clip_variant(clip) != _file_clip:
					var held := _remaining
					_play(clip, 0.0, 0.35)
					_remaining = held
				else:
					_variant_left = animator.current_animation_length
		if animator.current_animation != "":
			phase = animator.current_animation_position / animator.current_animation_length
	elif animator and _variant_left > 0.0 and _clip_variant_count(clip) > 1 and not _posed:
		# A single Meshy break (a scratch, a stretch) has ended on its last
		# frame: the next stance takes over from that pose.
		_variant_left = 0.0
		_variant_turn += 1
		var held := _remaining
		_play(clip, 0.0, 0.35)
		_remaining = held
	_apply_motion()
	_advance_motion18(delta)
	_plant_contacts(delta)
	_ground_youth()
	_face.advance(delta,clip,detail)
	_apply_gaze(delta)
	_update_cloth_sway(delta)
	# Setting a carried prop earlier leaves it above the planted hand.
	_sync_resident_prop()


## Standing with nothing to do: the player's figure and the named story
## figures take Meshy's idle breaks. Any step, word, load or pose ends them.
func _takes_idle_breaks() -> bool:
	return (role == "player" or _uses_owner_civilian()) and not _library_asset().is_empty()


func _idle_breaks_free() -> bool:
	# A film figure (set_cinematic_detail) makes only the gestures its shot
	# authors: a break taken at random repeats across shots and can say what
	# the scene does not (VID-A E4: a scratch at the head read as a giggle;
	# regie Messlatte 6, at most one deliberate gesture per figure and shot).
	if not _takes_idle_breaks() or _cinematic_detail:
		return false
	return speed < 0.05 and absf(_turn_rate) < 0.2 and detail <= 1 and not _posed and not _service_external \
		and _combat_id.is_empty() and _combat_preparing.is_empty() and not _carrying_jug and not _has_sword and not _loaned_gear \
		and not _conversation_focused and _motion18_id.is_empty() and _resident_prop_kind.is_empty() \
		and not is_instance_valid(_social_focus.partner) and not is_instance_valid(_social_focus.speaker)


## Measurement switch (before/after); production player keeps it on.
var locomotion_phases_enabled := true


func _uses_locomotion_phases() -> bool:
	return role == "player" and locomotion_phases_enabled


func _update_locomotion_phase(delta: float) -> void:
	if not _uses_locomotion_phases() or delta <= 0.0:
		return
	var collision_owner := get_parent() as CharacterBody3D
	var grounded := collision_owner == null or collision_owner.is_on_floor()
	_phase_acceleration = LocomotionPhases.smooth_acceleration(_phase_acceleration, _phase_previous_speed, speed, delta, grounded, _phase_has_previous)
	_phase_previous_speed = speed
	_phase_has_previous = true
	var next := LocomotionPhases.next_phase(locomotion_phase, speed, _phase_acceleration, _turn_rate, grounded, PHASE_TURN_THRESHOLD)
	if next != locomotion_phase:
		var previous := locomotion_phase
		locomotion_phase = next
		locomotion_phase_changed.emit(previous, next)


func reset_locomotion_phase() -> void:
	locomotion_phase = LocomotionPhases.Phase.IDLE
	_phase_acceleration = 0.0
	_phase_previous_speed = 0.0
	_phase_has_previous = false
	_turn_contacts_active = false


## Crossfade for an automatic locomotion clip change. Only the existing
## clips are used: Anlauf enters the authored stride a little faster,
## Bremsen/Auslauf settles into idle more slowly. Other actors unchanged.
func _locomotion_blend(next: String, fallback: float) -> float:
	if not _uses_locomotion_phases():
		return fallback
	if next in ["march", "run"] and clip == "idle" and locomotion_phase == LocomotionPhases.Phase.START:
		return START_BLEND
	if next == "idle" and clip in ["march", "run"]:
		return BRAKE_SETTLE_BLEND
	return fallback


## Turning on the spot keeps the planted soles with the existing
## CharacterMotion alternating turn steps instead of rotating both feet
## with the body. Held until the last step lands, then crossfaded out.
func _turn_contacts_wanted() -> bool:
	if not _uses_locomotion_phases() or clip != "idle":
		return false
	return locomotion_phase == LocomotionPhases.Phase.TURN_IN_PLACE or (_turn_contacts_active and not _motion._turn_step_side.is_empty())


## Largest JawOpen weight of this figure's face for a voice-driven mouth.
func face_jaw_cap() -> float:
	return _face.jaw_cap()


## The feeling a line leaves on this face until the next line
## (scripts/story/line_moods.gd); "neutral" clears it.
func set_face_mood(mood: String) -> void:
	_face.set_mood(mood)


func face_mood() -> String:
	return _face.current_mood()


func gaze_anchor() -> Vector3:
	var anchor := _gaze.anchor_world()
	return anchor if anchor.is_finite() else global_position + Vector3.UP * 0.42


func set_gaze_target(target: Node3D, turn_body: bool = false) -> void:
	_social_focus.set_dialog(target, turn_body)
	_sync_gaze_physics()


func set_gaze_speaker(target: Node3D) -> void:
	_social_focus.set_speaker(target)
	_sync_gaze_physics()


func clear_gaze_target() -> void:
	_social_focus.clear()
	_sync_gaze_physics()


func set_ambient_gaze(enabled: bool) -> void:
	_social_focus.ambient_enabled = enabled
	if not enabled and not is_instance_valid(_social_focus.partner) and not is_instance_valid(_social_focus.speaker):
		_social_focus.clear()
	_sync_gaze_physics()


func _sync_gaze_physics() -> void:
	# Unfocused residents never incur a new per-physics-frame callback.
	set_physics_process((role == "player" and _social_focus.ambient_enabled) or is_instance_valid(_social_focus.partner) or is_instance_valid(_social_focus.speaker))


func _gaze_allowed() -> bool:
	return detail >= 0 and detail <= 1 and clip in ["idle", "march", "run", "talk"] and _combat_id.is_empty() and not _service_external


func _physics_process(delta: float) -> void:
	if role != "player" and not is_instance_valid(_social_focus.partner) and not is_instance_valid(_social_focus.speaker):
		_social_focus.clear()
		_sync_gaze_physics()
		return
	# A passer-by may briefly attract a standing player. During travel the
	# route owns neutral gaze; explicit dialog/speaker targets still take
	# precedence. This also releases old ambient targets on the first step.
	_social_focus.update(self, delta, role == "player" and _gaze_allowed() and clip in ["idle", "talk"] and not _posed)
	if _social_focus.face_body and role == "player" and speed < 0.10 and not _posed and _gaze_allowed() and _social_focus.point().is_finite():
		var offset := _social_focus.point() - global_position
		if Vector2(offset.x, offset.z).length() > 0.20:
			var heading := global_rotation
			heading.y = rotate_toward(heading.y, atan2(-offset.x, -offset.z), minf(delta, 0.1) * 2.8)
			global_rotation = heading


func set_work_gaze(point: Vector3) -> void:
	# A new action starts at its own point; within one the gaze travels.
	if _work_gaze_age > 2 or not _work_gaze.is_finite():
		_work_gaze = point
	_work_gaze_goal = point
	_work_gaze_age = 0


## The work point as the head layer must see it. The head is aimed before the
## upper body leans over the work, so the lean is taken out of the direction
## and the direction is read from where the head really was.
func _work_gaze_point() -> Vector3:
	var anchor := _gaze.anchor_world()
	var toward := _work_gaze - (_work_anchor if _work_anchor.is_finite() else anchor)
	if absf(_work_lean) > 0.01 and is_instance_valid(_gaze.skeleton):
		var frame := _gaze.skeleton.global_basis.orthonormalized()
		toward = frame * (Basis(Vector3.RIGHT, -deg_to_rad(_work_lean)) * (frame.inverse() * toward))
	return anchor + toward


func _apply_gaze(delta: float) -> void:
	var relevant := role in ["player", "companion"] or is_instance_valid(_social_focus.target())
	# The original youth has a chest/neck but no independent eyeball rig.
	# Only add subtle torso motion when it cannot disturb held props or combat.
	var natural_scan := role == "player" and _social_focus.ambient_enabled and clip in ["idle", "talk"] and not _posed
	var upper_body := role == "player" and _uses_youth_mocap() and clip in ["idle", "talk"] and not _carrying_jug and not _posed and not _loaned_gear
	# Running needs a stable look ahead even if a conversation target remains
	# registered. The same reversible head layer returns to neutral smoothly;
	# suspending it used to expose whichever sideways pose was in the clip.
	var point := Vector3.INF if clip == "run" else _social_focus.point()
	_work_gaze_age += 1
	if work_gaze_enabled and _work_gaze_age <= 2 and _work_gaze.is_finite() and not is_instance_valid(_social_focus.target()):
		# The eyes leave one thing for the next; they do not jump with the phase.
		_work_gaze = _work_gaze.lerp(_work_gaze_goal, 1.0 - exp(-4.0 * clampf(delta, 0.0, 0.1)))
		point = _work_gaze_point()
		natural_scan = false
		# A film figure's eyes on its work are authored by the shot (VID-A:
		# Julia's on the bread, Silvanus' on the hinge post); without this a
		# resident's head followed the clip and Julia looked aside in E4.
		relevant = relevant or _cinematic_detail
	_gaze.apply(delta, global_basis, point, clip, relevant and _gaze_allowed(), natural_scan, upper_body)


func _bind_cloth_sway() -> void:
	_cloth_targets.clear()
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var left := mesh.find_blend_shape_by_name("ClothHemLeft")
		var right := mesh.find_blend_shape_by_name("ClothHemRight")
		if left >= 0 and right >= 0:
			_cloth_targets.append({"mesh":mesh,"left":left,"right":right})
	_set_cloth_sway(_cloth_weight if clip in ["march","run"] and detail < 2 else Vector2.ZERO)


func _set_cloth_sway(weights: Vector2) -> void:
	_cloth_weight = weights
	for entry: Dictionary in _cloth_targets:
		var mesh: MeshInstance3D = entry.mesh
		if is_instance_valid(mesh):
			mesh.set_blend_shape_value(int(entry.left), weights.x)
			mesh.set_blend_shape_value(int(entry.right), weights.y)


func _update_pose_dress() -> void:
	if _pose_dress.bound() and is_instance_valid(body):
		_pose_dress.apply(body.global_position.y)


func _update_cloth_sway(delta: float) -> void:
	_update_pose_dress()
	if _cloth_targets.is_empty():
		return
	var swing := 0.0
	if clip in ["march","run"] and detail < 2:
		# Phase-lagged lower hem only. Sleeves, body and hands have zero
		# morph delta. This is bounded secondary animation, not cloth physics.
		var intensity := clampf(speed / 3.5, 0.0, 1.0)
		swing = intensity * sin(phase * TAU - 0.55)
	var target := Vector2(maxf(-swing,0.0), maxf(swing,0.0))
	_set_cloth_sway(_cloth_weight.lerp(target,1.0-exp(-12.0*clampf(delta,0.0,0.1))))


func _ground_youth() -> void:
	if _uses_youth_mocap() and is_finite(youth_ground_floor_y):
		# With per-foot terrain contacts the lowest sole belongs on its own
		# (lower) ground, not on the capsule's centre support.
		var uneven := _motion._terrain_active and _motion.terrain_uneven()
		_youth_soles.apply_to_floor(youth_ground_floor_y + _terrain_floor_offset,clip,phase,0.0 if uneven else .16)
		if uneven:
			_clear_youth_soles()


## The recorded stride reaches below the body's support plane before each
## landing. Level ground absorbs that in the pelvis pass above; on a grade
## that pass may only remove floating, so the landing sole sank into the
## rising ground (20° jog: 35 samples deeper than 2.5 cm, 9.1 cm at most).
## Each foot now clears its own sampled ground: only a penetrating foot is
## lifted, with unchanged leg lengths. Never the body, capsule or a planted
## sole that already rests on its ground.
const YOUTH_SOLE_CLEAR_MAX_M := .16
func _clear_youth_soles() -> void:
	var collision_owner := get_parent() as CharacterBody3D
	if collision_owner == null or not _terrain_contacts_enabled(collision_owner):
		return
	var rig := _motion.skeleton
	var space := collision_owner.get_world_3d().direct_space_state
	for side in 2:
		var label := "L" if side == 0 else "R"
		var bone := rig.find_bone("Foot_" + label)
		if bone < 0:
			continue
		var ankle := rig.global_transform * rig.get_bone_global_pose(bone).origin
		var query := PhysicsRayQueryParameters3D.create(ankle + Vector3.UP * .22, ankle + Vector3.DOWN * .50, 1, [collision_owner.get_rid()])
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit.normal
		if not normal.is_finite() or normal.dot(Vector3.UP) < cos(collision_owner.floor_max_angle):
			continue
		var gap := _youth_soles.side_gap(side, hit.position, normal)
		if is_finite(gap) and gap < 0.0:
			_motion.raise_foot(label, minf(-gap / normal.y, YOUTH_SOLE_CLEAR_MAX_M), clip in ["march", "run"])


## Read-only copy of the per-foot ground probe for measurements.
func terrain_probe_report() -> Dictionary:
	return _motion.terrain_report.duplicate() if _motion._terrain_active else {}


func _terrain_contacts_enabled(collision_owner: CharacterBody3D) -> bool:
	return role == "player" and collision_owner != null and detail <= 1 and is_finite(youth_ground_floor_y) and _uses_youth_mocap() and clip in ["idle", "march", "run"]


func _align_collision_feet() -> void:
	# Civilian and original-youth skins are authored with soles at model y=0.
	# Their collision owners do not all use the player's 1.8 m centred capsule:
	# Marcus has a 1.72 m capsule at y=.9. Using the same -0.9 visual anchor
	# put his soles 4 cm below its bottom after gravity settled the body.
	# Derive this attachment from the real shape, after callers position Figure.
	# Military exports retain their separate AuthoredGround calibration.
	if not is_instance_valid(body) or not (_motion.civilian or _uses_youth_mocap()):
		return
	var collision_owner := get_parent() as CharacterBody3D
	if collision_owner == null:
		return
	for child: Node in collision_owner.get_children():
		if not child is CollisionShape3D or child.disabled or not child.shape is CapsuleShape3D:
			continue
		var shape := child as CollisionShape3D
		var capsule := shape.shape as CapsuleShape3D
		var foot := shape.transform * Vector3(0.0, -capsule.height * 0.5, 0.0)
		var anchor := (transform.affine_inverse() * foot).y
		if _motion.civilian and role in ["resident", "regional_worker"] and not collision_owner.is_on_floor() and _swept_npc_support(collision_owner):
			# Horizontally swept residents keep capsule clearance even on a level
			# street. Attach the sole to the real floor beneath that clearance.
			anchor -= (global_transform.basis.inverse() * collision_owner.up_direction * _npc_floor_drop).y
		if absf(body.position.y - anchor) > 0.00001:
			body.position.y = anchor
			_motion.reset_world_contacts()
		return


static func far_foot_contacts(profile_id: String) -> bool:
	if _far_foot_contacts.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/quality_profiles.json"))
		var profiles: Dictionary = parsed.get("profiles",{}) if parsed is Dictionary else {}
		for id: String in profiles:
			_far_foot_contacts[id] = bool(profiles[id].get("far_actor_foot_contacts",true))
		_far_foot_contacts["__loaded"] = true
	return bool(_far_foot_contacts.get(profile_id,true))


func _plant_contacts(delta: float) -> void:
	# A world contact is valid only while the collision owner has support.
	# Capturing idle feet during spawn settling (or after leaving a ledge)
	# leaves the soles hanging at their old world height as the capsule falls.
	var collision_owner := get_parent() as CharacterBody3D
	if collision_owner != null and not collision_owner.is_on_floor() and ((clip == "work" and resident_id != "sextus") or not _swept_npc_support(collision_owner)):
		_motion.reset_world_contacts()
		_motion.reset_terrain()
		return
	# Paket 14: ground rays per foot only for the near player (Fold7 budget).
	var terrain := _terrain_contacts_enabled(collision_owner)
	_motion.terrain_enabled = terrain
	if terrain:
		_motion.terrain_exclude = [collision_owner.get_rid()]
		_terrain_floor_offset = _motion.probe_terrain(youth_ground_floor_y, delta)
	else:
		_motion.reset_terrain()
	# Recovered profile-gated far-foot optimisation. Never remove near,
	# story, player, companion or combat contacts; authored gait remains.
	if detail == 3 and role == "resident" and resident_id.is_empty() and clip in ["idle","march","run"] and not far_foot_contacts(profile):
		_motion.reset_world_contacts()
		return
	# The recorded defensive step already includes its own foot placement.
	# Do not lock both ankles through a captured guard or flatten toe roll.
	if _uses_youth_mocap() and clip in ["idle","block"]:
		if _turn_contacts_wanted() or (clip == "idle" and terrain and _motion.terrain_uneven()):
			_turn_contacts_active = true
			_motion.plant_world_feet(clip, phase, delta, 0.56)
			return
		if _turn_contacts_active:
			# Fade from the last planted pose; never snap the soles back.
			# Solve the held contacts once more so the captured pose is the
			# planted one the viewer saw, then crossfade to the authored idle.
			_turn_contacts_active = false
			_motion.plant_world_feet(clip, phase, delta, 0.56)
			_motion.capture_transition(TURN_RELEASE_BLEND)
		_motion.reset_world_contacts()
		return
	var stance := _contact_stance(clip)
	var preserve_roll := _uses_youth_mocap() and clip in ["march","run"]
	var surface_target := Callable()
	var arena_contact := fit_marcus_arena_floor and role == "companion" and MarcusModel.owns(active_model_path) and clip in ["idle", "march", "run", "block", "train"]
	if arena_contact and collision_owner != null and collision_owner.is_on_floor():
		surface_target = _authored_surface_target.bind(collision_owner)
	elif collision_owner != null and detail <= 1 and clip in ["idle", "march", "run"]:
		var floor_normal := collision_owner.get_floor_normal() if collision_owner.is_on_floor() else Vector3.UP
		var tilt_limit := cos(deg_to_rad(3.0))
		if role == "companion" and MarcusModel.owns(active_model_path) and floor_normal.dot(Vector3.UP) < tilt_limit:
			surface_target = _authored_surface_target.bind(collision_owner)
		elif role == "resident" and age >= 18 and _motion.civilian \
				and active_model_path in ["res://assets/characters/frontier_civilian_man_0.glb", "res://assets/characters/frontier_civilian_man_1.glb",
				"res://assets/characters/frontier_civilian_woman_0.glb", "res://assets/characters/frontier_civilian_woman_1.glb"]:
			if not collision_owner.is_on_floor() and _swept_npc_support(collision_owner):
				floor_normal = _npc_floor_contact.get_normal()
			if floor_normal.dot(Vector3.UP) < tilt_limit:
				var soles := AuthoredGround.civilian_sandal_patches(active_model_path, body, _motion.skeleton)
				if not soles.is_empty():
					surface_target = _authored_surface_target.bind(collision_owner, soles)
	# The lock counts from the right heel strike; a Meshy clip of the figure's
	# own puts both strikes where they were measured, not at the clip's start.
	_motion.plant_world_feet(clip, fposmod(phase - _contact_offset(clip), 1.0), delta, stance, preserve_roll, surface_target, _left_contact_offset(clip))


func _authored_surface_target(side: String, target: Transform3D, supported: bool, owner: CharacterBody3D, soles: Dictionary = {}) -> Transform3D:
	# Solve at the final world-space support target, which can trail the capsule on a slope.
	var ankle := target.origin
	var space := owner.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ankle + Vector3.UP * 0.35, ankle + Vector3.DOWN * 0.60, 1, [owner.get_rid()])
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return target
	var normal: Vector3 = hit.normal
	var surface: Vector3 = hit.position
	if normal.dot(Vector3.UP) < cos(owner.floor_max_angle):
		return target
	var rig := _motion.skeleton
	var foot := rig.find_bone("Foot_" + side)
	var shin := rig.find_bone("Shin_" + side)
	var rest_inverse := rig.get_bone_global_rest(foot).basis.orthonormalized().inverse()
	if supported:
		var up := (target.basis * rest_inverse * Vector3.UP).normalized()
		target.basis = Basis(Quaternion(up, normal)) * target.basis
	var footprint := target.basis * rest_inverse
	# Footprint data are in the model's rest frame (metres from its ankle).
	# The fallback covers only the original Marcus boot.
	var sole: Dictionary = soles.get(side, {})
	var toe: Vector3 = sole.get("toe", Vector3(0, -0.051, 0.167))
	var depth: float = sole.get("depth", 0.061)
	if supported:
		var forward := (footprint * Vector3.BACK).normalized()
		var hip := rig.global_transform * _motion._point("Thigh_" + side)
		var rig_scale := rig.global_transform.basis.get_scale().y
		var reach := (rig.get_bone_rest(shin).origin.length() + rig.get_bone_rest(foot).origin.length()) * rig_scale
		var lowest_hip := hip - Vector3.UP * 0.16 * rig_scale
		var grounded_ankle := Vector3(ankle.x, surface.y + depth * rig_scale / maxf(normal.y, 0.1), ankle.z)
		if lowest_hip.distance_to(grounded_ankle) > reach and (hip - ankle).dot(forward) > 0.0:
			# Roll the heel up around the planted toe only when the trailing leg needs it.
			var toe_offset := footprint * toe
			var planted_toe := ankle + toe_offset
			planted_toe.y -= (planted_toe - surface).dot(normal) / normal.y
			var axis := normal.cross(forward).normalized()
			var low := 0.0
			var high := deg_to_rad(68.0)
			for iteration in 6:
				var angle := (low + high) * 0.5
				var trial_ankle := planted_toe - Basis(axis, angle) * toe_offset
				if trial_ankle.distance_to(lowest_hip) > reach:
					low = angle
				else:
					high = angle
			target.basis = Basis(axis, high) * target.basis
			footprint = target.basis * rest_inverse
			ankle = planted_toe - footprint * toe
			target.origin = ankle
	var minimum := INF
	var across := -1.0 if side == "L" else 1.0
	var corners: PackedVector3Array = sole["points"] if not sole.is_empty() else PackedVector3Array([Vector3(0, -0.054, -0.057), toe, Vector3(-0.055, -0.053, 0.055),
			Vector3(0.055, -0.053, 0.055), Vector3(across * 0.012, -0.061, 0.106)])
	for corner: Vector3 in corners:
		minimum = minf(minimum, (ankle + footprint * corner - surface).dot(normal))
	var correction := -minimum / normal.y
	target.origin.y += correction if supported else maxf(0.0, correction)
	return target


func _swept_npc_support(owner: CharacterBody3D) -> bool:
	# Horizontal sweeps and story placements never populate is_on_floor().
	# Check actual support under the capsule without translating the actor.
	var smith_at_work := resident_id == "sextus" and _uses_owner_civilian() and speed < 0.06 and clip in ["idle", "talk", "work"]
	if not smith_at_work and (detail > 1 or role not in ["resident", "regional_worker", "enemy", "mentor", "recruit"] or clip not in ["idle", "march", "run", "talk", "work"]):
		return false
	if not _motion.available or not is_visible_in_tree():
		return false
	var tick := Engine.get_physics_frames()
	var at := owner.global_transform
	if tick != _npc_floor_frame or not at.is_equal_approx(_npc_floor_at):
		_npc_floor_frame = tick
		_npc_floor_at = at
		_npc_floor_drop = INF
		if owner.test_move(at, -owner.up_direction * 0.10, _npc_floor_contact, owner.safe_margin, true) and _npc_floor_contact.get_normal().dot(owner.up_direction) >= cos(owner.floor_max_angle):
			_npc_floor_drop = maxf(0.0, -_npc_floor_contact.get_travel().dot(owner.up_direction))
	return is_finite(_npc_floor_drop)


func world_foot_supported(side: String) -> bool:
	# A figure that walks on its own clips has no solved contact: its foot
	# bears while the ankle is down at its standing height.
	if _uses_owner_civilian() and is_instance_valid(_motion.skeleton) and _motion._ids.has("Foot_" + side):
		var foot: int = _motion._ids["Foot_" + side]
		return _motion.skeleton.get_bone_global_pose(foot).origin.y <= _motion.skeleton.get_bone_global_rest(foot).origin.y + OWN_SOLE_DOWN_M
	return _motion.world_foot_supported(side)
