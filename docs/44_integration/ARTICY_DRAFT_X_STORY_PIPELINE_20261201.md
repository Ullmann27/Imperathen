# IMPERATHEN – articy:draft X als verbindliche Drehbuch- und Dialogquelle

Stand: 1. Dezember 2026. **Kaufbeleg != bestätigte Lizenzaktivierung.** Der Auftraggeber hat eine articy:draft-Bestellbestätigung vorgelegt. Es gibt im ChatGPT-Konnektorverzeichnis derzeit keinen verifizierten direkten articy:draft-Zugang. **Die articy:Datei oder ein echter Generic Engine Export wurde noch nicht geliefert.**

## Sinnvolle Aufgabenverteilung

| Produktionszweck | Werkzeug | Führende Quelle |
|---|---|---|
| Chronologie, Haupt- und Nebenquests, alternative Lebenswege | articy:draft X – Story- und Flow-Diagramme | Die vier IMPERATHEN-Drehbuchbände und vom Autor freigegebene Wahlpfade |
| Äußeres Erscheinungsbild der Missionen, Dialogauswahl, Inventar | Figma Pro | [Acht IMPERATHEN UI-Screens](https://www.figma.com/design/O9MFO7CjTVmAaJsrv7skqp) |
| Gebäude, statische Props, PBR-Materialien und LOD | Runway + Blender | Prüfbarkeit der originalen GLBs und Importbelege |
| Bewegung, Stimme, Figuren und Runtime | Blender + Godot; ggf. ElevenLabs | Originalrigs, verified voice-lines und Godot-Projektzustand |
| Missionslogik, Quest-Conditions, Waffen, Spielstände, tatsächliche Dialogaktionen | Godot 4.7.2 | **Bestehender Quellcode, Save-/Domain-Modelle und deren Tests** |
| Releases, zweiter unabhängiger Teststand | GitHub → GitLab | Gleicher SHA, überprüfte Assets und Android-Signatur |

## Echte aktuelle Mission-Quellen in Godot

- `prototype/scripts/story/mission_data.gd` liest die autorisierten Missionsdateien von `res://assets/story/missions/<band>/` mit einem `index.json`. **Reihenfolge der Missionen und Schritt-IDs ist spielstandsrelevant**; weder Export noch GUI dürfen sie stillschweigend neu nummerieren.
- `prototype/scripts/story/campaign_bible.gd` liest `res://assets/story/campaign_arc.json` und stellt den vierbändigen Story-Plan **nur lesend** bereit.
- `prototype/scripts/story/mission_event_batch.gd` verarbeitet Ereignisse mit Validierung vor dem Commit; articy darf dort keine unsicheren freien Skriptausdrücke direkt ausführen.
- `prototype/scripts/audio/voice_lines.gd` arbeitet mit exakten `speaker_id`/`line_id` und Textschlüsseln. Stimmen müssen explizit bestätigt und korrekt denselben Figuren zugeordnet sein.
- Bei jeder Wahlverzweigung gilt: **autoritative Godot-Conditions, keine ungeprüften articy-Ausdrücke**. Vor dem Einbau braucht jede Kante eine explizite ID-, Condition-, Event- und Savegame-Zuordnung.

## Nach articy-Freischaltung: Original-Export

1. In articy:draft X das IMPERATHEN-Projekt mit einem eindeutig benannten Story-Ruleset öffnen.
2. Nach Herstellerdokumentation **Hauptmenü → Export → Generic Engine** wählen. Das Ruleset festlegen. JSON-Pakete exportieren; Assets können zunächst deaktiviert bleiben, damit nicht versehentlich falsche Voice- oder Modellressourcen in die Runtime übernommen werden.
3. Die erzeugte **Original-ZIP** unverändert bereitstellen. Alternative: **Export to .json** mit einem dokumentierten Ruleset.
4. Sicherer erster Import ohne Änderungen am laufenden Spiel:

```bash
python3 tools/story/stage_articy_generic_export.py \
  --source /pfad/zur/originalen/imperathen-story-export.zip \
  --destination /neuer/separater/articy-importordner
```

5. Das Tool kontrolliert JSON-UTF-8, doppelte Schlüssel, Archiv-Traversal, Größenlimits und SHA-256 und schreibt eine Quittung. **Es importiert nicht in Godots Story- oder Save-Dateien und meldet jede Flow-Zuordnung ausdrücklich noch als unbewiesen.**
6. Anhand der *wirklichen* exportierten Objekt-/Pin-/Connection-Schemata wird ein eigener articy→IMPERATHEN-Mappingadapter erstellt: Story node ID → Szenen-ID, NPC speaker → eindeutige Charakter-ID, Dialogue Fragment → geprüfter Text-/Audio-Key, Condition → bestehende Godot-Regel, Output-Pin → exakte Domain-Event-ID. Bei Unklarheiten Import abbrechen statt neue Entscheidungen zu erfinden.
7. Deterministische Prüfungen: keine Duplikat-IDs, keine kaputten Kanten, keine unerreichbare Hauptmission, keine Änderung der bisherigen `childhood.completed`-Indizes, keine ungeplanten Eltern-/Figurentode, keine neue NPC-Stimme ohne echten Audiobeleg.
8. Erst dann kontrolliertes Staging in einem Featurezweig, visueller Figma-/Godot-Dialogtest und Spiegelung zu GitLab.

## Einbaufortschritt

- [x] Hersteller-Exportweg als Generic Engine JSON/ZIP verifiziert.
- [x] Nicht mutierendes Importwerkzeug `tools/story/stage_articy_generic_export.py` in GitHub erstellt.
- [x] Fünf Regressionstests `tests/articy_generic_export_intake_test.py` erstellt.
- [ ] Originaler articy-Export und tatsächlich aktive Lizenz erhalten.
- [ ] Einzigartige Sprecher-/Mission-/Connection-IDs aus diesem Export überprüft.
- [ ] Kapitel 1–4 und ihre alternativen Pfade in articy autorenseitig angelegt.
- [ ] Ins bestehende Godot-Domänenmodell eingebaut und im originalen Spiel getestet.
- [ ] Deutsche Dialogstimmen vollständig erzeugt und hörbar geprüft.
- [ ] Neue, mit allen Daten bestückte Android-APK gebaut und physisch auf Fold7 geprüft.

**Quellen:** [Articy Generic Engine Export](https://www.articy.com/help/adx/Exports_GenericEngine.html), [Articy Flow View](https://www.articy.com/help/adx/UI_View_Flow.html), [Articy Export Rulesets](https://www.articy.com/help/adx/Exports_Rulesets.html). Es ist kein neuer articy-Account-Login oder Lizenzschlüssel in Git/CI gespeichert.
