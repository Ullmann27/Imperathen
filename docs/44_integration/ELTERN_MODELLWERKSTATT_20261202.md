# IMPERATHEN · Optionale Modellwerkstatt der Eltern

Im Hauptmenü **Figuren → Eltern-Werkstatt** öffnen. Das Feld erscheint nur, wenn beide Originaldateien der individuellen Meshy-Entwürfe installiert, bytegleich und per SHA‑256 bestätigt sind. Es zeigt immer nur eine Figur in ihrer unveränderten A-Pose. Links und rechts drehen die Godot-Kamera. **Zurück zu Figuren** behält die vorherige Auswahl. In der Chronik werden die beiden Modelle nicht angeboten. Die bisherigen Rollen, Spielstände, Entwicklungsstufen und Abnahmesperren bleiben unverändert.

## Installieren

Das private `IMPERATHEN-Julia-Silvanus-Detailentwuerfe.zip` enthält die unveränderten Originale. Im lokalen Repository mit Python 3.11+ installieren:

```sh
python3 tools/characters/install_parent_workbench.py "PFAD/ZUM/IMPERATHEN-Julia-Silvanus-Detailentwuerfe.zip" \
  --godot-user-dir "$HOME/.local/share/godot/app_userdata/IMPERATHEN — Grenzdorf"
```

Das Beispiel verwendet den normalen Linux-Pfad. Bei `XDG_DATA_HOME` ist dessen Wert statt `$HOME/.local/share` zu verwenden. In der Godot-Editor-Installation lässt sich der tatsächliche Ordner über **Projekt → Benutzerdatenordner öffnen** ermitteln. Die Installation schreibt ausschließlich `user://model_workbench/parents/`, nicht in das Repository oder die APK. Der Installer prüft beide Größen und SHA‑256-Werte und übernimmt erst danach das Paar. Eine vorhandene abweichende Installation wird nicht überschrieben. Zum Entfernen der optionalen Ansicht den Ordner `model_workbench/parents` aus diesem Benutzerdatenordner entfernen oder umbenennen.

Die Paketressourcen sind optional und privat. Der normale Build importiert, exportiert und lädt sie nicht. Die beiden GLBs besitzen kein Skelett, keine Animationen und keine Gesichtsmorphs. Das Werkstattfeld ist ausdrücklich keine Freigabe für Kampagne, Livemimik oder Android-Geräteperformance.

## Nachweis lokal reproduzieren

Nur in einem entbehrlichen `XDG_DATA_HOME` ausführen. Für den Positivlauf vorher das private ZIP wie oben in `"$XDG_DATA_HOME/godot/app_userdata/IMPERATHEN — Grenzdorf"` installieren. Ohne die Dateien dieselbe Prüfung ohne `--installed` ausführen.

```sh
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --fixed-fps 60 \
  --script res://tests/parent_workbench_gallery_test.gd -- --installed
```

- **Architektur** · Das Zusatzfeld wird nur aus der Figurengalerie des Hauptmenüs geöffnet. Die Prüfung und der GLB-Import bleiben unabhängig von `AdultCast`, Spielmodell und Ressourcensuche.
- **QA** · Positivpfad prüft beide Originale, wirkliche Kameradrehung, Hochformat und Rückkehr. Negativpfade prüfen fehlende Dateien und einen wohldefinierten SHA-Fehler bei gleicher Dateigröße.
- **Integration** · Vorhandene Youngster-Illustrationen und die geprüften Sextus-/Vibius-Galerieeinträge bleiben in den bestehenden Kategorien. Die beiden Eltern werden ihnen nicht als reguläre Figuren hinzugefügt.
