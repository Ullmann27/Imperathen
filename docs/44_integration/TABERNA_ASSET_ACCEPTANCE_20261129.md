# Taberna und Props: ergänzende Asset-Prüfung vom 29.11.2026

## Beitrag und Integrationsgrundlage

Dieser Beitrag unterstützt die vorhandene Entwicklung durch eine abgegrenzte
Export- und Durchgangskorrektur. Es wurde keine weitere Agent-Pipeline angelegt.

- Repository: `Ullmann27/Imperathen`.
- Basis: PR #219, `feature/valdora-taberna01-asset-pipeline-20261129`,
  `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01`.
- Eigener Branch: `fix/aeterna-support-validation-20261129`.
- Taberna-Quelle: Atelier `caa4fa14-3e9d-450a-a197-c2e975a8ec5a`, Revision 2.
- Prop-Quelle: Atelier `1ad53efa-cbd7-424c-88b0-12e62165db35`, Revision 7.
- Godot: `4.7.2.stable.official.ed1daf0bf`, Headless-Editorimport und Physikprüfung.
- Diagnosebilder: Blender 4.3.2, Cycles CPU, tatsächliche GLB-Geometrie.

Die Originalexporte, Blender-Ateliers und vorhandenen Generatoren wurden nicht
überschrieben. Es wurden keine Laufzeitdateien unter `prototype/` geändert.

## Nachgewiesene Probleme

Die heruntergeladenen Gesamtszenenexporte enthielten Studioobjekte: drei Kameras
und vier Lichter bei der Taberna sowie eine Kamera und drei Lichter bei den Props.
Der bestehende statische Validator wies beide Dateien wegen der erforderlichen
Erweiterung `KHR_lights_punctual` ab. Die Lösung entfernt diese Komponenten aus
neuen Produktionskopien; das bestehende Qualitätsgate bleibt unverändert.

Nach der Bereinigung zeigte die tatsächliche Godot-Physikprüfung sieben blockierte
Türspuren: alle drei Spuren am Hintereingang, die linke Spur des Gästezimmers A
und alle drei Spuren des Gästezimmers B. Die bisherige Öffnungsprüfung über
Türprüflinien erfasste diese Möbelbehinderungen nicht ausreichend.

## Korrektur

`tools/art/export_static_atelier.py` erzeugt eine geprüfte Produktionskopie und
entfernt ausschließlich die Studio-Komponenten. Die Taberna-Korrektur wird mit
`tools/art/valdora_taberna01/clearance_layout.json` ausdrücklich zugeschaltet und
verlangt den exakten ursprünglichen Quellhash.

| Zusammengehörige Baugruppen | Anzahl | Verschiebung in glTF-/Godot-Metern |
|---|---:|---|
| Herd einschließlich zugehörigem Zubehör | 7 | Z +0,92 |
| Wasserfass der Küche | 1 | Z +0,30 |
| Bett A mit Decke | 2 | X −0,20 |
| Bett B mit Decke | 2 | X −0,24 |
| Tisch 02 mit Aufbauten und beiden Bänken | 9 | X −0,80 |
| **Gesamt** | **21** | Ausschließlich Translationen |

Die vollständigen ursprünglichen und neuen Transformationen stehen in
[`taberna/export.json`](evidence/asset_acceptance_20261129/taberna/export.json).
Mesh-, Material-, Textur- und BIN-Daten bleiben unverändert. Die vorhandene
Blender-Geometriequelle erzeugt weiterhin ihren bisherigen Grundriss; für den
korrigierten Kandidaten ist der dokumentierte Export mit Layoutprofil erforderlich.

## Tatsächlich ausgeführte Prüfungen

| Prüfung | Vorher | Korrigierter Kandidat |
|---|---:|---:|
| Taberna: freie Türspuren | 8 / 15 | **15 / 15** |
| Gegenproben an geschlossenen Wänden | 3 / 3 korrekt blockiert | **3 / 3 korrekt blockiert** |
| Taberna: Mesh-Instanzen / Surfaces / Dreiecke | 116 / 146 / 75.818 | **116 / 146 / 75.818** |
| Taberna: Materialien / dekodierte Texturen | 18 / 54 | **18 / 54** |
| Props: Mesh-Instanzen / Surfaces / Dreiecke | 16 / 16 / 15.124 | **16 / 16 / 15.124** |
| Props: Materialien / dekodierte Texturen | 16 / 48 | **16 / 48** |
| Kameras / Lichter in beiden Produktionskopien | Studioobjekte im Quell-GLB | **0 / 0** |
| Python-Regressionstests | Neue Testreihe | **18 bestanden** |

Alle 18 Physikproben sind vor und nach der Korrektur identisch. Die Kapsel ist
0,58 m breit und 1,78 m hoch, Mittelpunkt Y = 1,05 m; geprüft werden drei seitlich
versetzte Spuren pro Tür. Start- und Endüberlappungen sowie der Sweep werden
ausgewertet. Temporäre Dreieckskollisionen werden aus allen 116 importierten
Mesh-Instanzen erzeugt. Die Unterkante der Kapsel liegt 1 cm über der 15-cm-Schwelle.
Diese Prüfung weist lokale Durchgangsgeometrie nach, nicht deren Überwindung durch
den tatsächlichen CharacterCore oder eine vollständig begehbare Navigationskarte.

Der bestehende Prop-Shader wurde als Shader-Resource geladen und geparst. Alle
14 Uniforms wurden gelesen, einschließlich der drei geprüften PBR-Sampler.
Die letzte Erweiterung der Testdatei ergänzt nur diese Shader-Pflichtprüfung;
die Physikprüfung des aufbewahrten Vorher-Berichts ist identisch. Die Headless-
Umgebung liefert keinen GPU-Rendernachweis. Der Versuch eines separaten
grafischen X-Servers scheiterte am Öffnen der Display-Sockets. Entsprechend wird
keine GPU-, FPS-, Temperatur- oder Gerätefreigabe behauptet.

Die 18 Python-Tests prüfen unter anderem Indexkorrektur, Elterntransformationen,
Markererhalt, Abweisung ungeeigneter Szenen, unveränderte Quelldaten,
hashgebundene Layoutänderungen, exklusives Schreiben einschließlich konkurrierender
Schreibversuche und Symlinks sowie das Erkennen von Engine-Fehlern trotz Exit-Code 0.

## Dateien und Hashes

| Datei | SHA-256 |
|---|---|
| Ursprüngliche `taberna_r2.glb` | `5117c29832c2ca34ca7ac696f33deca8b57726b97fc8130b7141c1f2debf97b6` |
| Taberna ohne Studioobjekte, ursprüngliches Layout | `560f0c8e4fac4fa09d1ea16ef265e6fe81f3dd44013dbbdff65ffd642a06094c` |
| **`valdora_taberna_01_clearance.glb`** | `1a857237fb733876012d98567e31687ad4cf782d064d313c0968857a042d813f` |
| Ursprüngliche `props_r7.glb` | `b27aa9660c8da361f36d7597beec8956314ef5f2d01ad0142a87b0e06caf9a53` |
| **`valdora_props_r7.glb`** | `455c0ef1c12985be275e9f8fe2f1cbd49a72cb12a7db20a72cbfbb89e0e7748a` |

Die beiden Kandidaten umfassen 26.343.116 und 83.766.936 Bytes. Die GLBs werden
als separates Asset-Paket bereitgestellt; im Git-Beitrag liegen Quellcode,
Layoutprofile, Prüfberichte und Logs. Das Paket enthält keine privaten Figuren-
oder Fremdprojektdateien. Die Prop-GLB bleibt eine Atelier-Sammelszene und ist
nicht mit 16 fertig integrierten Smart Objects gleichzusetzen.

## Nachweisverzeichnis

Unter [`evidence/asset_acceptance_20261129/`](evidence/asset_acceptance_20261129/):

- `original/`: Ablehnung der beiden unveränderten Gesamtszenen durch den statischen Validator.
- `baseline/`: bereinigter ursprünglicher Taberna-Export und sieben tatsächliche Physikfehler.
- `taberna/`: korrigierter Export, statische Prüfung, Editorimport und 18 bestandene Physikproben.
- `props/`: bereinigter Export, statische Prüfung und tatsächlicher Godot-Import.
- `unit_tests.log`: ausgeführte 18 Python-Regressionstests.
- `architecture_checks.log`: vorgeschriebene Indexerzeugung, Generatorprüfung und Aktualitätsprüfung.

Die vollständigen Wiederholungsbefehle stehen in
[`tools/art/asset_acceptance/README.md`](../../tools/art/asset_acceptance/README.md).

## Drei getrennte Review-Schritte

Diese Schritte sind dokumentierte Reviews dieses Beitrags; sie behaupten keine
zusätzlichen unabhängigen Agents.

1. **Godot Architect:** Nur statische Export- und isolierte Prüfwerkzeuge ergänzt.
   Keine neuen Laufzeitautoritäten, Autoloads, Node-Pfade oder Gameplay-Signale.
   WorldModel, CharacterCore, EquipmentComponent, MeleeCore, CombatFormula und
   RenderProfile bleiben unverändert. Explizite Marker und Elterntransformationen
   werden vom Exporter erhalten.
2. **Bug Hunter / QA:** Quellschutz und Layoutbindung durch Python-Tests geprüft;
   tatsächlicher Godot-Import mit Material-/Texturprüfung; blockierte Türspuren
   gefunden und mit unveränderten Gegenproben korrigiert. Keine Behauptung einer
   Android-, Shader-GPU- oder vollständigen Navigationsabnahme.
3. **Lead Integrator:** Isolierter Fix-Branch auf PR #219, Diff und vorgeschriebener
   Architekturindex geprüft, Nachweise und DEV_LOG ergänzt. Übergabe als Draft-PR
   und separates Asset-Paket. Kein Merge nach `main`.

## Nächster konkreter Integrationsschritt

Im bestehenden Entwicklungszweig den Beitrag übernehmen und die korrigierte
Taberna in eine kontrollierte Godot-Prüfszene mit der echten CharacterCore-Kapsel,
Produktionskollision und Kamera einbinden. Dort Schwellen, beidseitige Türpassage,
NavMesh-Erreichbarkeit aller Räume und Interaktionen prüfen. Erst anschließend
folgen Render-/LOD-/Streaming- und Fold7-GPU-/Temperaturmessungen. Die ergänzende
Asset-Prüfung greift den laufenden Charakter-, Schmiede- und Kampfaufgaben nicht vor.
