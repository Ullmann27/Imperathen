"""Actual Blender tests; run with --python-exit-code 1 in a fresh process."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest

import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent))
import cleanup_imperial_asset as cleanup


def material() -> bpy.types.Material:
    value=bpy.data.materials.new("Fixture_PBR")
    value.use_nodes=True
    image=bpy.data.images.new("Fixture_Albedo",width=8,height=8)
    image.generated_color=(0.48,0.29,0.13,1.0)
    image.pack()
    texture=value.node_tree.nodes.new("ShaderNodeTexImage")
    texture.image=image
    value.node_tree.links.new(texture.outputs["Color"],value.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    return value


def cube(name: str="Fixture_Box", location: tuple[float,float,float]=(2.0,3.0,1.0)) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0,location=location)
    obj=bpy.context.object
    obj.name=name
    obj.data.materials.append(material())
    return obj


def marker(parent: bpy.types.Object,name: str="SOCKET_RIGHT_HAND") -> bpy.types.Object:
    obj=bpy.data.objects.new(name,None)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent=parent
    obj.location=(0.1,-0.1,0.2)
    bpy.context.view_layer.update()
    return obj


def spec(objects: list[str],**values: object) -> dict:
    return cleanup.validate_spec({"asset_id":"fixture_asset","kind":"prop","objects":objects,**values})


def glb_document(path: Path) -> dict:
    raw=path.read_bytes()
    length,kind=struct.unpack_from("<II",raw,12)
    assert kind==0x4E4F534A
    return json.loads(raw[20:20+length])


def weighted_cube(weights: tuple[float, ...]) -> tuple[bpy.types.Object, bpy.types.Object]:
    body=cube("WeightedBody",(0,0,1))
    armature=bpy.data.armatures.new("WeightRig")
    rig=bpy.data.objects.new("WeightRig",armature)
    bpy.context.scene.collection.objects.link(rig)
    cleanup.make_active(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for index in range(len(weights)):
        bone=armature.edit_bones.new("Bone_"+str(index))
        bone.head=(0,0,index*.1)
        bone.tail=(0,0,index*.1+.1)
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone,weight in zip(armature.bones,weights):
        group=body.vertex_groups.new(name=bone.name)
        group.add(list(range(len(body.data.vertices))),weight,"REPLACE")
    modifier=body.modifiers.new("Skin","ARMATURE")
    modifier.object=rig
    body.parent=rig
    bpy.context.view_layer.update()
    return body,rig


def raw_skin_export(path: Path, objects: list[bpy.types.Object], *, all_influences: bool | None = None) -> tuple[dict, bytes]:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    options={"filepath":str(path),"export_format":"GLB","use_selection":True,
             "export_skins":True,"export_animations":False}
    if all_influences is not None:
        options["export_all_influences"]=all_influences
    bpy.ops.export_scene.gltf(**options)
    return cleanup._parse_glb(path)


def first_glb_weights(document: dict, binary: bytes) -> tuple[float,...]:
    attributes=document["meshes"][0]["primitives"][0]["attributes"]
    accessor=document["accessors"][attributes["WEIGHTS_0"]]
    view=document["bufferViews"][accessor["bufferView"]]
    assert accessor["componentType"]==5126 and accessor["type"]=="VEC4"
    offset=view.get("byteOffset",0)+accessor.get("byteOffset",0)
    return struct.unpack_from("<4f",binary,offset)


class CleanupTests(unittest.TestCase):
    def setUp(self) -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.unit_settings.system="METRIC"
        bpy.context.scene.unit_settings.scale_length=1.0

    def test_ground_pivot_does_not_move_geometry_or_marker(self) -> None:
        obj=cube()
        obj.rotation_euler=(0.2,-0.1,0.4)
        obj.scale=(1.2,0.8,0.7)
        grip=marker(obj)
        objects=[obj,grip]
        points=cleanup.world_points(obj)
        matrix=grip.matrix_world.copy()
        result=cleanup.set_asset_pivot(objects,spec([obj.name]))
        self.assertLess(result["geometry_error_m"],1.0e-5)
        self.assertLess(max((a-b).length for a,b in zip(points,cleanup.world_points(obj))),1.0e-5)
        self.assertLess(max(abs(matrix[i][j]-grip.matrix_world[i][j]) for i in range(4) for j in range(4)),1.0e-5)
        lower,_=cleanup.bounds(objects)
        self.assertAlmostEqual(bpy.data.objects[result["root"]].location.z,lower.z,places=5)

    def test_localization_is_an_explicit_whole_asset_translation(self) -> None:
        obj=cube()
        grip=marker(obj)
        objects=[obj,grip]
        before=cleanup.world_points(obj)
        result=cleanup.set_asset_pivot(objects,spec([obj.name],localize=True))
        delta=Vector(result["localization"])
        self.assertLess(max((a+delta-b).length for a,b in zip(before,cleanup.world_points(obj))),1.0e-5)
        self.assertLess(bpy.data.objects[result["root"]].location.length,1.0e-6)

    def test_authored_grip_and_secondary_marker_required(self) -> None:
        obj=cube()
        grip=marker(obj)
        secondary=marker(obj,"Secondary_Grip")
        secondary.location.z+=0.3
        bpy.context.view_layer.update()
        settings=spec([obj.name],kind="weapon",pivot="grip",grip_marker=grip.name,
                      two_handed=True,secondary_grip_marker=secondary.name)
        objects=[obj,grip,secondary]
        cleanup.set_asset_pivot(objects,settings)
        self.assertEqual(set(cleanup.enforce_markers(objects,settings)),{grip.name,secondary.name})
        bpy.data.objects.remove(secondary,do_unlink=True)
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.enforce_markers([obj,grip],settings)

    def test_loose_vertices_and_small_islands_are_preserved_by_default(self) -> None:
        mesh=bpy.data.meshes.new("Fittings")
        mesh.from_pydata([(0,0,0),(1,0,0),(0,1,0),(2,0,0),(2.001,0,0),(2,0.001,0),(9,9,9)],[],[(0,1,2),(3,4,5)])
        obj=bpy.data.objects.new("SmallFittings",mesh)
        bpy.context.scene.collection.objects.link(obj)
        report=cleanup.mesh_audit(obj)
        self.assertEqual(report["topology"]["loose_vertices"],1)
        self.assertEqual(len(report["topology"]["islands"]),3)
        cleanup.clean_mesh(obj,cleanup.validate_policy({}))
        self.assertEqual(len(obj.data.vertices),7)
        self.assertEqual(len(obj.data.polygons),2)
        cleanup.clean_mesh(obj,cleanup.validate_policy({"remove_loose_vertices":True}))
        self.assertEqual(len(obj.data.vertices),6)
        self.assertEqual(len(obj.data.polygons),2)

    def test_duplicate_merge_uses_world_metre_tolerance(self) -> None:
        mesh=bpy.data.meshes.new("DuplicateBoundary")
        mesh.from_pydata([(0,0,0),(1,0,0),(0,1,0),(0.0000005,0,0),(0,-1,0)],[],[(0,1,2),(3,4,1)])
        obj=bpy.data.objects.new("DuplicateBoundary",mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.scale=(20,1,1)
        bpy.context.view_layer.update()
        cleanup.clean_mesh(obj,cleanup.validate_policy({"merge_distance_m":0.000001}))
        self.assertEqual(len(obj.data.vertices),5)
        cleanup.clean_mesh(obj,cleanup.validate_policy({"merge_distance_m":0.0001}))
        self.assertEqual(len(obj.data.vertices),4)

    def test_degenerate_faces_removed_only_when_explicit(self) -> None:
        mesh=bpy.data.meshes.new("Degenerate")
        mesh.from_pydata([(0,0,0),(1,0,0),(2,0,0),(0,1,0)],[],[(0,1,2),(0,1,3)])
        obj=bpy.data.objects.new("Degenerate",mesh)
        bpy.context.scene.collection.objects.link(obj)
        cleanup.clean_mesh(obj,cleanup.validate_policy({}))
        self.assertEqual(len(obj.data.polygons),2)
        cleanup.clean_mesh(obj,cleanup.validate_policy({"remove_degenerate_faces":True}))
        self.assertEqual(len(obj.data.polygons),1)

    def test_static_transform_bake_preserves_world_and_child(self) -> None:
        obj=cube()
        obj.rotation_euler=(0.25,0.4,-0.2)
        obj.scale=(-1.1,0.7,1.3)
        child=marker(obj)
        before=child.matrix_world.copy()
        error=cleanup.apply_static_transform(obj)
        self.assertLess(error,1.0e-5)
        self.assertLess(max(abs(before[i][j]-child.matrix_world[i][j]) for i in range(4) for j in range(4)),1.0e-5)
        self.assertAlmostEqual(obj.matrix_world.determinant(),1.0,places=5)

    def test_morph_and_vertex_weights_survive_and_prohibit_topology(self) -> None:
        obj=cube()
        obj.shape_key_add(name="Basis")
        smile=obj.shape_key_add(name="MouthSmileLeft")
        smile.data[0].co.z+=0.04
        group=obj.vertex_groups.new(name="Head")
        group.add([0,1,2],0.75,"REPLACE")
        before=[tuple(v.co) for v in smile.data]
        report=cleanup.clean_mesh(obj,cleanup.validate_policy({}))
        self.assertTrue(report["protected"])
        self.assertEqual(before,[tuple(v.co) for v in smile.data])
        self.assertAlmostEqual(obj.vertex_groups["Head"].weight(0),0.75)
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.clean_mesh(obj,cleanup.validate_policy({"merge_distance_m":0.00001}))
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.create_lod([obj],{"level":"lod1","meshes":{obj.name:{"ratio":0.5,"max_surface_error_m":0.1}}})

    def test_lod_rejects_surface_loss_above_explicit_tolerance(self) -> None:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,radius=1)
        obj=bpy.context.object
        obj.name="Sphere"
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.create_lod([obj],{"level":"lod1","meshes":{"Sphere":{"ratio":0.05,"max_surface_error_m":0.000001}}})

    def test_missing_selectors_and_invalid_character_policy_fail(self) -> None:
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.selected_family(spec(["NotPresent"]))
        with self.assertRaises(cleanup.AssetPreparationError):
            spec(["Shape"],kind="character",pivot="ground")
        with self.assertRaises(cleanup.AssetPreparationError):
            spec(["Shape"],policy={"invented_setting":True})

    def test_implicit_mesh_ancestor_cannot_leak_private_body(self) -> None:
        body=cube("PRIVATE_BODY")
        weapon=cube("PUBLIC_WEAPON")
        weapon.parent=body
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.selected_family(spec(["PUBLIC_WEAPON"]))
        family=cleanup.selected_family(spec(["PRIVATE_BODY","PUBLIC_WEAPON"]))
        self.assertEqual({obj.name for obj in family},{"PRIVATE_BODY","PUBLIC_WEAPON"})

    def test_material_object_pointer_cannot_leak_unselected_geometry(self) -> None:
        visible=cube("PublicProp")
        hidden=cube("PrivateReference")
        coord=visible.data.materials[0].node_tree.nodes.new("ShaderNodeTexCoord")
        coord.object=hidden
        with tempfile.TemporaryDirectory(prefix="imperathen-private-pointer-") as temp:
            output=Path(temp)/"copy.blend"
            with self.assertRaises(cleanup.AssetPreparationError):
                cleanup.isolated_copy([visible],output,"public_prop")
            self.assertFalse(output.exists())

    def test_custom_property_pointer_cannot_leak_unselected_geometry(self) -> None:
        visible=cube("PublicProp")
        hidden=cube("PrivateReference")
        visible["authored_reference"]=hidden
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.assert_dependency_isolation([visible])

    def test_instanced_collection_cannot_leak_unselected_geometry(self) -> None:
        hidden=cube("PrivateReference")
        collection=bpy.data.collections.new("PrivateCollection")
        collection.objects.link(hidden)
        instance=bpy.data.objects.new("PublicEmpty",None)
        bpy.context.scene.collection.objects.link(instance)
        instance.instance_type="COLLECTION"
        instance.instance_collection=collection
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.assert_dependency_isolation([instance])

    def test_unique_uv_overlap_reuses_shared_baker_gate(self) -> None:
        obj=cube()
        self.assertTrue(cleanup.unique_uv_audit(obj.data)["ok"])
        for face in obj.data.polygons:
            for index,coordinate in zip(face.loop_indices,((0,0),(1,0),(1,1),(0,1))):
                obj.data.uv_layers.active.data[index].uv=coordinate
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.unique_uv_audit(obj.data)

    def test_packed_fileless_image_is_not_destructively_repacked(self) -> None:
        obj=cube()
        image=obj.data.materials[0].node_tree.nodes.get("Image Texture").image
        with tempfile.TemporaryDirectory(prefix="imperathen-packed-") as temp:
            image.filepath_raw=str(Path(temp)/"source.png")
            image.save()
            image.pack()
            image.filepath_raw=""
            self.assertTrue(bool(image.packed_file))
            before=bytes(image.packed_file.data)
            cleanup.verify_materials([obj])
            self.assertEqual(before,bytes(image.packed_file.data))

    def test_authored_custom_normals_keep_the_baked_tangent_basis(self) -> None:
        obj=cube()
        obj.data.normals_split_custom_set_from_vertices([(0.0,0.0,1.0)]*len(obj.data.vertices))
        before=[tuple(normal.vector) for normal in obj.data.corner_normals]
        report=cleanup.clean_mesh(obj,cleanup.validate_policy({}))
        self.assertTrue(report["custom_normals_preserved"])
        self.assertEqual(before,[tuple(normal.vector) for normal in obj.data.corner_normals])
        with self.assertRaises(cleanup.AssetPreparationError):
            cleanup.clean_mesh(obj,cleanup.validate_policy({"merge_distance_m":0.00001}))

    def test_real_glb_preserves_skin_morphs_and_named_animation(self) -> None:
        obj=cube("Body",(0,0,1))
        obj.shape_key_add(name="Basis")
        obj.shape_key_add(name="JawOpen").data[0].co.z+=0.03
        bpy.ops.object.armature_add(location=(0,0,0))
        rig=bpy.context.object
        rig.name="AuthoredRig"
        group=obj.vertex_groups.new(name=rig.data.bones[0].name)
        group.add(list(range(len(obj.data.vertices))),1.0,"REPLACE")
        modifier=obj.modifiers.new("Skin","ARMATURE")
        modifier.object=rig
        obj.parent=rig
        bone=rig.pose.bones[0]
        bone.rotation_mode="XYZ"
        bone.rotation_euler.z=0.0
        bone.keyframe_insert("rotation_euler",frame=1)
        bone.rotation_euler.z=0.15
        bone.keyframe_insert("rotation_euler",frame=12)
        rig.animation_data.action.name="idle_AuthoredRig"
        track=rig.animation_data.nla_tracks.new()
        track.name="idle"
        track.strips.new("idle_AuthoredRig",1,rig.animation_data.action)
        bpy.context.scene.frame_start=1
        bpy.context.scene.frame_end=12
        bpy.context.scene.frame_set(1)
        with tempfile.TemporaryDirectory(prefix="imperathen-cleanup-export-") as temp:
            selected=cleanup.selected_family(spec(["AuthoredRig"],kind="character"))
            contract=cleanup.animation_clip_contract(selected,cleanup.associated_actions(selected))
            self.assertEqual(contract,{"idle_AuthoredRig":"idle"})
            report=cleanup.export_asset(selected,Path(temp)/"actor.glb",True,["idle"])
            self.assertEqual(report["skins"],1)
            self.assertIn("idle",report["exported_actions"])
            doc=glb_document(Path(temp)/"actor.glb")
            names=[name for mesh in doc["meshes"] for name in mesh.get("extras",{}).get("targetNames",[])]
            self.assertIn("JawOpen",names)
            cleanup.load_source(Path(temp)/"actor.glb")
            imported=cleanup.selected_family(spec(["AuthoredRig"],kind="character"))
            cleanup.assert_dependency_isolation(imported,cleanup.associated_actions(imported))
            self.assertEqual(set(bpy.data.objects),set(imported))
            self.assertTrue(all(bone.custom_shape is None for bone in bpy.data.objects["AuthoredRig"].pose.bones))

    def test_actual_five_weight_truncation_is_reproduced_and_blocked(self) -> None:
        body,rig=weighted_cube((.2,.2,.2,.2,.2))
        before=[entry.weight for entry in body.data.vertices[0].groups]
        with tempfile.TemporaryDirectory(prefix="imperathen-five-weights-") as temp:
            root=Path(temp)
            document,binary=raw_skin_export(root/"unprotected.glb",[body,rig])
            self.assertEqual(first_glb_weights(document,binary),(.25,.25,.25,.25))
            self.assertNotIn("WEIGHTS_1",document["meshes"][0]["primitives"][0]["attributes"])
            audit=cleanup.skin_weight_audit(body)
            self.assertEqual(audit["positive_deform_influences_max"],5)
            self.assertTrue(audit["all_group_weights_finite_nonnegative"])
            with self.assertRaisesRegex(cleanup.AssetPreparationError,"exceed.*4-weight"):
                cleanup.export_asset([body,rig],root/"protected.glb",True)
            self.assertFalse((root/"protected.glb").exists())
            self.assertEqual(before,[entry.weight for entry in body.data.vertices[0].groups])

    def test_actual_small_weight_loss_even_with_all_influences_is_blocked(self) -> None:
        body,rig=weighted_cube((.99995,.00005))
        before=[entry.weight for entry in body.data.vertices[0].groups]
        with tempfile.TemporaryDirectory(prefix="imperathen-small-weight-") as temp:
            root=Path(temp)
            document,binary=raw_skin_export(root/"unprotected.glb",[body,rig],all_influences=True)
            self.assertEqual(first_glb_weights(document,binary),(1.0,0.0,0.0,0.0))
            audit=cleanup.skin_weight_audit(body)
            self.assertEqual(audit["positive_deform_influences_max"],2)
            self.assertEqual(audit["positive_weights_at_or_below_exporter_threshold"],len(body.data.vertices))
            with self.assertRaisesRegex(cleanup.AssetPreparationError,"would be discarded"):
                cleanup.export_asset([body,rig],root/"protected.glb",True)
            self.assertFalse((root/"protected.glb").exists())
            self.assertEqual(before,[entry.weight for entry in body.data.vertices[0].groups])

    def test_four_weights_preserved_and_nonbone_groups_do_not_count(self) -> None:
        body,rig=weighted_cube((.1,.2,.3,.4))
        for index in range(6):
            group=body.vertex_groups.new(name="NON_BONE_MASK_"+str(index))
            group.add(list(range(len(body.data.vertices))),.8,"REPLACE")
        audit=cleanup.skin_weight_audit(body)
        self.assertTrue(audit["ok"])
        self.assertEqual(audit["positive_deform_influences_max"],4)
        with tempfile.TemporaryDirectory(prefix="imperathen-four-weights-") as temp:
            path=Path(temp)/"accepted.glb"
            report=cleanup.export_asset([body,rig],path,True)
            document,binary=cleanup._parse_glb(path)
            for actual,expected in zip(first_glb_weights(document,binary),(.4,.3,.2,.1)):
                self.assertAlmostEqual(actual,expected,places=6)
            self.assertEqual(report["glb_skin_weights"][0]["positive_deform_influences_max"],4)

    def test_nonfinite_blender_weight_is_rejected_without_mutation(self) -> None:
        body,rig=weighted_cube((1.0,))
        body.data.vertices[0].groups[0].weight=float("nan")
        audit=cleanup.skin_weight_audit(body)
        self.assertFalse(audit["all_group_weights_finite_nonnegative"])
        self.assertEqual(audit["invalid_weight_count"],1)
        with tempfile.TemporaryDirectory(prefix="imperathen-invalid-weight-") as temp:
            path=Path(temp)/"invalid.glb"
            with self.assertRaisesRegex(cleanup.AssetPreparationError,"nonfinite"):
                cleanup.export_asset([body,rig],path,True)
            self.assertFalse(path.exists())
        self.assertNotEqual(body.data.vertices[0].groups[0].weight,body.data.vertices[0].groups[0].weight)

    def test_raw_negative_glb_weight_is_rejected_before_blender_import(self) -> None:
        body,rig=weighted_cube((.5,.5))
        with tempfile.TemporaryDirectory(prefix="imperathen-negative-glb-") as temp:
            path=Path(temp)/"negative.glb"
            document,binary=raw_skin_export(path,[body,rig])
            attributes=document["meshes"][0]["primitives"][0]["attributes"]
            accessor=document["accessors"][attributes["WEIGHTS_0"]]
            view=document["bufferViews"][accessor["bufferView"]]
            raw=bytearray(path.read_bytes())
            cursor=12
            while cursor<len(raw):
                length,kind=struct.unpack_from("<II",raw,cursor)
                if kind==0x004E4942:
                    offset=cursor+8+view.get("byteOffset",0)+accessor.get("byteOffset",0)
                    struct.pack_into("<f",raw,offset,-.1)
                    break
                cursor+=8+length
            else:
                self.fail("Actual export has no BIN chunk")
            path.write_bytes(raw)
            with self.assertRaisesRegex(cleanup.AssetPreparationError,"negative skin weight"):
                cleanup.load_source(path)

    def test_lod_keeps_mesh_surface_within_measured_limit(self) -> None:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,radius=1)
        obj=bpy.context.object
        obj.name="Sphere"
        result=cleanup.create_lod([obj],{"level":"lod1","meshes":{"Sphere":{"ratio":0.5,"max_surface_error_m":0.05}}})
        self.assertLess(result[0]["triangles"],result[0]["source_triangles"])
        self.assertLessEqual(result[0]["vertex_surface_error_m"],0.05)

    def test_full_job_preserves_original_and_exports_only_selected_asset(self) -> None:
        with tempfile.TemporaryDirectory(prefix="imperathen-cleanup-test-") as temp:
            root=Path(temp)
            obj=cube()
            grip=marker(obj)
            cube("UNRELATED_PRIVATE_SOURCE",(50,50,50))
            source=root/"original.blend"
            bpy.ops.wm.save_as_mainfile(filepath=str(source))
            original_hash=cleanup.digest(source)
            manifest=root/"job.json"
            manifest.write_text(json.dumps({"schema_version":1,"source":source.name,"provenance":"Synthetic local test geometry",
                "license":"Project test fixture","distribution":"private","assets":[{"asset_id":"fixture_asset","kind":"weapon",
                "objects":["Fixture_Box"],"pivot":"grip","grip_marker":"SOCKET_RIGHT_HAND","required_markers":["SOCKET_RIGHT_HAND"]}]}))
            destination=root/"output"
            report=cleanup.run_job(manifest,destination)
            self.assertTrue(report["source_unchanged"])
            self.assertEqual(original_hash,cleanup.digest(source))
            glb=destination/"fixture_asset"/"fixture_asset.glb"
            self.assertEqual(destination/report["assets"][0]["glb"],glb)
            self.assertTrue((destination/report["assets"][0]["report"]).is_file())
            doc=glb_document(glb)
            names=[node.get("name") for node in doc["nodes"]]
            self.assertIn("SOCKET_RIGHT_HAND",names)
            self.assertIn("Fixture_Box",names)
            self.assertNotIn("UNRELATED_PRIVATE_SOURCE",names)
            inspection=cleanup.inspect_glb(glb)
            self.assertTrue(inspection["self_contained"])
            self.assertEqual(inspection["primitives"],inspection["primitives_with_tangents"])
            self.assertTrue(all(image["embedded"] for image in inspection["images"]))
            previous=cleanup.digest(glb)
            with self.assertRaises(FileExistsError):
                cleanup.run_job(manifest,destination)
            self.assertEqual(previous,cleanup.digest(glb))

    def test_isolated_copy_preserves_rig_rest_weights_and_shapes(self) -> None:
        obj=cube("Body",(0,0,1))
        obj.shape_key_add(name="Basis")
        obj.shape_key_add(name="JawOpen").data[0].co.y+=0.03
        bpy.ops.object.armature_add(location=(0,0,0))
        rig=bpy.context.object
        rig.name="AuthoredRig"
        group=obj.vertex_groups.new(name=rig.data.bones[0].name)
        group.add(list(range(len(obj.data.vertices))),1.0,"REPLACE")
        modifier=obj.modifiers.new("Skin","ARMATURE")
        modifier.object=rig
        obj.parent=rig
        expected=cleanup.matrix_values(rig.data.bones[0].matrix_local)
        points=[tuple(v.co) for v in obj.data.shape_keys.key_blocks["JawOpen"].data]
        with tempfile.TemporaryDirectory(prefix="imperathen-cleanup-rig-") as temp:
            selected=cleanup.selected_family(spec(["Body"],kind="character"))
            copies=cleanup.isolated_copy(selected,Path(temp)/"copy.blend","fixture_asset")
            body=next(o for o in copies if o.name=="Body")
            armature=next(o for o in copies if o.name=="AuthoredRig")
            self.assertEqual(expected,cleanup.matrix_values(armature.data.bones[0].matrix_local))
            self.assertEqual(points,[tuple(v.co) for v in body.data.shape_keys.key_blocks["JawOpen"].data])
            self.assertIs(body.modifiers["Skin"].object,armature)
            self.assertAlmostEqual(body.vertex_groups[0].weight(0),1.0)


if __name__=="__main__":
    suite=unittest.defaultTestLoader.loadTestsFromTestCase(CleanupTests)
    outcome=unittest.TextTestRunner(verbosity=2).run(suite)
    print("IMPERATHEN_CLEANUP_TEST_RESULT "+json.dumps({"blender":bpy.app.version_string,
          "tests":outcome.testsRun,"failures":len(outcome.failures),"errors":len(outcome.errors),"success":outcome.wasSuccessful()}))
    if not outcome.wasSuccessful():
        raise RuntimeError("Cleanup Blender regression failed")
