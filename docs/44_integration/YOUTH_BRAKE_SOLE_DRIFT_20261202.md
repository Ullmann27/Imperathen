# Ziviler Spielerjunge: Sohlendrift beim Abbremsen – 02.12.2026

Basis: Arbeitszweig `qa/imperathen-valdora-playable-kuwojo`, Stand vor der Änderung `91a257eb`.
Anschluss an [YOUTH_SLOPE_SOLE_CLEARANCE_20261202.md](YOUTH_SLOPE_SOLE_CLEARANCE_20261202.md), offener Punkt
„Beim Abbremsen am Hang bleibt die Sohlendrift 16,9 cm".

**Nur Headless-Linux (Godot 4.7.2-stable, x86_64, 60 Hz, LOD0, Variante A). Kein Android-, Emulator- oder
Gerätenachweis, keine Aufnahme aus dem Viewport, kein APK-Bau, keine Sichtabnahme.** Rohbelege:
[evidence/youth_brake_sole_drift_20261202](evidence/youth_brake_sole_drift_20261202/).

## Reproduktion

Gleiche Figur (`hero_meshy_italia_civil_0.glb`, SHA-256 `c2937c04…`, 35 Gelenke), gleiche Strecke und Eingabe
wie im Vorbericht:

```
godot --headless --path prototype --fixed-fps 60 -s res://tests/valdora_gait_comparison.gd -- \
  --variant=A --view=boy --brake-shift=<0|3|6|9|12|15|18> --output="$PWD/valdora-gait.json"
```

Neu ist `--brake-shift=N`: Der Jog vor jedem Bremsen läuft N Ticks länger, das Bremsen setzt damit in einer
anderen Schrittphase ein. Die Referenzmessung (N = 0) trifft nur eine einzige Phase; die 16,9 cm waren nicht
der schlechteste Fall.

## Ergebnis (Junge, Abschnitt „brake")

| Messung | vorher | nachher |
|---|---|---|
| Referenz N = 0, Hang: Sohlendrift | 16,89 cm | 3,09 cm |
| Referenz N = 0, Hang: Schweben des belasteten Fußes | 11,11 cm | 2,70 cm |
| Referenz N = 0, Ebene: Sohlendrift | 2,54 cm | 1,20 cm |
| Sieben Bremsphasen, Ebene: größte Sohlendrift | 24,7 cm | 4,0 cm |
| Sieben Bremsphasen, Hang: größte Sohlendrift | 32,1 cm | 5,9 cm |
| Sieben Bremsphasen, Hang: größtes Schweben | 14,0 cm | 3,7 cm |
| Sohle tiefer als 2,5 cm im Boden, alle Abschnitte, alle Phasen | 0 Proben | 0 Proben |
| Größte Durchdringung, alle Abschnitte, alle Phasen | 0,01 cm | 0,01 cm |

Kein Rückfall bei der Durchdringung. Marcus ist in allen Kennwerten unverändert (Drift ≤ 0,7 cm).

## Ursachen und Änderung

1. **Phasenübernahme Jog → Gehen** (`village_person.gd::_brake_carry_phase`): Der Jog hat eine Flugphase, das
   Gehen eine Doppelstütze. Die Phase wurde unverändert übernommen; ein gerade abhebender Fuß galt danach als
   belasteter Standfuß und wurde in der Überblendung nach vorn gezogen. Jetzt werden die Gangereignisse je
   Halbzyklus abgebildet (Jog-Stütze auf Geh-Stütze, Jog-Flug auf Geh-Abdruck).
2. **Füße in der Luft beim Gangwechsel** (`character_motion.gd`, `_crossfade_airborne`): Ein Fuß, der beim
   Wechsel in der Luft war, wird bis zum Ende der Überblendung nicht als Kontakt geführt und landet beim
   Stehenbleiben allmählich, statt in der Luft „festgehalten" zu werden.
3. **Doppelter Geländeversatz in der Überblendung** (`_terrain_target`): Der alte Versatz steckte bereits in
   der eingefrorenen Ausgangspose; am Hang sprang der Fuß beim Clipwechsel um bis zu ca. 8 cm. Der getragene
   Anteil wird jetzt abgezogen und klingt mit der Überblendung aus.
4. **Körperabsenkung beim Stehenbleiben** (`probe_terrain`): Der landende Fuß wurde sofort zur Bodenreferenz
   und zog den Körper in einem Bild um ca. 6 cm nach unten. Er geht nun gleitend ein.

Punkt 2–4 gelten nur für die Mocap-Jugendfigur. Eine Ausweitung auf Marcus brach
`companion_turn_motion_test` (1 von 84 Prüfungen) und wurde zurückgenommen.

## Pflichtprüfung

`valdora_gait_comparison.gd` schlägt jetzt zusätzlich fehl, wenn im Abschnitt „brake" eine belastete Sohle
mehr als 6 cm wandert oder mehr als 5 cm über dem Boden steht. `tools/ci/valdora_gait_contact_gate.py` fährt
alle sieben Bremsphasen und prüft Script-Fehler, Durchdringung und diese Regel.

- GitHub: `.github/workflows/valdora-gait-contact-gate.yml` (Pull Requests auf
  `integration/valdora-zero-20261202`).
- GitLab: `.gitlab/ci/valdora-gait-contact.yml`, eingebunden in `.gitlab-ci.yml` (Merge Requests).

Lokal: Junge 7/7 Phasen bestanden. Negativprobe mit den Figurenskripten von `91a257eb`: 7/7 Phasen
fehlgeschlagen (1–3 Verstöße je Phase).

Nicht ausgeführt: der GitLab-Job (kein GitLab-Zugang in dieser Sitzung, nur YAML-Syntax geprüft) und
`tools/ci/valdora_gait_contact_stage.sh` als Ganzes (die Einzelschritte liefen in dieser Sitzung von Hand).

## Regression

Bestanden: `village_foot_lock_test` (mit und ohne `--civil`), `terrain_foot_normal_test`,
`youth_authored_support_test` (338), `youth_mocap_test`, `evolution_locomotion_test` (49),
`locomotion_phase_test`, `unmet_companion_ground_test` (8), `village_collision_test`,
`companion_turn_motion_test` (84/0), `companion_follow_test`, `meshy_owner_story_test` (13),
`i03_player_reverse_cut_test` (9/9). `locomotion_regression_test` endet weiter gewollt mit Exit 1
(Kampagnensperre).

Mit und ohne Änderung gleich fehlgeschlagen, nicht Teil dieses Auftrags: `formation_stride_contact_test`,
`core_gait_calibration_test`, `soldier_gait_test` (Zeitüberschreitung), `valdora_npc_gait_test` (Exit 2 ohne
Ausgabe).

## Offen

- **Marcus, Ebene, Abbremsen:** Bleibt er mitten im Schwung stehen, steht ein als belastet geführter Fuß
  5,1–10,0 cm über dem Boden (fünf von sieben Phasen). Bestand schon vor dieser Änderung. Der Marcus-Schritt
  der Pflichtprüfung schlägt deshalb fehl; die Schranke wurde nicht gelockert. Nächster Fix: Landepfad für
  Marcus' Stand nach einem Schwungfuß, ohne `companion_turn_motion_test` zu brechen.
- **Junge, Hang:** In zwei von sieben Phasen bleiben 5,8–5,9 cm Drift (Grenze 6 cm). Nächster Fix: Geh-Phase
  nach der Vor-/Rücklage des Standfußes wählen statt linear über den Stützanteil.
- Treppen, Sprint, LOD1 und Wenden unter Last wurden nicht vermessen.
- Julia und Silvanus fehlen weiterhin; die Kampagne bleibt gesperrt (`main.gd::_start_cast_problem`).
