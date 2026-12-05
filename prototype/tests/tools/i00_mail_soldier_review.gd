extends SceneTree
# Quarantined visual candidate harness; don't run in the production build.
const Director := preload("res://scripts/cinematic/opening_director.gd")
const Stage := preload("res://scripts/cinematic/i00_stage.gd")
const ENV := "IMPERATHEN_PRIVATE_I00_MESHY_REVIEW_GLB"
var failures: Array[String] = []
var count := 0

func _initialize() -> void:
	call_deferred("_run")

func check(found: bool, label: String) -> void:
	count += 1
	if not found:
		failures.append(label)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or args.size() != 1:
		quit(2)
		return
	root.size = Vector2i(1280,720)
	OS.unset_environment(ENV)
	var baseline := Stage.new()
	root.add_child(baseline)
	baseline.ensure_built()
	check(baseline.find_children("*","Skeleton3D",true,false).is_empty(),"Ordinary intro still has no unapproved cast")
	baseline.queue_free()
	await process_frame
	OS.set_environment(ENV,args[0]+".missing")
	var absent := Stage.new()
	root.add_child(absent)
	absent.ensure_built()
	check(absent.find_children("*","Skeleton3D",true,false).is_empty(),"Missing candidate never brings an old soldier back")
	absent.queue_free()
	await process_frame
	OS.set_environment(ENV,args[0])
	var stage_world := Node3D.new()
	root.add_child(stage_world)
	var gameplay := Camera3D.new()
	gameplay.name="WorldCamera"
	stage_world.add_child(gameplay)
	var film := Director.new()
	stage_world.add_child(film)
	check(film.setup(stage_world),"Real opening director binds")
	check(film.play("aquileia_detail",6.0,false,0.0),"Existing textile close-up still resolves")
	var stage: Node3D = film.get("_i00_stage")
	var actor := stage.get_node_or_null("MeshyMailSoldierReview") if is_instance_valid(stage) else null
	check(actor != null,"The new exact soldier is mounted in actual I-00")
	check(stage != null and stage.find_children("CommandVexillum_*","Node3D",false,false).size()==3,"Real set retains three standards")
	if actor != null:
		var rigs := actor.find_children("*","Skeleton3D",true,false)
		var players := actor.find_children("*","AnimationPlayer",true,false)
		check(rigs.size()==1 and players.size()==1,"Exact isolated skin and animator retained")
		if rigs.size()==1 and players.size()==1:
			var rig := rigs[0] as Skeleton3D
			var head := rig.find_bone("Head")
			var player := players[0] as AnimationPlayer
			check(head>=0 and rig.get_bone_count()==15 and player.has_animation("idle"),"The new model's identity and native idle clip survived")
			for size in [Vector2i(1280,720),Vector2i(2176,1812)]:
				root.size=size
				await process_frame
				for at: float in [0.0,.5,1.0]:
					film.play("legions_rain",6.0,false,at*6.0,at)
					var face := rig.to_global(rig.get_bone_global_pose(head).origin)
					check(film.camera.is_position_in_frustum(face),
						"Actual cut keeps soldier's head in frame at %s / %.1f" % [size,at])
			var before := player.current_animation_position
			stage.set_presentation_paused(true)
			stage.sample_presentation(8.15)
			check(is_equal_approx(before,player.current_animation_position),"Review cast obeys film pause")
			stage.set_presentation_paused(false)
			stage.sample_presentation(9.34)
			check(not is_equal_approx(before,player.current_animation_position),"Review cast follows the film clock")
	OS.unset_environment(ENV)
	print("I00_MAIL_REVIEW %s" % JSON.stringify({"checks":count,"failures":failures,"released":false}))
	quit(0 if failures.is_empty() else 1)
