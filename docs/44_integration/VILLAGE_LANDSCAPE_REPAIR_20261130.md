# Valdora: Landschaftskorrektur und notwendiger Grid-Neubau

## Ergebnis und Abgrenzung

Die zwei im unveränderten Dorf-Landschaftstest gefundenen Wegüberschneidungen sind korrigiert. Script und Shader verwenden dieselbe geglättete Westspur. Die vorhandenen nativen Gruppen `landscape` und `village_landscape` bestehen; anschließend wurde das abhängige Wegeraster mit dem unveränderten regulären Baker neu erzeugt. Der vollständige vorhandene `authored_workplaces`-Test besteht auf genau diesem neuen Raster mit **2.477 Checks und 0 Fehlern**.

Das sind gezielte tatsächliche Godot-Prüfungen der Korrektur. Der vollständige GitLab-Lauf auf `f63fec7e14ee73ae656d6b585795e4df6bbb094f` bleibt fehlgeschlagen. Die später erzeugte Gridversion hat keinen neuen vollständigen CI-, Motion-, Sicht-, Geräte- oder APK-PASS.

## Ursache und Produktionsänderung

[Pipeline 3130493428](https://gitlab.com/Ullmann27/Imperathen/-/pipelines/3130493428), [Buildjob 18474714739](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18474714739), meldete zwei reservierte Wegpunkte unter 760 Proben. Beide liegen auf der Westspur: `(-36, 3.9365234375)` und `(-38, 3.9520065784454346)`. Sie überschneiden die neu reservierten trockenen Workplace-Zuwegungen einschließlich des unveränderten Testabstands von 1 m. Keiner der Punkte liegt in einem Gebäudegrundriss.

Die gemeinsame Westkurve erhält zwischen x = −33,5 und −58 eine glatte südliche Ausbuchtung. Die maximale Verschiebung beträgt 3,2 m. Brückenanschluss, ursprüngliche Kurve außerhalb dieses Abschnitts, Spurbreite von 4,8 m und die drei anderen Landschaftswege bleiben erhalten. `valdora_land.gdshaderinc` verwendet dieselbe Formel wie `valdora_land.gd`. Reservierungen, Testquellen, Qualitätsgrenzen, Brücke, ursprüngliche Gebäudedreiecke und Einwohner-Zuwegungen wurden dabei nicht verändert.

Die CPU-Auswertung reproduziert den Ausgangsfehler mit 2/760 und die Korrektur mit 0/760. Auch 15.200 dichtere Zentrumproben sind reservierungsfrei. Dieser Formelbeleg ist gesondert von der tatsächlichen Engineprüfung dokumentiert und ersetzt keinen GPU-Rendernachweis.

## Tatsächliche Landschaftsprüfungen

Engine: **Godot 4.7.2.stable.official.ed1daf0bf**, headless/dummy. Ausgeführt wurden die beiden vorhandenen vollständigen Testgruppen mit getrennten wegwerfbaren Save-Verzeichnissen.

| Vorhandene Prüfung | Tatsächliches Ergebnis |
|---|---|
| `landscape` | Exit 0; 0,464 s |
| `village_landscape` | Exit 0; **64 Checks / 0 Fehler**; 14,968 s |
| Reservierungsprüfung | 760 Punkte, 0 Überschneidungen |
| Physische Wegproben | 600; alle gestützt und unblockiert |
| Brückenbegehung | 614/614 Frames auf Boden |
| Bachprobe | 1.677 Punkte; maximale sichtbare Fläche/Kollision-Abweichung 0,0021 m |
| Runnerwarnungen | Keine |

Die damals geprüfte gemeinsame Quelle enthält auch die abgestimmte World-Smoke-Korrektur. Ihr kanonischer Fingerprint vor dem folgenden Grid-Neubau war `33865f87792551a913927d03f7a50a973732683d57aa4e15b984cb32a22f5016`.

## Notwendige Ableitung des Wegerasters

Die Landschaftsmaske beeinflusst die Vegetationsplatzierung. Deren statische Hindernisse auf Layer 1 werden vom vorhandenen `bake_valdora_route_grid.gd` abgefragt. Die Baumanzahl änderte sich von 2.337 auf 2.326; daraus allein wurde noch keine konkrete Gridänderung abgeleitet. Der reguläre native Neubau hat die tatsächliche Differenz bestimmt.

| Beobachtung | Ergebnis |
|---|---:|
| Hauptgrid | 237 × 197 = 46.689 Zellen |
| Geänderte Zellen | **11** |
| Gesperrt → offen | 3 |
| Offen → gesperrt | 8 |
| Gesperrte Hauptzellen nach Neubau | 5.525 |
| Beide Innenraum-Detailtiles | Bytegleich |
| Ursprung, Rasterabstände und Gebäudemanifestbindung | Unverändert |

Die elf Differenzen liegen bei x = 50,5–56 und z = 36,5–38,5. Die vorhandene Ökologie verwendet einen gemeinsamen Zufallsstrom mit platzierungsabhängigen weiteren Ziehungen. Deshalb können lokale Maskenänderungen spätere Platzierungen beeinflussen. Ein gesonderter Vorher/Nachher-Kollidervergleich wurde nicht ausgeführt; der Beleg ordnet diese Zellen keinem ungemessenen einzelnen Baum zu.

Keine Gridzelle wurde manuell verändert. Der unveränderte Baker endete nach 9,742 s mit Exit 0 und bestand seine Guards für Größe, Detailverbindungen und Außenanschlüsse. Der vorhandene `verify-workplace-bake` bestand ebenfalls. Er validiert Originaldateien, Gebäudederivate, vollständige transformierte Dreiecke und Manifestbindungen; er ist kein eigener Walkgrid-Validator.

Die Gridvalidierung liefern die Baker-Guards und der anschließend vollständig ausgeführte native `authored_workplaces`-Test:

- **2.477 Checks / 0 Fehler**, Exit 0, 47,890 s.
- Alle elf Innenräume physisch erreicht.
- Octavia und Nerva überqueren die Westbrücke; für beide ist `crossed_bridge=true` geloggt.
- Unveränderte Rückkehr-/Stop-Assertions und Wiederanschluss eines alten Spielstands bestanden.
- 78,83 m Spielerbegehung; maximal 1,474 m/s bei unverändertem Guard.
- Keine Runnerwarnungen oder Script-/Enginefehler.

## Quellbindung und Belege

Es sind genau drei produktive Landschafts-/Navigationspfade geändert:

- `prototype/scripts/world/village/valdora_land.gd`
- `prototype/scripts/world/village/valdora_land.gdshaderinc`
- `prototype/assets/world/waystation/valdora_walk_grid.json`

Die gesondert dokumentierte vierte Änderung ist `prototype/scripts/world/world_smoke.gd`.

Neuer Grid-SHA256: `a8cf38e0a66cf09297373182b5d501d3958e439f9fb3a76e348f0681e16642d1`.

Vollständiger kanonischer Fingerprint nach dem Neubau, ohne temporäre Settings: `381be062811d78e014d8a74b5320af8da2f98fe0a3cc9cfa10d0ddfbbab5392b`.

Alle erfassten Eingaben außer der ausdrücklich erzeugten Griddatei blieben während dieser Folgeprüfung stabil. Für die lokalen Prozesse wurden ausschließlich ein Worker und nicht parallele Editorimporte gesetzt, nativ zurückgelesen und die selbst angelegte Override-Datei anschließend nach Byteprüfung entfernt. UID- und Cache-Dateien wurden nicht manuell verändert.

Das vollständige Paket liegt in `evidence/gitlab_recovery_20261130/village-landscape-repair-20261130.tar.gz`. `village-landscape-repair-inventory.json` bindet das Archiv und sämtliche enthaltenen Originaldateien per Bytezahl und SHA256. Darin befinden sich die ursprünglichen Quellen, CPU-Reproduktion, vollständigen Logs, nativen Prozess- und Validierungsberichte sowie beide Gridversionen. Die ursprünglichen Übergaben sind unverändert erhalten; dieses Dokument fasst ihren finalen gemeinsamen Stand zusammen.
