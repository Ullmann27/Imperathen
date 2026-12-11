"""Offline contract of tools/rebake_melee_kicks.py reconcile().

No Godot: the committed melee table stands in for a fresh measurement and is
altered field by field. The tool must keep refusing every drift it refused
before, accept a table that already holds the measurement and the pinned
civil-rig kick windows without touching its bytes or the catalogue, refuse a
stale catalogue instead of repairing it, and still regenerate the three kicks
from the recorded failing run.
"""
from __future__ import annotations

import copy
import importlib.util
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("rebake_melee_kicks", ROOT / "tools/rebake_melee_kicks.py")
rebake = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(rebake)

TABLE = rebake.TABLE.read_text(encoding="utf-8")
CATALOG = rebake.CATALOG.read_text(encoding="utf-8")


def replace_constant(text: str, name: str, value) -> str:
    match = re.search(rf"(?m)^const {name} := (.+)$", text)
    return text[:match.start(1)] + json.dumps(value, separators=(",", ":")) + text[match.end(1):]


def constant(text: str, name: str):
    return copy.deepcopy(rebake.constant(text, name)[0])


class ReconcileTest(unittest.TestCase):
    def measured(self, moves=None, kits=None) -> str:
        text = TABLE
        if moves is not None:
            text = replace_constant(text, "MOVES", moves)
        if kits is not None:
            text = replace_constant(text, "KITS", kits)
        return text

    def test_current_table_is_accepted_without_rewriting_bytes(self) -> None:
        table, catalog, metrics = rebake.reconcile(TABLE, TABLE, CATALOG)
        self.assertEqual(table, TABLE)
        self.assertEqual(catalog, CATALOG)
        self.assertEqual(sorted(metrics), sorted(rebake.KICKS))

    def test_unaffected_move_drift_is_still_refused(self) -> None:
        moves = constant(TABLE, "MOVES")
        moves["youth_civil/elbow_left"]["end"] += 1
        with self.assertRaisesRegex(ValueError, "Unexpected youth_civil/elbow_left end drift"):
            rebake.reconcile(TABLE, self.measured(moves=moves), CATALOG)

    def test_unaffected_geometry_drift_is_still_refused(self) -> None:
        moves = constant(TABLE, "MOVES")
        moves["youth_unarmed/jab_left"]["tip"][0] += .01
        with self.assertRaisesRegex(ValueError, "geometry drift"):
            rebake.reconcile(TABLE, self.measured(moves=moves), CATALOG)

    def test_partly_current_kicks_are_refused(self) -> None:
        moves = constant(TABLE, "MOVES")
        moves["youth_unarmed/side_kick"]["end"] += 1
        with self.assertRaisesRegex(ValueError, "Only some kick tracks already match"):
            rebake.reconcile(TABLE, self.measured(moves=moves), CATALOG)

    def test_unknown_new_kick_measurement_is_refused(self) -> None:
        moves = constant(TABLE, "MOVES")
        for name in rebake.KICKS:
            moves["youth_unarmed/" + name]["end"] -= 1
        with self.assertRaisesRegex(ValueError, "previously recorded failing run"):
            rebake.reconcile(TABLE, self.measured(moves=moves), CATALOG)

    def test_sub_millimetre_noise_in_a_current_table_keeps_its_bytes(self) -> None:
        moves = constant(TABLE, "MOVES")
        for name in rebake.KICKS:
            moves["youth_unarmed/" + name]["tip"][0] += .0005
            moves["youth_unarmed/" + name]["max_axis_turn_deg_s"] += .0018
        table, catalog, _ = rebake.reconcile(TABLE, self.measured(moves=moves), CATALOG)
        self.assertEqual((table, catalog), (TABLE, CATALOG))

    def test_current_table_must_hold_the_pinned_civil_windows(self) -> None:
        moves = constant(TABLE, "MOVES")
        for name in rebake.KICKS:
            moves["youth_unarmed/" + name]["start"] = 2
        shifted = self.measured(moves=moves)
        with self.assertRaisesRegex(ValueError, "pinned civil-rig windows"):
            rebake.reconcile(shifted, shifted, CATALOG)

    def test_current_table_never_repairs_a_stale_catalogue(self) -> None:
        stale, count = re.subn(r'(\t"front_kick":\{[^\n]*?"windup":)\s*[0-9.]+', r"\g<1>0.5000", CATALOG)
        self.assertEqual(count, 1)
        with self.assertRaisesRegex(ValueError, "catalogue disagrees"):
            rebake.reconcile(TABLE, TABLE, stale)

    def test_unscaled_youth_is_an_open_finding_only_on_the_civil_rig(self) -> None:
        kits = constant(TABLE, "KITS")
        self.assertIn("no rig measurement", rebake.check_adult_scale(kits["youth_unarmed"]))
        for scale in (True, 1):
            kits["youth_unarmed"]["adult_scale"] = scale
            with self.assertRaisesRegex(ValueError, "Adult rig scaling failed"):
                rebake.reconcile(TABLE, self.measured(kits=kits), CATALOG)
        kits["youth_unarmed"]["adult_scale"] = 1.0
        kits["youth_unarmed"]["rig"] = "res://assets/characters/combat_hero_0.glb"
        with self.assertRaisesRegex(ValueError, "Adult rig scaling failed"):
            rebake.reconcile(TABLE, self.measured(kits=kits), CATALOG)
        kits["youth_unarmed"]["rig"] = rebake.CIVIL_YOUTH_RIG
        kits["youth_unarmed"]["adult_scale_error_m"] = .05
        with self.assertRaisesRegex(ValueError, "Adult rig scaling failed"):
            rebake.reconcile(TABLE, self.measured(kits=kits), CATALOG)

    def test_rescaled_youth_rig_must_prove_its_scaling(self) -> None:
        kits = constant(TABLE, "KITS")
        kits["youth_unarmed"]["adult_scale"] = 1.14
        with self.assertRaisesRegex(ValueError, "Adult rig scaling failed"):
            rebake.reconcile(TABLE, self.measured(kits=kits), CATALOG)
        kits["youth_unarmed"]["adult_scale_error_m"] = .003
        with self.assertRaisesRegex(ValueError, "Adult rig scaling failed"):
            rebake.reconcile(TABLE, self.measured(kits=kits), CATALOG)
        kits["youth_unarmed"]["adult_scale_error_m"] = .001
        table, _, _ = rebake.reconcile(TABLE, self.measured(kits=kits), CATALOG)
        self.assertEqual(table, TABLE)

    def test_motion_thresholds_still_apply(self) -> None:
        moves = constant(TABLE, "MOVES")
        moves["youth_unarmed/hook_left"]["support_slip_m"] = .02
        with self.assertRaisesRegex(ValueError, "Motion threshold failed"):
            rebake.reconcile(TABLE, self.measured(moves=moves), CATALOG)

    def test_recorded_failing_run_is_still_regenerated(self) -> None:
        moves = constant(TABLE, "MOVES")
        for name, (start, peak, end, frames) in rebake.EXPECTED_WINDOWS.items():
            track = moves["youth_unarmed/" + name]
            self.assertEqual(track["frames"], frames)
            track.update({"start": start, "peak": peak, "end": end})
        table, catalog, metrics = rebake.reconcile(TABLE, self.measured(moves=moves), CATALOG)
        rebuilt = constant(table, "MOVES")
        for name, (start, peak, end, _) in rebake.EXPECTED_WINDOWS.items():
            self.assertEqual((rebuilt["youth_unarmed/" + name]["start"], rebuilt["youth_unarmed/" + name]["end"]), (start, end))
            self.assertAlmostEqual(metrics[name]["windup"], start / 60)
        self.assertEqual(constant(table, "KITS"), constant(TABLE, "KITS"))
        self.assertNotEqual(catalog, CATALOG)


if __name__ == "__main__":
    unittest.main()
