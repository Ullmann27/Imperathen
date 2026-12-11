# Paket C – lokale Reproduktion des 42er-Gates (Stand 2026-12-01)

Das Gate in `.github/workflows/fold7-playable-snapshot.yml` erzeugt vor `check_prototype.py`
mehrere Artefakte, die nicht (oder veraltet) im Repo liegen. Lokal ohne diese Schritte
werden Gruppen rot, die mit dem Code nichts zu tun haben.

| Gruppe(n) | Ursache lokal | Reproduktion |
|---|---|---|
| melee_tracks, Youth-abhängige Gruppen | private Youth-Ableitungen fehlen | `python3 tools/integration/stage_local_originals.py` (Quelle `/tmp/imperathen-keep` oder `IMPERATHEN_ORIGINALS_DIR`, Prüfsummen fest) |
| campaign_market_visit, political_reference_playthrough, childhood_integration | Offline-Workplace-Bake (Taberna/Fabrica) fehlt | `python3 tools/integration/prepare_local_workplaces.py` |
| i01_flow, i01_playthrough, childhood_integration | 120-s-Limit unter Last | Budget 300 s + `IMPERATHEN_CHECK_TIMEOUT_SCALE` |
| qa_city_routes | committete `roman_city_*.glb` sind älter als der Generator; CI baut die Stadt neu (Blender 4.3.2, `tools/world/build_roman_test_city.py --surface-style viva --texture-size 1024`) und kopiert sie über die getrackten Dateien | wie CI-Schritt, Ergebnis **nicht committen**; danach `godot --headless --import` |
| marcus_character | `marcus_quality_*` wird in CI mit Blender gebaut | `tools/characters/build_marcus.py` mit Blender 4.3.2 |

Nicht durch C behebbar (Stand f1ae039a, identisch auf 24692692 ohne C-Änderungen):
- melee_weapons: `melee_strike_bake.gd` erzeugt Familie `elbow`, `assets/combat/weapons.json` hat keinen `elbow`-Eintrag → 0 J. Vorschlag an B: Eintrag ergänzen (Masse = Designentscheidung).
- village_experience: „Actual input selects the intended reachable living raider“ / „Active contact damages a live in-range raider…“ (je 36×) und Folgefehler. Tritt identisch mit den Dorf-Skripten von 24692692 und mit der getrackten Walk-Grid auf → nicht durch Paket C verursacht; Kampfbereich.
