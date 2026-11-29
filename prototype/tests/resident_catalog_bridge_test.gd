extends SceneTree
## Tests the catalog bridge on installed frontier GLBs; the recovered full
## morph test remains a separate gate for future model exports.
const Person := preload("res://scripts/visuals/village_person.gd")
const Identity := preload("res://scripts/visuals/resident_identity.gd")
const Faces := preload("res://scripts/visuals/roman_faces.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _spawn(id: String, kind: String, years: int) -> Person:
	var actor := Person.new()
	root.add_child(actor)
	actor.set_process(false)
	actor.configure_resident("italia", years, kind, 3, null, "vil:" + id)
	return actor

func _cloth(actor: Person) -> StandardMaterial3D:
	var tunic := actor.body.find_child("HeroTunic", true, false) as MeshInstance3D if actor.body else null
	return tunic.get_active_material(0) as StandardMaterial3D if tunic and tunic.mesh and tunic.mesh.get_surface_count() > 0 else null

func _test_skin_surfaces() -> void:
	var model := Node3D.new()
	root.add_child(model)
	var body := MeshInstance3D.new()
	body.name = "HeroBody"
	var mesh := ArrayMesh.new()
	var sources: Array[StandardMaterial3D] = []
	for label: String in ["FrontierSkin", "FrontierCloth", "FrontierSkin"]:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := StandardMaterial3D.new()
		material.resource_name = label
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
		sources.append(material)
	body.mesh = mesh
	model.add_child(body)
	var cloth := sources[1].duplicate() as StandardMaterial3D
	cloth.albedo_color = Color(0.25, 0.42, 0.63)
	body.set_surface_override_material(1, cloth)
	var look := Identity.look("cassia", "civilian_woman", 0, 35)
	Faces.apply(model, 1, look)
	_check(body.material_override == null, "Legacy skin never replaces the complete body material set")
	_check(body.get_active_material(0) != sources[0] and body.get_active_material(2) != sources[2], "Every named skin surface receives the identity tint")
	_check(body.get_active_material(1) == cloth and cloth.albedo_color == Color(0.25, 0.42, 0.63), "Existing clothing surface and dye survive skin adaptation")
	_check(sources[0].albedo_color == Color.WHITE and sources[2].albedo_color == Color.WHITE, "Original shared skin materials stay immutable")
	# Production lifetime: the shared source still owns its variants when
	# the mesh instance disappears, and the engine must report no errors.
	for surface_index: int in [0,2]:
		var finish := body.get_active_material(surface_index)
		_check(sources[surface_index].get_meta("legio_surface_finish_" + str(finish.get_instance_id()).replace("-", "n")) == finish, "Multi-surface skin is retained by its authored material")
	model.free()
	# Single-surface bodies keep the existing whole-node override contract.
	var single := Node3D.new()
	root.add_child(single)
	var single_body := MeshInstance3D.new()
	single_body.name = "HeroBody"
	var single_mesh := ArrayMesh.new()
	single_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	single_mesh.surface_set_material(0,sources[0])
	single_body.mesh = single_mesh
	single.add_child(single_body)
	Faces.apply(single,1,look)
	_check(single_body.material_override != null and single_body.get_active_material(0) == single_body.material_override,"Single-surface imported skin uses the original material lifetime contract")
	single.free()

func _run() -> void:
	_test_skin_surfaces()
	var first := _spawn("livia", "civilian_woman", 41)
	var second := _spawn("cassia", "civilian_woman", 35)
	var expected_a := Identity.look("livia", "civilian_woman", 3, 41)
	var expected_b := Identity.look("cassia", "civilian_woman", 3, 35)
	_check(first.resident_id == "livia" and first.identity == "resident_livia", "prefixed live resident UID resolves original catalog")
	_check(second.resident_id == "cassia" and second.identity == "resident_cassia", "a second named UID has its own identity")
	_check(first.look == expected_a and second.look == expected_b, "live actors use exact authored identity data")
	for level in 4:
		first._reload(level)
		second._reload(level)
		_check(first.body != null and second.body != null and first.detail == level and second.detail == level, "both actors retain actual LOD %d" % level)
		var a := _cloth(first)
		var b := _cloth(second)
		_check(a != null and b != null and a != b and a.albedo_color != b.albedo_color, "same base model displays distinct named clothing at LOD %d" % level)
		if a and b:
			var tunic := first.body.find_child("HeroTunic", true, false) as MeshInstance3D
			var source := tunic.mesh.surface_get_material(0) as StandardMaterial3D
			_check(source != null and source.albedo_color == Color.WHITE, "shared original material is not mutated")
		_check(first.identity == "resident_livia" and first.look == expected_a, "identity persists across LOD swaps")
		if level < 2:
			var hair := second.body.find_child("HeroHair", true, false) as MeshInstance3D
			if hair != null:
				var slot := hair.find_blend_shape_by_name("CastHair")
				if slot >= 0 and not expected_b.hair.keys.has("HAIR_Volume"):
					_check(is_zero_approx(hair.get_blend_shape_value(slot)), "Named Cassia retains the authored legacy hair shape without a random displacement")
	first.configure_resident("italia", 41, "civilian_woman", 8, null, "vil:livia")
	_check(first.look == expected_a and first.identity == "resident_livia", "population order does not change named identity")
	var generic := _spawn("unregistered_test_resident", "civilian_man", 30)
	_check(generic.body != null and generic.look.is_empty(), "unregistered actor retains existing appearance")
	var child := _spawn("livia", "civilian_woman", 12)
	_check(child.body != null and child.look.is_empty() and not child.active_model_path.contains("frontier_"), "adult catalog never replaces a child")
	var mismatched := _spawn("livia", "civilian_man", 41)
	_check(mismatched.look.is_empty() and mismatched.active_model_path.contains("frontier_civilian_man_"), "catalog cannot overwrite roster anatomy")
	first.configure("player", "italia", 25)
	_check(first.look.is_empty() and first.resident_id.is_empty(), "player identity stays separate from residents")
	for actor: Person in [first, second, generic, child, mismatched]:
		actor.free()
	print("RESIDENT_CATALOG_BRIDGE_PASS" if failures == 0 else "RESIDENT_CATALOG_BRIDGE_FAIL", " ", checks, " checks, ", failures, " failed")
	quit(0 if failures == 0 else 1)
