# IMPERATHEN – articy:draft X: Aktivierung, Gesamtimport und Übergabe

**Aktualisiert: 2026-12-01.** Der Auftraggeber hat per Screenshot bestätigt, dass seine **articy:draft X single-user**-Lizenz aktiv ist und die kommerzielle Nutzung erstellter Inhalte erlaubt. **Kein Lizenzschlüssel, kein Passwort und kein Bestellbeleg werden hier veröffentlicht.**

## Der tatsächliche Produktionsstand

- Ein vollständiges, **nicht natives** articy-Quellenpaket ist aus den vier Originaldrehbuchbänden vorhanden.
- Neu zusätzlich erstellt: `IMPERATHEN_Band_1-4_Gesamtimport_2026-12-01.fdx`, **1.023.244 Bytes**, SHA-256 `b985ee46ca508972746d0f4830e355bb79f8581e6cf63e2afcd5999d5062614a`.
- Diese einzelne FDX enthält in Originalreihenfolge **3.624 XML-Paragraphen**: 113 Szenenüberschriften, 1.130 Character-Absätze, 1.130 Dialogue-Absätze und 1.251 Action-/Regie-Absätze. Alle Paragraphen wurden gegen die vier unveränderten FDX-Quellen XML-kanonisch verglichen. **Kein Beleg für erfolgreiche articy-native Importverarbeitung**, lediglich geprüfte Final-Draft-XML-Struktur.
- Das neue Quellen-/Gesamtimport-ZIP hat **374.115 Bytes** und enthält die kombinierte FDX, die vier Ursprungs-FDX, vier strukturierte JSON-Dateien sowie Quellenprüfsummen und README.
- Die alte articy-Quellenmappe bleibt erhalten; Import nur in ein neues Projekt, bestehende Flows vor einem erneuten Import auf Duplikate prüfen.
- Der aktive Single-User-Client ist laut Hersteller eine **Windows-/macOS-Anwendung**, die native Projektdatei ist `ProjectInfo.aph`. Eine Anmeldung am Webportal gibt in dieser Chat-Sandbox keinen Zugriff auf die laufende Desktop-Anwendung. **Weder Installation noch Projekterstellung, Flow-Import oder echter articy-Export sind als erfolgt bestätigt.**

## Sicherungen außerhalb des Chat-Kontexts

| Speicher | Datei / Link | Status |
| --- | --- | --- |
| Google Drive, Ordner **Imperathen Projekt Rome / Articy – Autorensicherung** | [Gesamtimport-ZIP](https://drive.google.com/file/d/1JJI5PXY8y3lZu4LF-Ni3PeCxnK79dk-p/view?usp=drivesdk) | Upload + Metadaten-Rücklesung erfolgreich |
| Google Drive, gleicher Ordner | [Einzelne Gesamt-FDX](https://drive.google.com/file/d/1m8xJvsOO6catxRPixi0G7x1Jhga77PFH/view?usp=drivesdk) | Upload + Metadaten-Rücklesung erfolgreich |
| ChatGPT-Bibliothek | `/IMPERATHEN/Articy/IMPERATHEN_Articy_Gesamtimport_2026-12-01.zip` | Erfolgreich hochgeladen |
| ChatGPT-Bibliothek | `/IMPERATHEN/Articy/IMPERATHEN_Band_1-4_Gesamtimport_2026-12-01.fdx` | Erfolgreich hochgeladen |
| Bestehender GitHub-PR | `#235` | Entwicklungslinie, **keine proprietären Vollskripte ins öffentliche Repo übertragen** |

Diese Links sind kein Nachweis einer öffentlichen Freigabe. Die Dateien bleiben im berechtigten Konto.

## Einmaliger minimaler Desktop-Import (sofern man den PC steuern kann)

Die offiziell dokumentierte FDX-Integration läuft **kontextbezogen** über Navigator → Flow-Ordner → **Import Final Draft file**. Sie ist **kein** beliebiger JSON-Import im allgemeinen Import-Assistenten. Referenz: https://www.articy.com/help/adx/Exports_ImportFinalDraft.html

1. articy:draft X auf einem Windows-/macOS-Rechner öffnen, Lizenz einmalig in der Anwendung aktivieren und das neue Single-User-Projekt **IMPERATHEN – RISE OF AN EMPIRE** anlegen.
2. `IMPERATHEN_Band_1-4_Gesamtimport_2026-12-01.fdx` direkt aus Google Drive herunterladen und im ausgewählten Flow-Ordner über **Import Final Draft file** auswählen.
3. Ergebnis prüfen: 113 Szenen, 1.130 Dialoge, Bandfolge I–IV; bei fehlgeschlagenem Gesamtimport nur die **vier** mitgelieferten FDX einzeln importieren, kein blindes zweites Importieren.
4. Über **Export → Generic Engine** ein echtes ZIP/JSON des verwendeten articy-Rulesets erzeugen und im bereits gesicherten Drive-Ordner ablegen.
5. Die vorhandene GitHub-Eingangsprüfung `tools/story/stage_articy_generic_export.py` auf das echte ZIP anwenden. Erst bei verifiziertem Export sind Mapping-Implementierung und Godot-Test der echten IDs/Kanten möglich. `mission_data.gd` und Save-Indices dürfen nicht ungeprüft überschrieben werden.

## Weiterarbeit des nächsten Agents ohne Rückfrage

- Zuerst dieses Dokument, den bestehenden PR #235 und das neue Drive-ZIP lesen (kein erneutes Zusammenstellen aus den Drehbüchern).
- Nur wenn die articy-Desktop-Anwendung mit tatsächlich autorisiertem grafischen Steuerungszugriff verfügbar ist, die Schritte 1–3 im Client selbst ausführen. **Keinen Zugang oder Lizenzschlüssel aus Screenshots extrahieren, speichern oder im Chat wiedergeben.** Ein reiner Webbrowser kann den lokalen Client nicht ersetzen.
- Ohne diese Desktop-Steuerung ist der konkrete einzelne Nutzer-Schritt: Desktop-Anwendung öffnen und den fertig gelieferten FDX-Import wählen. Danach kann das tatsächliche Generic-Engine-ZIP direkt analysiert werden; keine erneuten Fragen nach der ursprünglichen Quelle.
- Bestehendes System: `prototype/assets/story/campaign_arc.json` (vier Bände), `prototype/assets/story/missions/band1/index.json` und `prototype/scripts/story/mission_data.gd`; `childhood.completed`-Indizes und Mission-IDs sind spielstandsrelevant.
- **Kein nativer articy-Projektstand erstellt. Keine APK gebaut. Keine Sprecher- oder Hauptfiguren-Annahme geändert.**

## Öffentliche Quellen

- [articy: FDX Import](https://www.articy.com/help/adx/Exports_ImportFinalDraft.html)
- [articy: Single-user Projekt öffnen](https://articy.com/help/adx/Projects_OpenImport.html)
