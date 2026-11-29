# CC0-Ausgangsmaterialien und vorhandene Produktionswerkzeuge

## Lieferumfang

Arbeitsbasis `16b861e585cfbf58fa4e74da0ebf6637a2ac49cd`, direkter Nachfolger von
`3576665fefbc41c9dc0691deab655c161b17dd3d`. Der neue Basisfix zur nativen
Vertex-Color-Neuimportprüfung bleibt erhalten. Eigener Branch:
`feature/cc0-source-foundation-20261129`. Kein Main-Merge und keine APK-Freigabe.

Die früher nur genannten CC0-Materialquellen sind jetzt konkret bezogen und
angeschlossen: Forest Floor, Rock01 und Fine Grained Wood von Poly Haven.
Zwölf echte 1K-PNGs (Albedo, Normal, ORM und Land-Relief je Familie), native
Importdateien mit Mipmaps, Quellen-/Ableitungshashes und Autorenangaben liegen
unter `prototype/assets/cc0_foundation/`. Die unveränderten 2K-Originale und das
4K-HDRI bleiben getrennte Authoring-Quellen. Materialbilder sind keine fertigen
Gebäude, Figuren oder Karten.

`stage_materials.py` prüft die tatsächlichen Originalbytes und ruft den
vorhandenen `prepare_pbr.py` auf. Reale Quellenbefunde wurden behandelt:
Rock01-Roughness ist 16-bit und darf nicht über RGB-Konvertierung auf Weiß
geclippt werden; Holz enthält geringfügige Alphaabweichungen. Die dokumentierte
Opaque-Policy und lineare beziehungsweise sRGB-Verarbeitung erhalten diese
Informationen nachvollziehbar. Kein AO wird aus Albedo erfunden.

## Tatsächlicher Anschluss

Der normale Projektstart wählt die CC0-Quelle über
`imperathen/art/terrain_material_source="cc0"`. Der vorhandene LandSurface-Owner
versorgt damit Dorfgrund, regionales Gelände und Geröll; gemeinsame
Wiederholungsskala und der bestehende RG-Normal/B-Roughness-Vertrag bleiben
konsistent. Die Holzoberfläche ist eine nutzbare Materialbank und Bestandteil
der ausführbaren Prüfszene. Platzierte Gebäude werden nicht ersetzt.

`--authored-terrain-materials` beziehungsweise der Projektwert `"authored"`
stellt die bisherige Auswahl her. Ein fehlender kompletter Quellenbestand
führt zur bisherigen Auswahl. Keine neue Terrain3D-Abhängigkeit, kein zweiter
Terrain-, Kollisions-, Jahreszeiten-, Save- oder Gameplay-Owner.

Die drei Exportpresets enthalten jetzt ausdrücklich Catalog und
Familienmanifeste. Dieser Schritt ist erforderlich: dynamisch gelesene JSONs
sind nicht automatisch exportierte Ressourcen. Ein echter Datenpackexport
mit anschließendem Boot aus einem leeren Verzeichnis prüft den Zugriff ohne
Quelldateien. Die unveränderte VRAM-/Half-Paketlogik wählt alle zwölf neuen
Texturen; nur `normal.png` ist eine Normalmap. Die blaue Roughness des
`terrain_relief.png` wird nicht durch Normalmap-Behandlung entfernt.

## Ausführung und Qualitätsnachweise

- Fünf gezielte Adapterregressionen: 16-bit-Roughness, lineares Albedo-Resize,
  abgewiesene Quellmanipulation, falsche Daten-Gammakennung, transparente Eingabe.
- 27 bestehende PBR-/UV-Regressionen erneut ausgeführt.
- 63 echte Godot-Ressourcen-/LandSurface-Prüfungen mit Import, Pixelprüfung,
  Mipmaps, Materialkanälen, Metern pro Wiederholung, Standardauswahl und Rückwahl.
- Derselbe Ressourcentest zusätzlich aus dem tatsächlich exportierten Datenpack.
- Echter 1600 × 900 Compatibility-Framebuffer, Mesa llvmpipe; gleiche Szene
  zusätzlich ohne Materialtexturen aufgenommen und quantitativ verglichen.
- Architekturindex regeneriert; 14 Generatorprüfungen und Aktualitätsprüfung.

Die ausführlichen finalen Berichte enthalten Quellrevision, konkrete Dateihashes,
Dirty-Status, Renderer und Bildhash. Zwischenläufe mit uncommittetem Arbeitsbaum
sind ausdrücklich keine endgültige Revisionsfreigabe. Der erste Xorg-Lauf konnte
wegen nicht verfügbarer Unix-Sockets kein Bild erstellen. Der erfolgreiche
TCP-Lauf verwendete einen temporären MIT-Cookie und beendete seinen eigenen
Server; keine Zugangssperre wurde ausgeschaltet.

Die vorher körnige Fernansicht war ein realer Importbefund: dynamisch geladene
PNGs besaßen zunächst keine Mipmaps. Native Importdateien, Reimport und echte
Mipkettenprüfung beheben dies. Die technische Boden-Prüfgeometrie trägt dieselben
schwarzen Blendgewichte wie offenes regionales Gelände; das implizite Weiß eines
Standard-PlaneMesh würde fälschlich volle Strauch-/Felsgewichte anfordern.

## Drei getrennte simulierte Prüfschritte

**Godot Architect:** vorhandene Shader- und Materialbesitzer erweitert;
Quellbank und Importvertrag an bestehende Pipeline gebunden. Streaming,
WorldModel, CharacterCore und Ausrüstung unverändert.

**Bug-Hunter/QA:** 16-bit-Clipping, Near-Opaque-Alpha, fehlende Mipmaps, falscher
Normalmap-Typ für Relief, fehlender JSON-Export und implizite weiße
Terrain-Blendgewichte als konkrete Risiken geprüft beziehungsweise behoben.

**Lead Integrator:** tatsächliche Engineausführung, sichtbarer
Framebuffervergleich, isolierter Datenpackboot, Quellen-/Diffkontrolle und
Revisionspaket. Diese Rollenprüfung ist simuliert; reale Engineprüfungen sind
die separat protokollierten Prozesse.

## Zusätzliche Authoring-Werkzeuge

`tools/art/authoring_tools/` enthält die gepinnten MPFB-/OIDN-Werkzeuge und
Nachweise des zuständigen Agents. MPFB 2.0.18 registrierte sich unter Blender
4.3.2 in vollständig isolierten Benutzerpfaden und erzeugte ein echtes
Basismenschen-Mesh. Das ist kein fertig geriggter oder historisch freigegebener
NPC. OIDN ist eine lokale Authoring-Hilfe; keine neue Spiel-Laufzeitabhängigkeit.

## Offene Freigaben

Keine vollständige Dorfkampagne, keine Android-Installation, keine physische
GPU-/FPS-/Thermalmessung, keine AAA-Sichtfreigabe und keine neue Gesamt-APK.
Biomverteilung, Landschaftsmodellierung, Vegetation und Lichtgestaltung brauchen
weiteres Art Direction. Der technische Schauraum ist mit Prüfgeometrie beschriftet.
Das echte georeferenzierte Gelände-Ausgangspaket ist eine separate Lieferung;
es ersetzt nicht ungeprüft Valdora oder den bestehenden 32-km-Streamingplan.

Die Arbeitsumgebung wurde während der Sitzung zurückgesetzt. Die Quellen und
1K-Ableitungen wurden danach erneut aufgebaut, im beständigen Arbeitsraum
committet und neu geprüft. Der GitHub-Push wurde von automatischer
Freigabeprüfung abgewiesen; kein Remote-Push wird deshalb als abgeschlossen
ausgegeben. Lokales Revisionspaket und Binärpatch ermöglichen eine konkrete
Prüfung vor einer späteren Veröffentlichung.
