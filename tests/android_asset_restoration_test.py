from pathlib import Path
import hashlib
import json
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/"tools"))
sys.path.insert(0,str(ROOT/"tools/art"))
import verify_rendered_apk_assets as gate
import recover_meshy_sources as recovery


class RestorationTest(unittest.TestCase):
    def test_signed_url_must_match_known_task_and_provider(self):
        row={"task_id":"629bd668-c5ed-4057-bd6d-c02322c80e4e"}
        for url in ("https://example.com/tasks/"+row["task_id"]+"/model.glb",
                    "https://assets.meshy.ai/tasks/incorrect/output/model.glb"):
            with patch.object(recovery.OPENER,"open") as opener:
                with self.assertRaises(ValueError):
                    recovery.fetch_signed(row,url,Path("."))
                opener.assert_not_called()

    def test_payload_gate_and_ignored_source(self):
        with tempfile.TemporaryDirectory() as work:
            root=Path(work)
            project=root/"prototype"
            assets=project/"assets"
            glbs=[]
            for level in range(2):
                path=assets/"meshy/recovery"/("sample_%d.glb"%level)
                path.parent.mkdir(parents=True,exist_ok=True)
                path.write_bytes(b"sample model"+bytes([level]))
                glbs.append(path)
            catalog={"families":[{"source_task_id":"test","rig_status":"review_only_not_an_npc",
                                  "tiers":[{"level":i,"path":"res://"+p.relative_to(project).as_posix()}
                                           for i,p in enumerate(glbs)]}]}
            catalog_path=assets/"meshy/recovery_catalog.json"
            catalog_path.write_text(json.dumps(catalog))
            receipt=root/"receipt.json"
            receipt.write_text(json.dumps({"requested":1,"staged":1,"assets":[{"task_id":"test",
                "stable_id":"sample","status":"review_derivative_staged","private_original_verified":True,
                "tiers":[{"level":i,"path":p.name,"sha256":hashlib.sha256(p.read_bytes()).hexdigest(),
                          "bytes":p.stat().st_size} for i,p in enumerate(glbs)]}]}))
            for i in range(3):
                path=assets/"world"/("roman_meshy_temple_%d.glb"%i)
                path.parent.mkdir(parents=True,exist_ok=True)
                path.write_bytes(b"temple")
                glbs.append(path)
            ignored=assets/"private"
            ignored.mkdir()
            (ignored/".gdignore").touch()
            (ignored/"raw.glb").write_bytes(b"private")
            self.assertEqual(len(gate.runtime_glbs(project)),5)
            apk=root/"test.apk"
            def pack(files):
                with zipfile.ZipFile(apk,"w") as archive:
                    archive.writestr("assets/assets/meshy/recovery_catalog.json",catalog_path.read_bytes())
                    for p in files:
                        archive.writestr("assets/"+p.relative_to(project).as_posix(),p.read_bytes())
            pack(glbs)
            self.assertTrue(gate.verify(apk,project,receipt)["passed"])
            pack(glbs[1:])
            result=gate.verify(apk,project,receipt)
            self.assertFalse(result["passed"])
            self.assertEqual(result["missing"],["assets/meshy/recovery/sample_0.glb"])
            glbs[0].write_bytes(b"altered")
            with self.assertRaises(ValueError):
                gate.verify(apk,project,receipt)


if __name__ == "__main__":
    unittest.main()
