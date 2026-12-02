extends SceneTree
## Real historical staging under the production director. This measures native
## light/resource ownership, imported bones and cloth time, not rendered quality.

const Director = preload("res://scripts/cinematic/opening_director.gd")

var checks := 0
var failures: Array[String] = []
var measurements: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: " + label)


func _head(figure: Node3D) -> Transform3D:
	var rig: Skeleton3D = figure._motion.skeleton
	var bone := rig.find_bone("Head") if rig != null else -1
	_check(bone >= 0, "The original figure has an actual measurable head bone")
	return rig.get_bone_global_pose(bone) if bone >= 0 else Transform3D.IDENTITY


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var gameplay := Camera3D.new()
	gameplay.name = "WorldCamera"
	gameplay.position = Vector3(2.0, 3.0, 11.0)
	gameplay.fov = 54.0
	world.add_child(gameplay)
	gameplay.look_at(Vector3(0.0, 1.0, 3.0))
	gameplay.make_current()
	var original_camera := gameplay.global_transform
	var sun := DirectionalLight3D.new()
	sun.name = "AfternoonSun"
	sun.light_color = Color(1.0, 0.96, 0.89)
	sun.light_energy = 1.4
	sun.shadow_opacity = 0.68
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	world.add_child(sun)
	var original_color := sun.light_color
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = 0.83
	environment.ambient_light_color = Color(0.7, 0.8, 0.9)
	environment.tonemap_exposure = 1.12
	environment.fog_enabled = false
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.12, 0.36, 0.7)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	var holder := WorldEnvironment.new()
	holder.environment = environment
	world.add_child(holder)
	var original_sky_color := sky_material.sky_top_color
	var director := Director.new()
	world.add_child(director)
	_check(director.setup(world), "The production director binds the real gameplay camera")
	var previous_camera_environment := Environment.new()
	director.camera.environment = previous_camera_environment
	director.begin_beat("")
	_check(director.play("legions_rain", 5.0, false, 0.0), "The historical rain shot starts with the film owner's explicit clock")
	_check(not director.is_processing(), "Explicit beat sampling disables the director's autonomous tick")
	var stage := director._i00_stage as Node3D
	_check(stage != null and stage._formation.size() == 54, "The original historical stage supplies all 54 actual rigs")
	_check(not stage.is_processing(), "The film stage has exactly one clock owner")
	var rain := stage.get_node_or_null("Rain") as GPUParticles3D
	_check(rain != null and is_equal_approx(rain.speed_scale, 1.0), "The original rain layer runs during visible playback")
	var storm := director.camera.environment
	_check(storm != null and storm != environment and storm != previous_camera_environment, "Rain uses a camera-owned Environment")
	_check(storm.sky != null and storm.sky != sky and storm.sky.sky_material != sky_material, "The storm owns its sky without mutating the shared village sky")
	_check(storm.background_mode == Environment.BG_SKY and storm.fog_enabled and storm.fog_density > 0.0, "The active historical camera has its actual storm sky and fog")
	_check(storm.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and is_zero_approx(storm.ambient_light_sky_contribution), "Rain light uses its deliberate ambient colour")
	_check(is_equal_approx(sun.light_energy, 1.4 * 0.42) and is_equal_approx(sun.shadow_opacity, 0.68 * 0.35), "The real sunlight and shadow contrast are reduced for rain")
	_check(sun.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_ONLY, "The real directional sun cannot add a bright sky disc to the storm")
	_check(environment.sky == sky and sky.sky_material == sky_material and sky_material.sky_top_color == original_sky_color, "The original village sky resources are unchanged")
	_check(not environment.fog_enabled and is_equal_approx(environment.tonemap_exposure, 1.12), "Historical fog and exposure never leak into the shared environment")
	var near := stage._formation[0] as Node3D
	var far := stage._formation[17] as Node3D
	var commander := stage.call("speaker", "labienus") as Node3D
	_check(not near.is_processing() and not far.is_processing() and not commander.is_processing(), "Formation and commanders leave their bone clock to the stage")
	var near_before := _head(near)
	var far_before := _head(far)
	var commander_before := _head(commander)
	var banner := stage._standards[0] as Node3D
	var wind_before := float(banner.textile.get_shader_parameter("wind_seconds"))
	director.sample("legions_rain", 0.2, 1.0)
	_check(is_equal_approx(stage._legion_clock, 1.0), "The actual stage consumes the explicit film second")
	_check(not _head(near).is_equal_approx(near_before), "Explicit film time changes the original front-row bone pose")
	_check(not _head(far).is_equal_approx(far_before), "Explicit film time also changes the original far-row rig")
	_check(not _head(commander).is_equal_approx(commander_before), "Silent commanders follow the same sampled film clock")
	_check(not is_equal_approx(float(banner.textile.get_shader_parameter("wind_seconds")), wind_before), "Explicit film time reaches the actual cloth shader")
	var sampled_head := _head(near)
	var sampled_wind := float(banner.textile.get_shader_parameter("wind_seconds"))
	director.sample("legions_rain", 0.2, 1.0)
	_check(_head(near).is_equal_approx(sampled_head) and is_equal_approx(float(banner.textile.get_shader_parameter("wind_seconds")), sampled_wind), "Sampling the same timestamp does not double-advance the presentation")
	for frame in 3:
		await process_frame
	_check(is_equal_approx(stage._legion_clock, 1.0) and _head(near).is_equal_approx(sampled_head), "Idle engine frames cannot advance a manually owned stage")
	director.set_paused(true)
	director.sample("legions_rain", 0.6, 3.0)
	stage.call("sample_presentation", 4.0)
	_check(is_equal_approx(stage._legion_clock, 1.0) and _head(near).is_equal_approx(sampled_head), "Pause blocks both explicit director and stage bone sampling")
	_check(is_equal_approx(float(banner.textile.get_shader_parameter("wind_seconds")), sampled_wind) and is_zero_approx(rain.speed_scale), "Pause freezes cloth and the real rain clock")
	director.set_paused(false)
	director.sample("legions_rain", 0.4, 2.0)
	_check(is_equal_approx(stage._legion_clock, 2.0) and not _head(near).is_equal_approx(sampled_head), "Resume samples the caller's film time without a hidden extra tick")
	sampled_head = _head(near)
	sampled_wind = float(banner.textile.get_shader_parameter("wind_seconds"))
	world.hide()
	director.sample("legions_rain", 0.8, 4.0)
	_check(is_equal_approx(stage._legion_clock, 2.0) and _head(near).is_equal_approx(sampled_head), "A hidden parent freezes actual stage bones despite explicit camera sampling")
	_check(is_equal_approx(float(banner.textile.get_shader_parameter("wind_seconds")), sampled_wind) and is_zero_approx(rain.speed_scale), "Parent visibility also freezes wind and rain")
	world.show()
	_check(is_equal_approx(rain.speed_scale, 1.0), "Restoring parent visibility resumes the rain layer")
	director.begin_beat("labienus")
	_check(director.play("labienus_orders", 5.0, false, 0.0), "A following spoken historical beat starts")
	_check(is_equal_approx(stage._legion_clock, 2.0), "A new beat keeps the stage's cumulative presentation time")
	var speaking_before := _head(commander)
	director.sample("labienus_orders", 0.15, 0.75)
	_check(is_equal_approx(stage._legion_clock, 2.75) and not _head(commander).is_equal_approx(speaking_before), "The new beat advances the actual speaking rig and cumulative stage time")
	speaking_before = _head(commander)
	director.set_paused(true)
	director.sample("labienus_orders", 0.4, 2.0)
	_check(_head(commander).is_equal_approx(speaking_before), "Paused historical dialogue also freezes the actual speaker's bones")
	director.set_paused(false)
	measurements["sampled_stage_seconds"] = stage._legion_clock
	measurements["rain_sun_energy"] = sun.light_energy
	measurements["rain_shadow_opacity"] = sun.shadow_opacity
	director.begin_beat("")
	_check(director.play("i01_table_detail", 4.0, false, 0.0), "History can hand off directly to the existing childhood interior shot")
	_check(not stage.visible and is_zero_approx(rain.speed_scale), "The historical stage and rain stop at the I-01 transition")
	_check(director.camera.environment != storm, "Childhood never inherits the historical storm Environment")
	_check(is_equal_approx(sun.light_energy, 1.4) and is_equal_approx(sun.shadow_opacity, 0.68) and sun.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY, "History-specific sun fields are restored exactly before I-01 lighting")
	_check(director._rig != null and director._rig.visible, "The existing family-interior light rig still owns I-01 presentation")
	_check(is_equal_approx(environment.ambient_light_energy, 0.83 * director.INTERIOR_AMBIENT), "I-01 retains its own original ambient-light contract")
	director.finish()
	director.finish()
	_check(gameplay.current and gameplay.global_transform.is_equal_approx(original_camera) and is_equal_approx(gameplay.fov, 54.0), "Finish returns the untouched gameplay camera")
	_check(director.camera.environment == previous_camera_environment, "Finish restores the exact former camera Environment reference")
	_check(sun.light_color.is_equal_approx(original_color) and is_equal_approx(sun.light_energy, 1.4) and is_equal_approx(sun.shadow_opacity, 0.68) and sun.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY, "Repeated finish restores every changed sun property")
	_check(is_equal_approx(environment.ambient_light_energy, 0.83) and environment.sky == sky and not environment.fog_enabled, "Finish restores the shared environment while retaining its original resources")
	_check(not director.active and not director._rig.visible and not stage.visible and is_zero_approx(rain.speed_scale), "Finished film leaves no active historical stage or interior light rig")
	_check(director.play("legions_rain", 3.0, false, 0.0), "A later replay can start from the restored scene")
	_check(is_equal_approx(stage._legion_clock, 0.0), "A separate film replay starts its actual stage clock at zero")
	director.free()
	_check(gameplay.current and sun.light_color.is_equal_approx(original_color) and is_equal_approx(sun.light_energy, 1.4) and sun.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY and is_equal_approx(environment.ambient_light_energy, 0.83), "Removing an active director restores live camera and light ownership")
	world.free()
	await process_frame
	var report := {"checks": checks, "failures": failures, "measurements": measurements, "visual_quality_approved": false, "android_device_test": false}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			var file := FileAccess.open(arg.trim_prefix("--output="), FileAccess.WRITE)
			if file == null:
				_check(false, "Cannot write the native weather measurement JSON")
				report["checks"] = checks
				report["failures"] = failures
			else:
				file.store_string(JSON.stringify(report, "\t") + "\n")
	print("I00_WEATHER_RESULT ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
