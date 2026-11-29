#!/usr/bin/env python3
"""Independent checks against actual Fabrica01 binary outputs (standard Python)."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
import sys
import unittest

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent))
from inspect_meshy_glb import _parse_glb,inspect_glb


def accessor_values(doc,binary,index):
    accessor=doc["accessors"][index]
    if "sparse" in accessor:
        raise ValueError("Expected an actual dense accessor")
    kind=accessor["componentType"]
    if kind==5126:
        code,size,divisor="f",4,1.0
    elif kind in {5121,5123} and accessor.get("normalized"):
        code,size,divisor=("B",1,255.0) if kind==5121 else ("H",2,65535.0)
    elif kind in {5121,5123,5125} and accessor["type"]=="SCALAR" and not accessor.get("normalized"):
        code,size,divisor={5121:("B",1,1),5123:("H",2,1),5125:("I",4,1)}[kind]
    else:
        raise ValueError("Unsupported accessor component encoding")
    channels={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[accessor["type"]]
    view=doc["bufferViews"][accessor["bufferView"]]
    stride=view.get("byteStride",channels*size)
    start=view.get("byteOffset",0)+accessor.get("byteOffset",0)
    return [tuple(value/divisor for value in struct.unpack_from("<"+code*channels,binary,start+i*stride))
            for i in range(accessor["count"])]


class ArtifactTests(unittest.TestCase):
    output:Path
    report:dict

    @classmethod
    def setUpClass(cls):
        cls.report=json.loads((cls.output/"build_report.json").read_text())

    def test_original_provenance_is_explicit(self):
        self.assertEqual(self.report["schema"],"imperathen-fabrica01-production-1")
        self.assertFalse(self.report["geometry"]["existing_world_replaced"])
        self.assertEqual(self.report["acceptance"]["android"],"NOT_TESTED")
        self.assertEqual(self.report["acceptance"]["visual"],"NOT_ACCEPTED")
        for material in self.report["materials"]:
            self.assertEqual(material["method"],"original_procedural_photogrammetry_inspired_not_scanned")
            self.assertEqual(material["orm_channels"],["AO","roughness","metallic"])

    def test_all_saved_checksums_match_actual_bytes(self):
        seen=set()
        for line in (self.output/"SHA256SUMS.txt").read_text().splitlines():
            expected,relative=line.split("  ",1)
            self.assertNotIn(relative,seen)
            seen.add(relative)
            path=(self.output/relative).resolve()
            self.assertTrue(path.is_relative_to(self.output.resolve()))
            self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),expected,relative)
        self.assertIn("valdora_fabrica_01.blend",seen)
        self.assertIn("build_report.json",seen)

    def test_build_authoring_checks_really_record_deformation_and_source_safety(self):
        tests=self.report["authoring_tests"]
        self.assertEqual(tests["failures"],0)
        self.assertEqual(tests["tests"],len(tests["records"]))
        self.assertTrue(all(item["passed"] for item in tests["records"]))
        records={item["id"]:item for item in tests["records"]}
        self.assertIn("floor_layers_do_not_z_fight",records)
        displacements=records["bellows_deformation_measured"]["maximum_displacement_m"]
        self.assertEqual(len(displacements),2)
        self.assertTrue(all(.10<value<.40 for value in displacements.values()))

    def test_complete_glb_has_embedded_channels_and_real_geometry(self):
        path=self.output/"valdora_fabrica_01.glb"
        binary=inspect_glb(path)
        doc,_=_parse_glb(path)
        for name in ("triangles","meshes","materials","primitives","sha256"):
            self.assertEqual(binary[name],self.report["final_export"][name])
        self.assertTrue(binary["static_binary_gate"] and binary["self_contained"])
        self.assertGreater(binary["triangles"],20000)
        self.assertEqual(binary["primitives"],binary["primitives_with_tangents"])
        for material in doc["materials"]:
            pbr=material["pbrMetallicRoughness"]
            self.assertIn("baseColorTexture",pbr)
            self.assertIn("normalTexture",material)
            ao=doc["textures"][material["occlusionTexture"]["index"]]["source"]
            mr=doc["textures"][pbr["metallicRoughnessTexture"]["index"]]["source"]
            self.assertEqual(ao,mr)

    def test_all_eight_tools_have_canonical_independent_grips(self):
        self.assertEqual(len(self.report["reusable_tools"]),8)
        for report in self.report["reusable_tools"]:
            path=self.output/"reusable_assets"/report["path"]
            doc,_=_parse_glb(path)
            nodes=doc["nodes"]
            right=[i for i,node in enumerate(nodes) if node.get("name")=="SOCKET_RIGHT_HAND"]
            handle=[i for i,node in enumerate(nodes) if node.get("name")=="Handle_Grip"]
            hip=[i for i,node in enumerate(nodes) if node.get("name")=="SOCKET_HIP"]
            self.assertEqual(len(right),1)
            self.assertEqual(len(handle),1)
            self.assertEqual(len(hip),1)
            parent_right=[i for i,node in enumerate(nodes) if right[0] in node.get("children",[])]
            parent_handle=[i for i,node in enumerate(nodes) if handle[0] in node.get("children",[])]
            self.assertEqual(parent_right,parent_handle)
            for index in (right[0],handle[0],parent_right[0]):
                self.assertLess(max(abs(v) for v in nodes[index].get("translation",[0,0,0])),1e-6)
            self.assertEqual(nodes[right[0]].get("rotation",[0,0,0,1]),nodes[handle[0]].get("rotation",[0,0,0,1]))
            self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),report["sha256"])

    def test_bellows_glb_contains_real_changing_rotation_and_morph_channels(self):
        path=self.output/"reusable_assets/fabrica01_double_bellows.glb"
        doc,binary=_parse_glb(path)
        self.assertEqual(len(doc["animations"]),1)
        paths=[]
        for animation in doc["animations"]:
            for channel in animation["channels"]:
                sampler=animation["samplers"][channel["sampler"]]
                values=accessor_values(doc,binary,sampler["output"])
                self.assertTrue(all(math.isfinite(v) for row in values for v in row))
                if channel["target"]["path"] in {"weights","rotation"}:
                    variation=max(max(row[i] for row in values)-min(row[i] for row in values) for i in range(len(values[0])))
                    self.assertGreater(variation,.01)
                    paths.append(channel["target"]["path"])
        self.assertEqual(paths.count("weights"),2)
        self.assertEqual(paths.count("rotation"),2)

    def test_contract_uses_exact_export_counts_and_six_furnished_routes(self):
        contract=json.loads((self.output/"engine_contract.json").read_text())
        self.assertEqual(contract["schema_version"],1)
        self.assertEqual(contract["expected"]["triangles"],self.report["final_export"]["triangles"])
        self.assertEqual(contract["expected"]["surfaces"],self.report["final_export"]["primitives"])
        self.assertEqual(len(contract["routes"]),6)
        self.assertEqual(len({route["id"] for route in contract["routes"]}),6)
        self.assertLessEqual(contract["wall_control"]["max_displacement_m"],.8)

    def test_actual_roof_triangles_face_the_authored_exterior(self):
        # Positions and triangle indices determine exterior visibility. Stored
        # normals may agree perfectly with an incorrectly reversed face, so
        # comparing NORMAL to the cross product alone cannot catch this bug.
        doc,binary=_parse_glb(self.output/"valdora_fabrica_01.glb")
        meshes={node["name"]:doc["meshes"][node["mesh"]] for node in doc["nodes"] if "mesh" in node}
        for name in ("fabrica01_tiled_roof","fabrica01_raised_smoke_vent","fabrica01_roof_edges"):
            tested=0
            inverted=0
            for primitive in meshes[name]["primitives"]:
                self.assertFalse(doc["materials"][primitive["material"]].get("doubleSided",False))
                positions=accessor_values(doc,binary,primitive["attributes"]["POSITION"])
                indices=[int(v[0]) for v in accessor_values(doc,binary,primitive["indices"])]
                for start in range(0,len(indices),3):
                    a,b,c=[positions[i] for i in indices[start:start+3]]
                    u=[b[k]-a[k] for k in range(3)]
                    v=[c[k]-a[k] for k in range(3)]
                    cross=(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
                    length=math.sqrt(sum(value*value for value in cross))
                    self.assertGreater(length,1e-12)
                    up=cross[1]/length
                    if abs(up)>=.5:
                        tested+=1
                        inverted+=int(up<0)
            self.assertGreater(tested,100,name)
            self.assertEqual(inverted,0,name)

    def test_polish_uses_actual_varying_color0_and_correct_workbench_fibers(self):
        if self.report["revision"]<2:
            self.skipTest("Historical production revision1 contains no polish pass")
        polish=self.report["polish"]
        self.assertTrue(polish["not_photogrammetry"])
        self.assertFalse(polish["coplanar_decal_planes"])
        required=polish["required_vertex_color_meshes"]
        self.assertEqual(len(required),11)
        contract=json.loads((self.output/"engine_contract.json").read_text())
        self.assertEqual(contract["required_vertex_color_meshes"],required)
        doc,binary=_parse_glb(self.output/"valdora_fabrica_01.glb")
        meshes={node["name"]:doc["meshes"][node["mesh"]] for node in doc["nodes"] if "mesh" in node}
        for name in required:
            values=[]
            for primitive in meshes[name]["primitives"]:
                self.assertIn("COLOR_0",primitive["attributes"])
                color=accessor_values(doc,binary,primitive["attributes"]["COLOR_0"])
                values.extend(v for pixel in color for v in pixel[:3])
            self.assertTrue(all(math.isfinite(v) and 0<=v<=1 for v in values))
            self.assertGreater(max(values)-min(values),.025,name)
            self.assertLess(min(values),.93,name)
        # glTF maps Blender Z to Godot Y and Blender Y to Godot -Z. Check
        # actual exported tangent directions on leg sides and plank tops.
        groups={"vertical_legs":[],"long_table_planks":[]}
        bench=meshes["fabrica01_workbench"]
        for primitive in bench["primitives"]:
            attributes=primitive["attributes"]
            positions=accessor_values(doc,binary,attributes["POSITION"])
            normals=accessor_values(doc,binary,attributes["NORMAL"])
            tangents=accessor_values(doc,binary,attributes["TANGENT"])
            indices=[int(row[0]) for row in accessor_values(doc,binary,primitive["indices"])]
            for start in range(0,len(indices),3):
                triangle=indices[start:start+3]
                p=[sum(positions[index][axis] for index in triangle)/3 for axis in range(3)]
                n=[sum(normals[index][axis] for index in triangle)/3 for axis in range(3)]
                # Triangle centres remain meaningful when the mask subdivision
                # deliberately preserves the original low-density leg sides.
                # All coordinates are relative to the actual floor pivot.
                if .38<p[1]<.77 and abs(n[1])<.01:
                    groups["vertical_legs"].extend(abs(tangents[index][1]) for index in triangle)
                elif p[1]>.94 and n[1]>.99:
                    groups["long_table_planks"].extend(abs(tangents[index][2]) for index in triangle)
        for group,values in groups.items():
            self.assertTrue(values,"No actual exported vertices tested: "+group)
            self.assertGreater(min(values),.97,group)
        grain=polish["workbench_grain"]["measured_groups"]
        self.assertEqual(set(grain),{"vertical_legs","long_table_planks","long_brace"})
        self.assertTrue(all(v["tested_corners"]>0 and v["minimum_axis_alignment"]>.97 for v in grain.values()))

    def test_recorded_renders_are_real_neutral_pngs(self):
        for record in self.report["review_renders"]:
            if record["status"]=="NOT_REQUESTED":
                continue
            data=(self.output/record["file"]).read_bytes()
            self.assertEqual(data[:8],b"\x89PNG\r\n\x1a\n")
            self.assertEqual(list(struct.unpack_from(">II",data,16)),record["resolution"])
            self.assertEqual(hashlib.sha256(data).hexdigest(),record["sha256"])
            self.assertEqual(record["lighting_kelvin"],5500)
            self.assertEqual(record["camera_lens_mm"],50)
            self.assertEqual(record["f_stop"],11)
            self.assertEqual(record["renderer"],"CYCLES_CPU")
            if record.get("framing"):
                occupied=record["framing"]["projected_occupancy_fraction"]
                self.assertGreater(max(occupied),.85)
                self.assertTrue(all(0<v<=1 for v in occupied))
                self.assertFalse(record["production_geometry_modified"])


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",required=True,type=Path)
    args=parser.parse_args()
    ArtifactTests.output=args.output.resolve(strict=True)
    result=unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(ArtifactTests))
    print(json.dumps({"suite":"fabrica01_actual_artifacts","tests":result.testsRun,
                      "failures":len(result.failures),"errors":len(result.errors)}))
    raise SystemExit(0 if result.wasSuccessful() else 1)
