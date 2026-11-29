extends RefCounted
## Fixture adapter for the opt-in opaque prop candidate. Preserve each actual
## imported material's culling; never use double-sided rendering to repair mesh
## orientation. The geometry gate runs independently before this adapter.
const BACK_MODE: String = "render_mode diffuse_burley, specular_schlick_ggx, cull_back;"
const DOUBLE_MODE: String = "render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;"

static func shader_variant(base: Shader, imported: StandardMaterial3D) -> Dictionary:
	if base == null or imported == null:
		return {"passed": false, "error": "Actual shader and imported material are required"}
	if imported.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return {"passed": false, "error": "Opaque prop candidate cannot preserve a transparent material"}
	if imported.cull_mode not in [BaseMaterial3D.CULL_BACK, BaseMaterial3D.CULL_DISABLED]:
		return {"passed": false, "error": "Unsupported imported cull mode"}
	if base.code.count(BACK_MODE) != 1:
		return {"passed": false, "error": "Candidate render-mode contract changed; review required"}
	var result: Shader = base
	if imported.cull_mode == BaseMaterial3D.CULL_DISABLED:
		result = Shader.new()
		result.code = base.code.replace(BACK_MODE, DOUBLE_MODE)
	# The exact 4.7.2 GLES3 material compiler sets DO_SIDE_CHECK for cull_disabled;
	# scene.glsl flips the back-facing normal before the fragment shader. Adding
	# a second manual FRONT_FACING flip here would undo the engine's correction.
	return {"passed": true, "shader": result, "receipt": {
		"variant": "versioned_cull_back" if imported.cull_mode == BaseMaterial3D.CULL_BACK else "derived_cull_disabled",
		"base_resource": base.resource_path,
		"imported_cull_mode": imported.cull_mode,
		"candidate_cull_mode": imported.cull_mode,
		"opaque": true, "base_code_sha256": base.code.sha256_text(),
		"variant_code_sha256": result.code.sha256_text(),
		"only_render_mode_changed": result.code.replace(DOUBLE_MODE, BACK_MODE) == base.code,
		"normal_handling": "Godot Compatibility DO_SIDE_CHECK; no duplicate manual flip"}}
