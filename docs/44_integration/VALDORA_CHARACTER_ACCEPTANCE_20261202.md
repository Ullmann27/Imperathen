# Valdora, Vorspann, Arena: Stand der Charakter- und Animationsabnahme – 02.12.2026

**Fortgeschrieben in [VALDORA_CHARACTER_ACCEPTANCE_20261203.md](VALDORA_CHARACTER_ACCEPTANCE_20261203.md).**

Prüfbasis PR #260 (`qa/imperathen-valdora-playable-kuwojo` → `integration/valdora-zero-20261202`).
**Keine Freigabe.** Die Kampagne ist gesperrt, es gibt keine APK, und nichts wurde auf Android oder im Emulator
geprüft.

Spalten: **Code** = im Zweig vorhanden · **Auto** = lokal automatisiert geprüft (Headless-Linux) · **Sicht** = im
echten Godot-Renderer angesehen (GL Compatibility, Software-Rasterung unter Linux) · **Gespielt** = von Hand im
laufenden Spiel durchgespielt · **Android** = auf Gerät oder Emulator geprüft.

| Pflichtpunkt | Code | Auto | Sicht | Gespielt | Android | Stand / nächster Fix |
|---|---|---|---|---|---|---|
| Ziviler Spieler ist `hero_meshy_italia_civil_0`, getrennt vom Arena-Marcus | ja | ja (Identitätsregel der Sohlenschranke, `i03_player_reverse_cut_test` 9/9) | Teststrecke | nein | nein | An Cassias Stand nicht ansehbar, solange die Kampagne gesperrt ist |
| Julia und Silvanus: nur die freigegebenen Meshy-Originale | nein | Sperre greift (`main.gd::_start_cast_problem`) | nein | nein | nein | **Blockiert.** Die beiden Original-GLBs (31 245 824 und 30 853 144 Bytes) sind von hier nicht privat abrufbar. Nichts ersetzt, Sperre unberührt |
| Cassia: freigegebenes Modell | nein | nein | nein | nein | nein | **Blockiert.** Kein freigegebenes Modell im Projekt |
| Keine alten Spielzeugfiguren, auch nicht als Fallback (alle sichtbaren NPCs) | teilweise | nein | nein | nein | nein | Offen. Prüfung je sichtbarem NPC fehlt; Zweig `qa/imperathen-world-release-quality-gates` ist nicht integriert |
| Abbremsen: belastete Sohle bleibt am Kontaktpunkt (Junge, Marcus) | ja | ja, 7/7 Phasen | ja, Vorher/Nachher | nein | nein | Erledigt bis auf den steifen Halt: Stopp-Clip `Male2_C2_RunToStand` fehlt ([Bericht](YOUTH_BRAKE_SOLE_DRIFT_20261202.md)) |
| Stand, Anlaufen, Gehen, Joggen, 90°-Wende, Kehrtwende, Hang | ja | ja (Drift ≤ 6 cm je Abschnitt, Rückfallsperre 1 cm) | nur Abbremsen | nein | nein | Kehrtwende hat die größten Restwerte (5,1 cm Drift, 6,1 cm Schweben bei Marcus) |
| Treppen, Rennen/Sprint, LOD1 | – | nein | nein | nein | nein | Offen. Nicht vermessen |
| Kopf- und Blickführung | – | nein | nein | nein | nein | Offen. Nicht geprüft |
| Kampf- und Trefferanimationen, Arena | – | nein | nein | nein | nein | Offen. Nicht geprüft |
| Rokoko-/KinemIQ-Clips mit geprüfter Herkunft und Zuordnung | nein | nein | nein | nein | nein | Offen. In diesem Durchgang nicht verwendet |
| Hände greifen wirklich: Becher, Brunnen, Frühstück | nein | nein | nein | nein | nein | **Sperrkriterium offen.** Die Griff-Zweige (`qa/imperathen-real-cup-separation`, `…parent-thumb-*`) belegen keinen Griff und sind nicht integriert |
| Niemand läuft durch Wände oder Möbel; Häuser begehbar | teilweise | `village_collision_test` besteht | nein | nein | nein | Offen. Begehbarkeit der Häuser nicht geprüft |
| Vorspann: römische Soldaten nach denselben Regeln | nein | nein | nein | nein | nein | Offen. Der originale Kettenhemd-Soldat liegt im nicht integrierten Zweig `qa/imperathen-i00-original-mail-soldier`; die Vorspann-Aufnahmen dieses Stands zeigen keine Figuren |
| Vorspann: Fahne epochengerecht | ja | Asset-Bau und Import | ja, Vorher/Nachher im Vorspann | nein | nein | Siehe unten |
| Pflichtprüfungen in GitHub und GitLab | ja | – | – | – | – | **Nicht ausgeführt:** GitHub Actions startet keinen Job („account is locked due to a billing issue"), GitLab von hier nicht erreichbar |
| Voll-APK | nein | nein | – | – | nein | Nicht gebaut, nicht freigegeben |

## Fahne im Vorspann

Vorher: gerahmtes Tuch mit Rosette und goldenen Fransen, sauber wie ein Spielbrettteil. Nachher
(`tools/art/build_i00_vexillum.py`, `i00_vexillum.gdshader`): leinwandbindiges Leinen mit ungleichmäßiger
Krappfärbung, Ausbleichen, Faltenabrieb und Saumschmutz, handgemalter ockerfarbener Lorbeerkranz, überwendlich
genähter Saum, 72 einzelne Fransenfäden aus dem Tuchgarn, kleinere Beschläge, dünne Bindungen. Der Shader
nutzt den gebackenen Atlas statt eines prozeduralen Rahmens.

- GLB `prototype/assets/cinematic/i00_vexillum.glb`: `49ca430a…` → `abcdf4e8…`.
- Im laufenden Vorspann angesehen (Menüeintrag „Historischen Prolog anhören", `i00_terrain_capture_test.gd
  --preview-prologue`); Vergleichsbilder in
  [evidence/i00_vexillum_rework_20261202](evidence/i00_vexillum_rework_20261202/).
- Dieser Aufnahmelauf schlägt mit altem wie neuem Asset an derselben, schon vorher bestehenden Prüfung fehl
  („Actual terrain mesh below the stage is loaded").
- Römisch inspiriert, keine belegte Rekonstruktion eines bestimmten Feldzeichens.

## Was für eine Freigabe fehlt

1. Die beiden Elternmodelle privat bereitstellen und per SHA-256 prüfen; erst dann ist der Weg Vorspann →
   Frühstück → Brunnen → Cassias Stand überhaupt spielbar und ansehbar.
2. Ein freigegebenes Modell für Cassia.
3. GitHub-Abrechnungssperre aufheben, damit die Pflichtprüfungen tatsächlich laufen.
4. Bechergriff, Hände, Kollisionen, Vorspann-Soldaten, Arena: jeweils erst beheben und im Spiel ansehen, dann
   als Pflichtprüfung verankern.
5. Prüfung auf Android.
