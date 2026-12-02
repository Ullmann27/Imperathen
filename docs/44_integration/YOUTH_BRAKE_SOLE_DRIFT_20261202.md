# Ziviler Spielerjunge und Marcus: Sohlenkontakt beim Abbremsen – 02.12.2026

Basis: Arbeitszweig `qa/imperathen-valdora-playable-kuwojo`, Stand vor der Änderung `91a257eb`.
Anschluss an [YOUTH_SLOPE_SOLE_CLEARANCE_20261202.md](YOUTH_SLOPE_SOLE_CLEARANCE_20261202.md), offener Punkt
„Beim Abbremsen am Hang bleibt die Sohlendrift 16,9 cm". Gesamtstand der Abnahme:
[VALDORA_CHARACTER_ACCEPTANCE_20261202.md](VALDORA_CHARACTER_ACCEPTANCE_20261202.md).

**Messung: Headless-Linux (Godot 4.7.2-stable, x86_64, 60 Hz, LOD0, Variante A). Sichtprüfung: derselbe Test
im echten Renderer (GL Compatibility auf Mesa llvmpipe unter Xvfb, Software-Rasterung). Kein Android-,
Emulator- oder Gerätenachweis, kein APK-Bau.** Rohbelege:
[evidence/youth_brake_sole_drift_20261202](evidence/youth_brake_sole_drift_20261202/).

## Reproduktion

Gleiche Figur (`hero_meshy_italia_civil_0.glb`, SHA-256 `c2937c04…`, 35 Gelenke), gleiche Strecke und Eingabe
wie im Vorbericht:

```
godot --headless --path prototype --fixed-fps 60 -s res://tests/valdora_gait_comparison.gd -- \
  --variant=A --view=boy --brake-shift=<0|3|6|9|12|15|18> --output="$PWD/valdora-gait.json"
```

`--brake-shift=N`: Der Jog vor jedem Bremsen läuft N Ticks länger, das Bremsen setzt damit in einer anderen
Schrittphase ein. Die Referenzmessung (N = 0) trifft nur eine einzige Phase; die 16,9 cm waren nicht der
schlechteste Fall.

## Ergebnis (Abschnitt „brake")

| Messung | vorher (`91a257eb`) | nachher |
|---|---|---|
| Junge, Referenz N = 0, Hang: Sohlendrift | 16,89 cm | 3,09 cm |
| Junge, Referenz N = 0, Hang: Schweben des belasteten Fußes | 11,11 cm | 2,70 cm |
| Junge, Referenz N = 0, Ebene: Sohlendrift | 2,54 cm | 1,20 cm |
| Junge, sieben Bremsphasen, Ebene: größte Sohlendrift | 24,7 cm | 2,1 cm |
| Junge, sieben Bremsphasen, Hang: größte Sohlendrift | 32,1 cm | 3,4 cm |
| Junge, sieben Bremsphasen, Hang: größtes Schweben | 14,0 cm | 3,7 cm |
| Marcus, sieben Bremsphasen, Ebene: größtes Schweben | 10,0 cm | 0,6 cm |
| Marcus, sieben Bremsphasen, Hang: größtes Schweben | 4,2 cm | 2,9 cm |
| Junge: Sohle tiefer als 2,5 cm im Boden, alle Abschnitte und Phasen | 0 Proben, max. 0,01 cm | 0 Proben, max. 0,01 cm |
| Marcus: größte Durchdringung, alle Abschnitte und Phasen | 0,95 cm | 1,22 cm (Grenze 2,5 cm) |

Kein Rückfall bei der Durchdringung des Jungen. Außerhalb des Bremsens (Gehen, Joggen, 90°-Wende, Kehrtwende,
Hang) sind alle Kennwerte des Jungen gegenüber `7a1ebf20` unverändert (größte Abweichung 0,00 cm).
Marcus' Durchdringung nach der Kehrtwende steigt um 0,7 cm, weil sein Fuß jetzt aufsetzt statt in der Luft zu
stehen.

## Ursachen und Änderung

1. **Phasenübernahme Jog → Gehen** (`village_person.gd::_brake_carry_phase`, `_contact_stance`): Der Jog hat
   eine Flugphase, das Gehen eine Doppelstütze. Die Phase wurde unverändert übernommen; ein gerade abhebender
   Fuß galt danach als belasteter Standfuß. Die Gangereignisse werden je Halbzyklus abgebildet (Jog-Stütze auf
   Geh-Stütze, Jog-Flug auf Geh-Abdruck) – jetzt für jede Figurenfamilie mit ihren eigenen Stützanteilen.
2. **Füße in der Luft beim Gangwechsel** (`character_motion.gd`, `_crossfade_airborne`): Ein Fuß, der beim
   Wechsel in der Luft war, wird bis zum Ende der Überblendung nicht als Kontakt geführt und landet, statt in
   der Luft „festgehalten" zu werden. Gilt nun auch für Marcus und Bewohner (`settle_npc_landing`).
3. **Doppelter Geländeversatz in der Überblendung** (`_terrain_target`): Der getragene Anteil wird abgezogen
   und klingt mit der Überblendung aus.
4. **Körperabsenkung beim Stehenbleiben** (`probe_terrain`): Der landende Fuß geht gleitend in die
   Bodenreferenz ein.
5. **Entlasten beim Ausrollen** (`_rolling_foot_target`): Die Entlastung gibt die Sohle an den aufgenommenen
   Abdruck zurück. Wer zum Stehen kommt, bleibt aber auf diesem Fuß; die Entlastung ist deshalb an die
   Körpergeschwindigkeit gebunden (`_world_speed`), und der Halt, den ein Gangwechsel unter einer stehenden
   Sohle hinterlässt, löst sich erst im Schwung (`_gait_change_hold`). Im durchlaufenden Schritt bleibt der
   aufgenommene Abdruck unverändert.

Ein Zwischenstand von Punkt 5 ohne die Bindung an den Gangwechsel senkte die Bremsdrift genauso, ließ aber die
Sohle im normalen Gehen und Joggen stärker wandern (Ebene Joggen 2,3 → 4,6 cm). Er wurde verworfen; die neue
Regel unten hält genau diesen Rückfall jetzt auf.

## Pflichtprüfung

`tools/ci/valdora_gait_contact_gate.py` fährt alle sieben Bremsphasen und lässt nicht durch:

- Script-Fehler oder fehlenden Bericht,
- eine Sohle tiefer als 2,5 cm im Boden (Regel im Test),
- im Abschnitt „brake": belastete Sohle wandert mehr als 6 cm oder steht mehr als 5 cm über dem Boden,
- **Identität:** Spieler ist nicht `hero_meshy_italia_civil_0.glb` mit 35 Gelenken und dokumentierter
  Prüfsumme, Marcus ist nicht `marcus_quality_0.glb` mit 17 Gelenken, oder beide teilen ein Modell,
- **jeder Abschnitt:** belastete Sohle wandert mehr als 6 cm, oder Drift bzw. Schweben fallen um mehr als 1 cm
  hinter den festgehaltenen Stand `tools/ci/valdora_gait_contact_baseline.json` zurück.

Einbindung: GitHub `.github/workflows/valdora-gait-contact-gate.yml` (Pull Requests auf
`integration/valdora-zero-20261202`), GitLab `.gitlab/ci/valdora-gait-contact.yml` (Merge Requests).

Lokal: Junge und Marcus 7/7 Phasen bestanden. Negativproben: Figurenskripte von `91a257eb` – 7/7 Phasen
fehlgeschlagen; verworfener Zwischenstand – 4 Rückfälle gemeldet; gefälschte Berichte (Marcus als Spieler,
fremdes Mesh, fehlende Figur) – blockiert.

**Nicht ausgeführt:** GitHub Actions (alle Läufe enden nach Sekunden mit „The job was not started because your
account is locked due to a billing issue"), der GitLab-Job (kein GitLab-Zugang in dieser Sitzung, nur
YAML-Syntax geprüft) und `tools/ci/valdora_gait_contact_stage.sh` als Ganzes. Die CI baut die Jugendfigur mit
anderer Numerikversion (`07d132ff…` statt `c2937c04…`); ob die Toleranz von 1 cm dort reicht, ist unbelegt.

## Sichtprüfung im Renderer

`valdora_gait_comparison.gd --frames-dir=<leer> --frame-plan=stop` nimmt das Abbremsen aus Seitenansicht,
Fußnähe und Spielkamera auf (30 Bilder/s, 960 × 540). Die Messwerte dieser Läufe sind identisch mit den
Headless-Werten. Befund:

- Vorher: langer, rutschender Ausfallschritt. Nachher: kein Rutschen und kein Schweben mehr sichtbar.
- **Offen:** Der Halt wirkt kurz und steif – vom Jog in den Stand in rund 0,35 s, ohne eigene Bremsschritte.
  Dafür fehlt ein Stopp-Clip. Im bereits gepinnten ACCAD-Archiv liegt `Male2_C2_RunToStand.bvh` ungenutzt;
  seine Aufnahme ändert die gepinnten Prüfsummen der Jugendfigur und braucht deshalb eine Freigabe.
- Die Spielkamera ist auf der Hangstrecke großteils von Laub verdeckt (der Test hält die Kamera bei Gier 0).

Die Aufnahmen zeigen das private Jugendmodell und liegen nicht im Repository.

## Regression

Bestanden: `village_foot_lock_test` (mit und ohne `--civil`), `terrain_foot_normal_test`,
`youth_authored_support_test` (338), `youth_mocap_test`, `evolution_locomotion_test` (49),
`locomotion_phase_test`, `unmet_companion_ground_test` (8), `village_collision_test`,
`companion_turn_motion_test`, `companion_follow_test`, `meshy_owner_story_test` (207),
`i03_player_reverse_cut_test` (9/9). `locomotion_regression_test` endet weiter gewollt mit Exit 1
(Kampagnensperre).

Mit und ohne Änderung gleich fehlgeschlagen, nicht Teil dieses Auftrags: `formation_stride_contact_test`,
`core_gait_calibration_test`, `soldier_gait_test` (Zeitüberschreitung), `valdora_npc_gait_test` (Exit 2 ohne
Ausgabe).

## Offen

- Stopp-Clip für natürliche Bremsschritte (siehe Sichtprüfung).
- Treppen, Sprint und LOD1 wurden nicht vermessen.
- Kehrtwende: 5,1 cm Sohlendrift beim Jungen, 6,1 cm Schweben bei Marcus – unverändert, unter den Grenzen,
  aber die größten Restwerte der Strecke.
- Julia und Silvanus fehlen weiterhin; die Kampagne bleibt gesperrt (`main.gd::_start_cast_problem`).
