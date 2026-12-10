extends SceneTree
## Tests the catalog bridge on today's resident figures. The frontier GLBs this
## test was written for are no longer any resident's figure (11d927aaf,
## 02.12.2026: a named adult is shown only as their own Meshy figure,
## OWNER_STORY/AdultCast; an adult or a child without a figure of their own is
## absent, village_population.gd set_withhold_unseen). Every check is kept and
## now asks the same question of those figures. The recovered full morph test
## remains a separate gate for future model exports.
const Person := preload("res://scripts/visuals/village_person.gd")
const Registry := preload("res://scripts/visuals/meshy_character_registry.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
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

## The garment the actor is seen in. On today's named figures (the owner's
## Meshy originals) clothing and skin are one textured surface of the figure's
## own skinned body; the retired frontier body had a separate HeroTunic.
func _garment_mesh(actor: Person) -> MeshInstance3D:
	if not is_instance_valid(actor.body):
		return null
	for mesh: MeshInstance3D in actor.body.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin != null and mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
			return mesh
	return null

func _cloth(actor: Person) -> StandardMaterial3D:
	var garment := _garment_mesh(actor)
	return garment.get_active_material(0) as StandardMaterial3D if garment else null

## The figure AdultCast admits for this named resident at this detail level.
func _own_figure(id: String, level: int) -> String:
	return Registry.tier_path(str(Registry.OWNER_STORY.get(id, "")), level) if AdultCast.complete(id) else ""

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
		# Formerly one shared frontier body with a per-name dye; today each named
		# resident wears their own figure, so the distinct clothing is that
		# figure's own garment texture (the shared albedo colour is white).
		_check(a != null and b != null and a != b and a.albedo_texture != null and b.albedo_texture != null and a.albedo_texture != b.albedo_texture
			and first.active_model_path == _own_figure("livia", level) and second.active_model_path == _own_figure("cassia", level),
			"each named resident wears their own figure's distinct clothing at LOD %d" % level)
		if a and b:
			var source := _garment_mesh(first).mesh.surface_get_material(0) as StandardMaterial3D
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
	# Today's appearance of an unregistered adult: no catalog look and no figure
	# (the frontier fallback is retired; nobody stands in for him).
	var generic := _spawn("unregistered_test_resident", "civilian_man", 30)
	_check(generic.body == null and generic.active_model_path.is_empty() and generic.look.is_empty(), "unregistered actor retains existing appearance (no look, no borrowed figure)")
	# A named child is shown exactly like an unnamed child of the same kind:
	# the adult catalog adds neither its look nor the adult's figure.
	var child := _spawn("livia", "civilian_woman", 12)
	var unnamed_child := _spawn("unregistered_test_child", "civilian_woman", 12)
	_check(child.look.is_empty() and not child.active_model_path.contains("frontier_") and not AdultCast.accepts("livia", child.active_model_path)
		and child.active_model_path == unnamed_child.active_model_path and is_instance_valid(child.body) == is_instance_valid(unnamed_child.body),
		"adult catalog never replaces a child")
	# The roster's anatomy (a man) decides what is shown, not the catalog entry
	# of the same name (a woman): he is shown exactly like an unnamed man of his
	# roster kind, which today means absent (no own figure, no stand-in body).
	var mismatched := _spawn("livia", "civilian_man", 41)
	_check(mismatched.look.is_empty() and not AdultCast.accepts("livia", mismatched.active_model_path)
		and mismatched.active_model_path == generic.active_model_path and is_instance_valid(mismatched.body) == is_instance_valid(generic.body),
		"catalog cannot overwrite roster anatomy")
	first.configure("player", "italia", 25)
	_check(first.look.is_empty() and first.resident_id.is_empty(), "player identity stays separate from residents")
	for actor: Person in [first, second, generic, child, unnamed_child, mismatched]:
		actor.free()
	print("RESIDENT_CATALOG_BRIDGE_PASS" if failures == 0 else "RESIDENT_CATALOG_BRIDGE_FAIL", " ", checks, " checks, ", failures, " failed")
	quit(0 if failures == 0 else 1)
