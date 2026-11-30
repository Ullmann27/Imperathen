# Frontier contact candidate checkpoint, 2026-11-30

This directory preserves isolated, actually measured **failing** candidates. It changes no active runtime or CI file. The accepted twelve-military-LOD contact source remains FootPlacement `9e25ea712a245554a3a8bc778a960ebc8601acde4f6be11dd5d978885d36409c` and FootAlignment `b4a06a02f496cbaaeb5bf95012a936d22bcbea2b84dd23f59aab1c6df3460547`, preserved by parent `91797c9ae35824a8b1ceae469bf4140357d24a55`. That military result is distinct from the original Frontier0 failures. The backup branch is a source checkpoint, not the complete integrated runtime tree.

## Candidate and actual comparison

The isolated FootPlacement candidate `e4692a6519c444ca96c3a366db8cd3e30b2c30660c3e078ac6beb80f57204854` queries a surviving planted foot's actual saved support instead of moving the ray with the animated ankle. The same existing height/collider rules then apply to the actual support. This addresses the observed repeated anchor relocation on the 12-degree slope without changing limits or original assets.

On the exact original Frontier0 and its separately calibrated graph `fa49689b77e2d312dff4cc59f8e93024bb5e98a8bec46934e7852c594548e5ca`, actual independent slope slip decreased from 0.611670256 m to 0.000122589 m. Flat slip remained 0.247562274 m. Step slip worsened from 0.322215497 m to 0.694450617 m. Both runs completed 46 producer assertions; both product gates remained false. The candidate is therefore not accepted as the complete correction.

That graph uses separately demonstrated original Frontier0 stance fractions .58/.40. It does not transfer the military .56 March value. Its owner preserves the native original-curve calibration separately. The two comparison runs used Core `45292630f1480931fc504580a017e297a4dea1532d649499be7c13be249d7516`.

## New physical-sole diagnostic

`core_contact_frontier_probe.gd` is the actual isolated native diagnostic, SHA-256 `64e8be698ef3d13e6673b2e955b3d7c48bc7874db6c64d8acece7ba703d8435c`. It adapts the unchanged military contact observer to the original shipped Frontier0 scene. In addition, it records actual skinned sole geometry before native leg IK and checks that sampled bone pose against the runtime's captured authored ankle.

On the newer grounded-velocity Core `fcc8539d634a9697a8752ac415b533f1c3cb655557fc2452db2f1c25c9d47162`, the actual run exited 1 with **1,013 assertions and 37 failures**. The full receipt was read successfully after the interrupted tool call; its known SHA-256 is `51e0980eaffb548456024aece3e0a7cc23d31b326d3c92373409712c5a61027d` (66,655 bytes).

At the March witness (observed frame 93) the authored ankle has lifted 3.501501 mm, but the actual original sole is only 0.851061 mm above the floor. At the Run witness (frame 310), ankle lift is 16.573068 mm while the actual original sole is 0.149772 mm above the floor. At both witnesses the independently checked authored pose differs from the runtime ankle receipt by exactly zero. This directly disproves using ankle lift alone as proof that the original pitched shoe has cleared the existing 1-mm physical support margin.

The March horizontal release offset is 0.706201077 m. Independent support slip reaches 0.248276263 m in March and 0.276004314 m in Run. Joint speeds reach 19.434029460, 38.655230999 and 41.482079029 m/s in March, Run and Sprint. Actual skin-edge, joint, reach and coverage checks remain red. There is no threshold change, removal of unlocked contacts, model manipulation or green product claim.

`observed_summary.json` is explicitly a bounded extraction from these actual receipts, not a replacement raw trace. After successful readback, a further executor reset also removed the previously retained workspace. The three complete Frontier raw receipts and their logs were not yet uploaded and are therefore unavailable from this checkpoint. Their measured values and known byte hashes are retained; this does not reconstruct the missing frame-by-frame evidence. The exact candidate/probe source bytes were recovered from the independent cloud checkpoint, matched against the previously measured SHA-256 values, and uploaded/read back byte-for-byte. The imported temporary fixture was also lost. No later run, complete Frontier acceptance or APK is claimed. Repeating the original-source native run is required to restore the full raw evidence.

Reproduce after restoring the original fixture and exact source maps, then explicitly copying the isolated diagnostic/candidate into its runtime/test paths:

```sh
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path /tmp/imperathen-core-fixture --fixed-fps 60 --script res://tests/core_contact_frontier_probe.gd -- --family=frontier_legionary --lod=0 --receipt=/tmp/frontier_physical_sole.json
```

The recorded candidate is expected to fail the unchanged 15-mm support, 10-mm penetration, 12-m/s joint and 2,400-degree/s angular checks. A future actual-sole correction needs fresh same-source physical and military regression before integration.

## Fresh baseline recovery after reset

The minimal original-source fixture has now been rebuilt from 26 files (4,351,072 bytes before import; about 11 MiB including its fresh Godot cache). The new native run reproduced the previously lost physical-sole receipt **byte-for-byte**: 66,655 bytes, SHA-256 `51e0980eaffb548456024aece3e0a7cc23d31b326d3c92373409712c5a61027d`. Its log is likewise byte-identical. Full gzip-compressed raw receipt and log, the exact run-source manifest, the initial materialization manifest, and the actual fixture builder are preserved under `rebuilt_baseline/`. This restores that complete physical-sole evidence, with all 37 failures retained. The two older full multi-scene adapter comparison traces remain unavailable from this checkpoint.

The initial builder copies the accepted Foot9e25 from the shared source; the baseline explicitly applies the isolated e469 support-ray candidate before the run. `baseline_source_manifest.json`, not the initial materialization manifest, binds the executed source combination. The exact graph candidate is separately preserved in commit `fd0af6a49a466337d8893d68588cae1e5f4adc3a` under `docs/44_integration/evidence/frontier0_profile_recovery_20261130/locomotion_graph_candidate.gd`.
