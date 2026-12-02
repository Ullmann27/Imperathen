# Ziviler Spielerjunge: Sohlenkontakt am Hang, fail-closed I-03/Locomotion – 02.12.2026

Basis: `integration/valdora-zero-20261202`, Commit `a639f3558251c0081f6b176b1556e4ca4a65feb0`,
Tree `2e685e71aebcc038575277284a7254b23f9e09e4`. Arbeitszweig `qa/imperathen-valdora-playable-kuwojo`.

**Nur Headless-Linux (Godot 4.7.2.stable.official.ed1daf0bf, x86_64). Kein Android-, Emulator- oder
Fold7-Nachweis, kein APK-Bau, keine visuelle Abnahme.** Rohbelege:
[evidence/youth_slope_sole_clearance_20261202](evidence/youth_slope_sole_clearance_20261202/).

## Eingaben (privat, nicht eingecheckt)

| Eingabe | Weg | Ergebnis |
|---|---|---|
| Originaljunge, 4 LODs | `stage_original_youth.py` gegen `original-youth-runtime.json` | Archiv `d70e0ba6…`, LODs `448eef8e…`/`c157e088…`/`7e60f1d3…`/`20fb8ab7…` bestätigt |
| ACCAD Male 2 | Workflow-URL | `f30dc56f…` = `source_archive_sha256` in `shared_humanoid_gaits.json` |
| Zivile Figur | `stage_youth_civil.py --source … --accad-archive … --work …` | LOD0–3 `c2937c04…`/`f312bb19…`/`7dc729b6…`/`5d81a533…`, je 35 Gelenke, 19 Clips |
| Gerüstete Figur | `retarget_accad_youth.py` | LOD0–3 `fbdd24f8…`/`00b1541d…`/`4c803f55…`/`efd8fd99…` |
| Marcus | `install_marcus_blender.sh` (Blender 4.3.2, SHA geprüft), `build_marcus.py`, `validate_hero.py` | 4 LODs, `MARCUS_BUILD_COMPLETE`, Validierung bestanden |

Befund zur offenen Reproduzierbarkeit (`evidence/youth_reproducibility_20261201/comparison.json`,
`root_cause_resolved: false`): Mit numpy 2.5.3 / scipy 1.18.1 / Pillow 13.0.0 entstehen **alle acht GLBs
byte-identisch zu den Pins in `tools/integration/stage_local_originals.py`**. Die dort dokumentierten
Debian-/Ubuntu-Produzenten (numpy 1.26.4 / scipy 1.11.4) liefern abweichend u. a. `07d132ff…` für die
zivile LOD0. Die Abweichung liegt damit sehr wahrscheinlich an der Numerikversion, nicht an den Quellen.
Die beiden Motion-JSON-Berichte weichen auch hier von ihren Pins ab (`bfed1e5a…`, `886b9168…`) – offen.
Der Auftrag nennt `07d132ff…` als verifizierte zivile LOD0; im Produkt freigegeben ist `c2937c04…`.
Alle Messungen unten liefen auf `c2937c04…`. Kein Pin wurde geändert.

## 1 · Sohlenpenetration am Hang (im Zweig, isoliert geprüft)

Reproduktion auf identischer Strecke, Eingabe, 60 Hz, LOD0, Variante A:

```
godot --headless --path prototype --fixed-fps 60 -s res://tests/valdora_gait_comparison.gd -- \
  --variant=A --view=boy --output="$PWD/valdora-gait.json"
```

| Abschnitt (Junge) | vorher | nachher |
|---|---|---|
| Hang joggen, bis 20,3° | 35 Proben > 2,5 cm, max. 9,12 cm | 0 Proben, 0,00 cm |
| Hang abbremsen | 13 Proben, max. 5,93 cm | 0 Proben, 0,00 cm |
| Hang gehen | max. 1,66 cm | 0,00 cm |
| Hang stehen | max. 1,84 cm | 0,01 cm |
| Ebene: 7 Abschnitte + Kehrtwende/Stand | 0 Proben | alle Kennwerte unverändert |
| Marcus, alle 13 Abschnitte | 0 Proben | alle Kennwerte unverändert |

Ursache: Die aufgenommene Laufbewegung reicht vor jedem Aufsetzen unter die Stützebene des Körpers. In der
Ebene gleicht das der Beckenpass `YouthSoleContact.apply_to_floor` aus. Auf geneigtem Boden darf er nur noch
Schweben entfernen (`max_raise = 0`), und der Spielerjunge hatte – anders als Marcus mit
`_authored_surface_target` – keine fußweise Sohlenprüfung. Die Glättung des Bodensamplings war es nicht: im
Eintauchfenster beträgt ihr Verzug 0,3–1,9 cm bei 8,6 cm Penetration (`landing-trace.json`).

Änderung: `village_person.gd::_clear_youth_soles` prüft nach dem Beckenpass je Fuß die echten gewichteten
Sohlenpunkte (`YouthSoleContact.side_gap`) gegen den Boden unter diesem Fuß und hebt nur den eintauchenden Fuß
über `CharacterMotion.raise_foot` (dieselbe Zwei-Knochen-Lösung, Beinlängen und Fußausrichtung unverändert,
höchstens 16 cm). Aktiv nur für den nahen Spieler bei `terrain_uneven()`. Becken, Gesamtfigur, Kapsel,
Bewegungsautorität und die Kehrtwende bleiben unberührt (Wurzelweg und Geschwindigkeit identisch).

Verankerung: `valdora_gait_comparison.gd` schlägt jetzt fehl, sobald eine Sohle tiefer als 2,5 cm im Boden
liegt. Negativprobe ohne Fix: Exit 1, `slope/hill_jog/boy has 35 samples, 9.1 cm` und
`slope/brake/boy has 13 samples, 5.9 cm`. Mit Fix: Exit 0, `failed=0`.

Regression (einzeln, mit Fix): `village_foot_lock_test` 6/6 mit und ohne `--civil`,
`terrain_foot_normal_test`, `youth_authored_support_test` 338 Checks, `youth_mocap_test`,
`evolution_locomotion_test` 49 Checks, `locomotion_phase_test`, `unmet_companion_ground_test` 8 Checks,
`village_collision_test` – alle bestanden.

Die Sohlendrift beim Abbremsen am Hang (16,9 cm, hier unverändert) ist im Folgebericht
[YOUTH_BRAKE_SOLE_DRIFT_20261202.md](YOUTH_BRAKE_SOLE_DRIFT_20261202.md) bearbeitet. Offen: LOD1 und Treppen wurden nicht gesondert vermessen; ab LOD2 ist die Bodenabtastung ohnehin aus.
Keine Aufnahme im echten Viewport, daher keine Vorher/Nachher-Bilder.

## 2 · I-03 und Locomotion stoppen sauber statt falsch zu bestehen

- `i03_flow_test.gd` meldete am Basisstand ohne vollständige Besetzung
  `I03_FLOW_PASS checks=0 failures=0`, Exit 0, trotz zweier `SCRIPT ERROR`. Übernommen:
  `4a881454` (cherry-pick `243553c8`). Jetzt Exit 1:
  `I-03 prerequisite: campaign entry must open the native prologue; Für den ersten Familienmorgen fehlen Julias und Silvanus’ individuelle Figuren.`
- `i03_player_reverse_cut_test.gd`: 9/9 mit ziviler LOD0 `c2937c04…` und eigenem Marcus-Mesh; ohne
  Marcus-Modell 8/9 (`Marcus keeps his separate mesh` schlägt korrekt fehl).
- `locomotion_regression_test.gd` lief am Basisstand in `choice_requested` auf Nil und hing bis zum
  Job-Timeout (280 s). Jetzt Exit 1 nach 8 s mit derselben Besetzungsbegründung.

## 3 · Kampagne ist am Basisstand nicht startbar (blockiert, nicht umgangen)

`main.gd::_start_cast_problem` verlangt `AdultCast.complete("julia")` und `("silvanus")`.
`meshy_character_registry.gd::OWNER_STORY` kennt nur `sextus` und `vibius`; die Bedingung ist deshalb
unabhängig von bereitgestellten Dateien immer falsch. „Neues Leben" endet in „Figuren in Arbeit". Vorspann →
Valdora → Frühstück → Brunnen → Cassias Stand ist damit an `a639f355` auf keinem Gerät durchspielbar. Die
Sperre wurde nicht ausgehebelt.

## Stand der genannten Zweige gegenüber `a639f355`

| Zweig / Commit | Stand |
|---|---|
| #254 `72ec766c`, #255 `6c0ffd77`, #256 `b3eff718`, #257 `c08bff09`, #258 `eb1a724b`, #259 `224f533d`, `7a6ff574` | im Produkt (Vorfahren) |
| `qa/i03-civil-player-camera-20261202` `4a881454` | in diesen Zweig übernommen |
| `qa/imperathen-actor-admission-preflight` `e9555e66` (1 Commit) | in diesen Zweig übernommen; `melee_strike_bake.gd -- --preflight-only` endet mit Exit 2 und nennt genau `adult_scale_reference`, `legionary`, `axe_fighter`, `raider` (kein `spearman`); erzeugt keine APK |
| `qa/imperathen-world-release-quality-gates` `03981409` (7) | zu integrieren, hier nicht geprüft |
| `qa/imperathen-real-cup-separation` `b764ca69` (8), `qa/valdora-parent-three-digit-probe-20261202` `ea0d1431` (12), `qa/imperathen-parent-thumb-*` | isolierte Prüfung, kein belegter Griff – nicht zulassen |
| `qa/imperathen-i00-original-mail-soldier` `1980eadf` (6), `qa/imperathen-i00-aquileia-linen` `26e082ea` (5), `qa/imperathen-julia-seated-reaction` `a3d70493` (4) | isolierte Prüfung, hier nicht geprüft |

Nicht bearbeitet: Becher-Griff, Julia/Silvanus, Vorspann-Soldat, Taberna/Fabrica (Artefakt 15318821940 hier
nicht bereitgestellt; „Missing offline workplace bake" in jedem Lauf), vier Build-Slots, Arena, APK.
