# Historischer Wiederanlauf-Checkpoint – keine Produktionsfreigabe

Diese Hashliste gehört ausschließlich zum separat gesicherten Commit `12c7c34a7a18d3624970f8a7142f4031f42fb1af`. Spätere Korrekturen und deren eigene Nachweise stehen im SESSION_HANDOFF; die aktuellen Dateien dürfen andere Hashes besitzen.

Basis ist e8384c73bbe09852608955e43937baae44efbcff. Dieser separate Sicherungszweig schützt vollständige Quelldateien vor einem erneuten Workspace-Ausfall. Er wird nicht nach main integriert.

- Fabrica Revision2 wird nach Verlust des lokalen r4 erneut als r5 produziert. Pythonquellen sind kompiliert, Blender-/Godot-/Visual-Abnahme läuft. Ein GLB-Node-/Mesh-Namensfehler wurde nach echtem fehlgeschlagenem Preflight korrigiert; erneuter Lauf noch nicht abgeschlossen.
- Quellaudit: 20 eigene Fälle sowie unabhängige Gegenproben bestanden. Eine weitere tatsächlich reproduzierte Scope-Lücke bei typisierten Receivern aus inneren Klassen ist noch offen und muss vor Integration behoben werden.
- Quellpaketer: sechs echte Git-/ZIP-Regressionen bestanden, unabhängiger Review läuft.
- Farbimportadapter und tatsächliche GPU-Prüfung der neuen Farbmasken sind noch nicht Bestandteil dieses Checkpoints. Keine neue Asset- oder Android-Freigabe.
- Produktiver Branch bleibt bis zur weiteren Prüfung auf dem gesicherten bisherigen Stand. Aktuelle operative Fortsetzung steht in SESSION_HANDOFF.md.

## SHA256 der tatsächlich gesicherten Quellen

```text
781cba92921cf67ec7869d0827baab9759347d69e9512f5ed915abd0db5a05ab  tools/art/valdora_fabrica01/polish.py
b7886288c35d51b0a30f434f2ea3b51ac5df6f5feb311d305845fbc09c50fe55  tools/art/valdora_fabrica01/detail_review.py
df969d2e907aa1b9e271d3d8364ddfa0d5fa6e1e048e5235953952970bfcfe04  tools/art/valdora_fabrica01/build.py
d75e65147138c2effce33adee8ecd4d1bb98b9c4091acf91e921ca6f758dc837  tools/art/valdora_fabrica01/test_outputs.py
f0e37efa2c4ccaf5c91fa28e4615a47faea4a53afc4148eee769adaea7303f62  tools/integration/audit_changed_sources.py
74c5bdc658db1504328a56d5332e3902b3a7e09d866cdad58ee5b7ba683cc06d  tools/integration/dump_godot_contracts.gd
95ac7759acbbe277c563aaf9390b1a13954feb2349d0d1249fa8db0f35763a27  tools/integration/tests/test_changed_source_audit.py
672da8558085bfe73ca44241f91fd136001dea59e3849e5098dfad829471f6f1  tools/integration/package_source_delta.py
9d835d4dd2221f5ed99a4dd1f3221da2e3607ffdf8c68299844bf7eae299cd41  tools/integration/tests/test_package_source_delta.py
```
