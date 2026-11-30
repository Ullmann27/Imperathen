# Blender-Verbindung und Fabrica 01 R4 – 30.11.2026

Basis: `e5e1ae6b356655cd76c1e8cfd09aa74cb9b923eb`,
`integration/nullstand-four-chats-20261129`. Isolierter Aufgabenbranch:
`feature/imperathen-blender-production-20261130`.

## Tatsächliche Verbindung

Blender 4.3.2 und Godot 4.7.2 sind in der lokalen Linux-Ausführungsumgebung
vorhanden. Die Original-ZIP **Continuum KI Blender Bridge v0.2.0** wurde aus der
beauftragten Drive-Quelle geladen und anhand des SHA256
`5e566485bbf401e100f63847d67d72597988d507daa4690c963cce9c60d9e139`
identifiziert. Installation in einer eigenen Blender-Konfiguration; keine
bestehenden globalen Einstellungen überschrieben.

Der unveränderte Operator `continuum_ai.fetch_chatgpt_job` lud tatsächlich
`continuum-deep-command-20261114-01` von `Ullmann27/device-ai`, Branch
`chatgpt/blender-bridge-20261114`. Ergebnis: 25 Einträge wurden zu 109 echten
Blender-Objekten einschließlich 96 Meshes. Zweites Laden erzeugte nichts
zusätzlich. Nachweis: [Originalprüfung](evidence/blender_production_20261130/original_bridge_report.json).

Die Originalvalidierung akzeptiert nur Continuum, LUMO und Demo. Daher ergänzt
`tools/art/blender_bridge/` einen eigenen IMPERATHEN-Datenkanal mit eigener
Erweiterung v0.3.0. Originalinbox und Originalerweiterung bleiben unverändert.
Die acht einfachen Objekttypen sind im README benannt; komplexe Produktion
erfolgt über geprüftes lokales `bpy`, nicht über JSON-Codeausführung.

Der neue Live-Auftrag `imperathen-bridge-proof-20261130-01` liegt auf diesem
Branch in `tools/art/blender_bridge/jobs/current.json`. Er wurde über die
autorisierte GitHub-Verbindung veröffentlicht, vom installierten Operator
heruntergeladen und tatsächlich gebaut: fünf Tischbauteile und ein Licht.
Downloadhash, Positionen, echte Meshes, Duplikatschutz, ID-Kollision sowie
Ablehnung fremder Projekte, unbekannter Typen und übergroßer Aufträge wurden
geprüft. BLEND erneut geöffnet, GLB erneut importiert, echter Cycles-Render.
[Prüfbericht](evidence/blender_production_20261130/bridge_report.json).

Der normale Git-CLI-Schreibzugriff hatte keine Anmeldung. Die bereits
autorisierte GitHub-App schrieb den eigenen Branch erfolgreich; keine neuen
Zugangsdaten angefordert und keine Schlüssel in Dateien gespeichert.
GitHub-Lesezugriff benötigt für diesen öffentlichen Datenkanal keinen Token.
30-Sekunden-Automatik ist opt-in; es wird kein dauerhaft laufender Dienst
behauptet. Die Android-Blender-App des Nutzers wurde nicht erreicht oder
ferngesteuert. Ihr Wechsel zum neuen Projektkanal benötigt die Installation
der bereitgestellten IMPERATHEN-Erweiterung.

## Erster belegter offener Produktionsauftrag

Der vorherige SESSION_HANDOFF benennt die Materialpolitur an Taberna/Fabrica
als nächsten Asset-Schritt. Bearbeitet wurde die bereits vollständig gebaute
Fabrica 01, nicht ein neues Ersatzgebäude. Die vorhandene R3-Quelle besitzt
SHA256 `a67d8fe67c26d8c75939ad6bce459399a736376627810816f3c417f0c47b57a8`;
das vollständige Ursprungspaket wurde mit SHA256 und ZIP-CRC geprüft.

35 Baugruppen erhalten die vorhandene Poly-Haven-Holztextur „Fine Grained
Wood“ von Rob Tuytel, CC0. Quelle und Lizenz wurden beim Herausgeber geprüft:
https://polyhaven.com/a/fine_grained_wood und https://polyhaven.com/license.
Keine neue kostenpflichtige Generierung. Die Holzart ist durch die Quelle
nicht zertifiziert; die bestehenden FAB_oak-Materialnamen bleiben kompatibel.

Der neue Herstellungsweg richtet Fasern an den vorhandenen Bauteilen aus,
verwendet 0,6 m pro Wiederholung und rotiert Tangentennormalen zusammen mit
den Karten. Eine dokumentierte lineare Farbableitung erhält natürliche
Abnutzung. Bestehende Vertexmasken bleiben bytegleich. Die vorhandene
Geometrie, Hierarchie, Marker, Shape Keys und Actions wurden nicht umgebaut.

Der erste Exportguard fand minimale Rotationsabweichungen beim bisherigen
Einzelexport durch Matrixzerlegung. Die neue Hülle restauriert die exakten
ursprünglichen Transformationskanäle; der strenge Vergleich bleibt aktiv.
Fehlerlog und Vorher-/Nachherdiagnose bleiben im Evidenzordner, der endgültige
Datei-Readback bestätigt vollständige Übereinstimmung der Quellstrukturen.

## Tatsächliche Dateien und Prüfungen

| Ergebnis | Nachweis |
| --- | --- |
| Haupt-GLB | `3f0693b5186000fc8c326d830f0150415cb83900d537e243ac27a12358188c31` |
| Bearbeitbare BLEND-Datei | `b1156b1fe17147ba26350ecdffe5086971a3373ee16bf766ebd105aab8bb4590` |
| Geometrie | 82 Meshes, 113 Surfaces, 67.267 Dreiecke, 24 Materialien |
| Blender-Authoring | 29 bestehende Prüfungen bestanden |
| Erneutes Einlesen | BLEND plus zehn GLBs; acht Werkzeug-Griffverträge bestätigt |
| Blasebalg nach GLB-Import | Zwei tatsächliche Formveränderungen, je 0,252442694 m; Zyklusrückkehrfehler 0 m |
| Gebäudegrenzen nach GLB-Import | Höchste Abweichung 0,000000477 m |
| Godot 4.7.2 | 558 Import-/Physikchecks, 251 Renderchecks; null Fehler |
| Blender-Ansichten | Fünf tatsächliche Cycles-CPU-Bilder, 1600 × 1200, 96 Samples, AgX, 50 mm, f/11, 5500 K |
| Engine-Bilder | gl_compatibility, X11/Mesa llvmpipe; eigener authentifizierter temporärer Xorg-Prozess beendet |

Die Hauptgebäudedatei ist wie zuvor statisch. Acht Werkzeuge und der animierte
Doppelblasebalg werden zusätzlich als eigene GLBs geliefert. Die echte
Godot-Prüfung verwendet den vorhandenen linearen Vertexfarbadapter;
WorldModel, CharacterCore, EquipmentComponent, CombatActions, MeleeCore,
CombatFormula und RenderProfile behalten ihre Zuständigkeiten.

- [BLEND](https://drive.google.com/file/d/1s1t9xwdEr9sfe3bmUTx2rX6yvBpgHVXd/view)
- [GLB](https://drive.google.com/file/d/1om9LLfBJ3Pdh8shGdMzaKb8QbO4dmtea/view)
- [Vollständiges Produktionspaket](https://drive.google.com/file/d/18-dXXIabO0mZliEdpG9zaAbKadyPR8RB/view)
- [Projektordner](https://drive.google.com/drive/folders/1zF5SVh2-spihKgTEIssEgaj8K7Qgyods)
- [Readback](evidence/blender_production_20261130/readback_report.json)
- [Godot-Import/Physik](evidence/blender_production_20261130/godot_engine_report.json)
- [Godot-Rendering](evidence/blender_production_20261130/godot_render_report.json)
- [Abnahmegrenzen](evidence/blender_production_20261130/acceptance_report.json)

## Simulierte Prüfperspektiven desselben Durchlaufs

**Godot Architect:** Kein neues Runtime-Skript, Autoload oder Spielzustand.
Original-IDs, Geometrie, Griffmarker, Animationsautorität und vorhandener
Materialadapter bleiben erhalten. Der separate Browser-/JSON-Kanal ist ein
Authoringwerkzeug. Kein Ersatz platzierter Weltgebäude.

**Bug-Hunter/QA:** Tatsächliche Blender- und Engineausführung, eingebettete
Texturen, PBR-/ORM-Vertrag, Faserrichtung, Originalhashschutz, wieder geladene
Exportdateien und Animation geprüft. Export-Rundungsänderung reproduziert und
behoben. Dunkle Engine-Innenansicht und weitere Materialbefunde bleiben offen.

**Lead Integrator:** Eigener Branch auf der angegebenen gemeinsamen Basis;
Quellen und ausführbare Wiederholungsbefehle im Repository. Keine vermischten
Continuum-Spielobjekte, API-Schlüssel, private Figuren oder Binärassets im
öffentlichen Quelldiff. Kein Main-Merge und keine APK-Freigabe.

Diese Perspektiven sind keine unabhängigen Agentenreviews. Die aktuellen
Prüfungen stammen aus realen Programmläufen und ihren gespeicherten Logs.

## Offen / nächster ausführbarer Schritt

Draft-PR [#224](https://github.com/Ullmann27/Imperathen/pull/224) enthält diesen
Durchlauf. Die automatischen GitHub-Jobs `local-checks` und `Seven GLB assets
(static contract)` starten wegen einer kontoseitigen Runner-Sperre nicht;
beide haben null ausgeführte Schritte. Die Check-Annotationen benennen die
Kontoursache. Es gibt deshalb keinen behaupteten grünen GitHub-Actions-Lauf.
Der getrennte Gitar-Check ist erfolgreich. Die oben genannten Blender-/Godot-
Nachweise stammen vollständig aus tatsächlich ausgeführten lokalen Programmen.

Die Holzrevision ist geprüft. Finale visuelle Gebäudefreigabe bleibt offen:
Boden-/Steinwiederholungen, schematische Putzrisse und Ton-/Metalloberflächen
benötigen den nächsten isolierten Politurabschnitt. Danach jeweils neue
Exporte und eigene technische/visuelle Nachweise. Zusätzlich bleiben
historische Detailabnahme für 58 v. Chr., LOD, Smart Objects, eigentliche
Weltplatzierung und Android-/Thermalprüfung offen. Bestehende gemeinsame
APK-Arbeiten sind damit weder ersetzt noch für abgeschlossen erklärt.
