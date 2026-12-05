# Stadtfiguren aus dem Meshy-Stadtpool (04.12.2026)

Zwölf Figuren wurden am 04.12.2026 bei Meshy aus Text erzeugt, verfeinert, mit Fingergelenken gerigget und mit vier gekauften Meshy-Aktionen animiert: Idle 4, Talk with Hands Open, Short Breathe and Look Around, Male Bend Over Pick Up. Gehen und Laufen liefert das Rig. Gebaut wird nach `UEBERGABE_ASTRA_20261203.md`, Abschnitt D, mit `tools/characters/build_story_parent.py` und `tools/characters/add_face_shapes.py`. Skelett, Haut und Bewegungen stammen von Meshy. Kein eigenes Skelett und keine eigene Animation.

## Gebaut und besetzt (7)

| Figur (`story_town_*`) | Bewohner in Valdora | Beruf, Alter laut Layout | Schritt Gehen / Laufen (m) |
|---|---|---|---|
| `freedman` | Hilarus | Müller, 39 | 1,264 / 2,693 |
| `servant` | Marcellus | Lagerarbeiter, 24 | 1,326 / 2,822 |
| `farmer` | Leontius | Hirte, 57 (`elder`) | 1,283 / 2,746 |
| `greying_man` | Cassian | Schreiber, 44 | 1,325 / 2,833 |
| `cloth_merchant` | Titus | Wagenführer, 41 | 1,237 / 2,648 |
| `townsman` | Naso | Ölhändler, 51 | 1,340 / 2,782 |
| `woman` | Livia | Händlerin, 38 | 1,338 / 2,777 |

Die Zuordnung folgt dem Alter und dem Stand, den die Figur zeigt. Meshy hat das bestellte Alter nicht immer eingehalten. Die Zuordnung ist ein Vorschlag und **vom Eigentümer noch nicht abgenommen**. `cast_release_approvals.json` bleibt unverändert.

Eingetragen in `meshy_character_registry.gd` (`SUPPORTED`, `OWNER_STORY`, `OWNER_APPEARANCE`, `OWNER_STRIDES`). Die Besetzungsprüfung `adult_cast_inventory_test.gd` hält die vier Stufen jeder Figur per SHA-256 fest. Quelle der Prüfsummen ist das Baumanifest der privaten Sicherung `stadtfiguren_gebaut_20261204` (GitLab-Commit 3a41a606, zusätzlich auf Google Drive). Die GLB-Dateien selbst bleiben privat (`.gitignore`: `story_*.glb`).

## Nicht gebaut (5)

| Figur | Grund |
|---|---|
| alte Frau | Männerbart im Frauengesicht |
| Marktfrau | Männerbart im Frauengesicht |
| Hafenträger | je Hand nur Daumen und eine Fingerkette |
| Matrone | Gesicht wirkt männlich; Entscheidung des Eigentümers offen |
| Töpfer | rote Flecken auf den Wangen; Entscheidung des Eigentümers offen |

## Messungen (Headless, kein Gerätebeleg)

- `face_shapes_test`: 486 Prüfungen, 0 Fehler, 18 Figuren, darunter die 7 neuen.
- `hand_posture_test`: Keine Fehler bei den 7 neuen Figuren. Hinweise:
  - Beim Diener folgen Zeige- und Ringfinger dem Nachbarfinger.
  - Beim Diener und beim Tuchhändler zeigt die Handfläche des hängenden Arms in einzelnen Clips nach vorn.
- Die bestehenden Fehler bleiben unverändert:
  - Die vier Hafen- und Schulfiguren sind nicht installiert.
  - Sextus und Vibius haben keine Fingergelenke.
- Sohlenhöhen: siehe `prototype/assets/meshy/characters/ground.json`. Gemessen mit `meshy_sole_contact_test --bake --figures=story_town_*`. Die übrigen Figuren behalten ihre früheren Werte.
- Fußkontakt danach: `meshy_sole_contact_test --figures=story_town_*` ergab 540 Prüfungen und 0 Fehler.
- `village_absent_cast_test`: 226 Prüfungen, 0 Fehler. Von 43 Bewohnern haben 18 eine eigene Figur, 25 bleiben abwesend.
- `adult_cast_inventory_test`: 0 Schutzfehler. Im Dorf sind 10 von 28 Rollen besetzt und sichtbar, vorher 3.
  - Die Prüfung bleibt rot, weil Stadt, Markt, Wache und Rasthaus noch keine Figuren haben (1.458 von 1.476 Rollen).
- `meshy_motion_library_test`:
  - Diener, Aufheben: Der übernommene Bibliotheksclip weicht bis 71 mm von Meshys eigenem Ergebnis ab. Das betrifft den linken Fuß; Hände und Kopf liegen bei 42 mm. Grenze: 45 mm, beim Fuß 35 mm.
  - Das Skelett des Dieners entspricht bis auf die fehlenden Zeige- und Ringfingerglieder dem der anderen Figuren. Meshy führt die Bewegung an seinem Körper anders aus.
  - Im Spiel nutzt er sein eigenes Aufheben. Bibliotheksbewegungen tragen bei ihm die Haltung der Vorlagefigur.
  - Die Grenze bleibt unverändert, der Befund ist offen.
  - Übrige neue Figuren: höchstens 22 mm.
