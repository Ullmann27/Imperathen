# IMPERATHEN Desktop source preflight

The preflight compares private source files with the existing campaign and
save-target inventory. It creates a review ledger, not an articy project,
Generic Engine export, animation, or game import. Keep the report and the
original source documents private, outside `prototype/` and Git. The tool
requires Python 3.11+ and uses the standard library only.

1. Run `desktop_workspace.py verify`, then `prepare` from the byte-verified
   R04 archive. Keep the original four screenplay DOCX files together.
2. From the exact IMPERATHEN checkout, create an inventory and execute the
   new preflight. Use new output paths outside the game project.

```sh
python3 tools/integration/authoring_review.py inventory \
  --band-dir prototype/assets/story/missions/band1 \
  --output /private/review/runtime-targets.json
python3 tools/integration/desktop_source_preflight.py \
  --prepared /private/IMPERATHEN_Authoring \
  --docx-directory /private/original-docx \
  --runtime-targets /private/review/runtime-targets.json \
  --timeline prototype/assets/story/mission_timeline.json \
  --output /private/review/desktop-source-preflight.json
python3 -m unittest discover -s tests -p desktop_source_preflight_test.py
```

The ledger preserves original scene and dialogue IDs, speaker labels, source
paragraph indices and exact text hashes. It rejects duplicated/missing scenes,
missing speaker labels, DOCX/FDX mismatches and invalid Save-index ordering.
A speaker label is not an authoritative actor binding. Repeated source dialogue
is reported, never deduplicated by text, and native/runtime IDs remain unbound.
The existing Generic Engine intake rejects this source-only report format even
if its status flags are removed. Established native export review, runtime
mapping, motion-quality and Save compatibility gates are unchanged.
