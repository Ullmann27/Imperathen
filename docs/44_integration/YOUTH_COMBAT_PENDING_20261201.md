# Jugendkampf: vorbereitete Angriffe an Wechselgrenzen abbrechen

Stand: 1. Dezember 2026. Der native Lauf dieser Änderung besteht mit **720
Prüfungen, 0 Fehlern und Exitcode 0**. Die vorhandenen 684 Prüfungen bleiben
erhalten; 36 neue Prüfungen decken Weltwechsel, Teleport und Auf-/Absteigen ab.
Der Lauf ist keine visuelle Freigabe und keine Android- oder APK-Abnahme.

## Konkrete Befunde und enge Korrekturen

| Besitzer / Grenze | Befund im zuvor geprüften Arbeitsstand | Korrektur |
| --- | --- | --- |
| `GameWorld.setup()` | Die Figur und Aktionspräsentation wurden zurückgesetzt, der neu eingeführte wartende Angriff konnte jedoch in den Ersatzspielstand übergehen. | `setup()` ruft zuerst den bestehenden Abbruch für Befehl und Vorbereitung auf. |
| `CityExploration.teleport()` | Der Ortswechsel löschte die Figurenpose, ließ aber den wartenden Trainingsangriff stehen. Nach dem Ankommen konnte sich dieser erneut vorbereiten. | Ein tatsächlich angenommener Teleport bricht die wartende Aktion ab. Ein ungültiger oder wegen Reitens abgewiesener Ortswechsel bleibt abgewiesen. |
| `CityExploration._interact()` | Aufsitzen war bei noch wartendem Angriff zulässig. Die vorbereitete Pose wurde vor der Besitzerübergabe nicht aufgehoben. | Angenommene Aufsitzanfragen brechen die Vorbereitung vor der tatsächlichen Übergabe an den Reitcontroller ab. Absteigen sampelt keine neue Fußgängerpose vor der Übergabe. |
| Reitender früher Rücksprung in `CityExploration._physics_process()` | `riding_trial.advance()` konnte die spätere Pending-Prüfung einschließlich ihres Reitabbruchs vollständig überspringen. Ein wartender Angriff konnte dadurch nach dem Absteigen starten. | Sobald der vorhandene Reitcontroller den Physiktakt übernimmt, wird der wartende Befehl verworfen. Die bereits gesetzte Sitzpose wird dabei nicht durch Idle-Sampling überschrieben. |

Es gibt keinen neuen Bewegungsbesitzer und keine Änderung an Schaden,
Angriffszeit, Staminakosten, Save-Schema, Kamera oder Importdateien.
Die gemeinsame Runtime enthält zugleich Änderungen anderer Bearbeiter; dieser
Reparaturumfang umfasst ausschließlich die vier oben beschriebenen Grenzen.

## Tatsächlich ausgeführter Nachweis

Engine: vorhandenes Godot `4.7.2.stable.official.ed1daf0bf`, Start
`2026-12-01T04:17:24.231738+00:00`, Ende
`2026-12-01T04:17:30.011636+00:00`, Laufzeit 5,77934 Sekunden.
Der Import und die gemeinsamen Offline-Bakes waren vor dem Lauf abgeschlossen.
Dieser Test hat keinen Import, Download oder Framebuffer-Versuch gestartet.

```sh
/usr/local/bin/godot --headless \
  --path /tmp/imperathen-recovery-20261201/prototype \
  --fixed-fps 60 \
  --script res://tests/youth_combat_entry_test.gd \
  -- --output=/tmp/imperathen-recovery-20261201/docs/44_integration/evidence/youth_combat_pending_20261201/entry-result-attempt1.json
```

| Regressionsszenario | Tatsächlich gemessener Ausgang |
| --- | --- |
| 72 vorhandene Originalkontaktkontexte: zwei Outfits, zwölf Techniken, drei vorherige Gangarten | Alle bisherigen Kontakt-, Übergangs- und unveränderten 2-mm-Grenzen bestanden. |
| Vorhandene echte Kollisionsanläufe mit 0 / 1,45 / 3,8 m/s | Genau ein Befehl nach 8 / 19 / 37 Takten; Startgeschwindigkeit jeweils 0 m/s. |
| Wartender und bereits visuell vorbereiteter Angriff vor `GameWorld.setup()` | Beide Pending-Zustände leer, Ersatzposition erreicht, null Angriffsbefehle; Serialisierte Combatdaten des bisherigen und des neuen Modells bytegleich zu ihren jeweiligen Vorwerten. |
| Ungültiger, danach angenommener City-Teleport | Ungültiger Punkt bewahrt Position und gültige Absicht. Tatsächlicher Ortswechsel löscht Befehl und Vorbereitung; nach 20 weiteren Physiktakten Stamina 100, null Treffer und null Übungstreffer. |
| Auf-/Absteigen über `CityExploration._interact()` | Vorbereitung vor Übergabe beendet; tatsächlicher Aufstieg und kollisionsgeprüfter Abstieg erfolgreich; anschließend Stamina 100, null Treffer und null Übungstreffer. |
| Auf-/Absteigen über die vorhandene direkte Controllerqueue | Der reale frühe Reitrücksprung löscht den wartenden Angriff; nach tatsächlichem Abstieg und 20 weiteren Takten Stamina 100, null Treffer und null Übungstreffer. |
| Sitzpose in beiden Reitfällen | Pelvis-Sattel-Abweichung `1.19415247468169e-7` / `1.19648902341396e-7` Meter; Person-Prozess und Person-Physikprozess während des Sitzens deaktiviert. Unveränderte Prüfgrenze: 1 mm. |

Der City-Prüfstand verwendet den tatsächlichen Originaljugendlichen, den
originalen Übungspfahl, das tatsächliche Pferderig mit Sattelknochen und die
bestehenden Kollisions-/Reitcontroller. Stadtdekoration und Kameraprojektion
sind im kleinen Prüfstand reduziert. Der Setup-Prüfstand führt die tatsächliche
`setup()`-Methode und ihre Aktions-/Physikbesitzer aus; die breite
Szenenprojektion ist auf den Zustand des vorhandenen Action-Adapters begrenzt,
und nicht vorhandene Begleiter werden nicht erzeugt. Diese gezielten Tests
behaupten keinen vollständigen Stadt- oder Weltspieltest.

## Quellbindung und Originalprotokolle

Der Lauf wurde auf dem noch uncommittierten gemeinsamen Integrationsstand
ausgeführt. Zwölf relevante Quellpfade sind in der Laufquittung vor und nach
der Ausführung mit Größe und SHA-256 gebunden; alle zwölf waren unverändert.
Ein späterer Commit oder eine spätere Quelländerung erhält dadurch keine
automatische Abnahme.

| Datei | SHA-256 während des Laufs |
| --- | --- |
| `prototype/scripts/world/game_world.gd` | `48f7e84699d0282058a563074ae71e1ff23f18e5b068f570b03213cfb0970884` |
| `prototype/scripts/world/city_exploration.gd` | `556d3d692088189b60760a7aa22cca0cd247e41ea2a5df25153739cfa97cb80a` |
| `prototype/tests/youth_combat_entry_test.gd` | `cc6179217c306b13ed28790022462a3fdf13481c3e37b51bcd182d4f553d43cb` |

Belege unter `evidence/youth_combat_pending_20261201/`:

- `entry-attempt1.log`: vollständige gemeinsame Standard-/Fehlerausgabe;
  keine Scriptfehler, Warnungen oder Leakmeldungen.
- `entry-result-attempt1.json`: vollständiges Ergebnis und Einzelmessungen.
- `entry-run-attempt1.json`: exaktes Kommando, Zeit, Exitcode sowie Quellhashes
  vor und nach dem Lauf.
- `SHA256SUMS.txt`: Byteprüfsummen der drei Originalbelege und dieses Berichts.

## Getrennte Reviewrollen

Die folgenden Rollen sind simulierte Prüfschritte, keine zusätzlichen Personen:

- **Godot Architect:** Die bestehenden World-/City-/Person-/Mount-Besitzer
  bleiben zuständig. Vorbereitungsabbruch und tatsächliche Poseübergabe liegen
  auf derselben vorhandenen Ausführungskette. Keine neue öffentliche Methode.
- **Bug-Hunter/QA:** Die ursprünglichen Rücksprung- und Resetlücken wurden im
  Diff konkret nachverfolgt. Die neue Vorbereitung in `village_person.gd`
  und der Outfit-Anschluss in `melee_presenter.gd` ergaben in dieser engen
  Prüfung keinen weiteren belegten Defekt. Das ist keine umfassende Freigabe
  aller Animationen oder Zustandsübergänge.
- **Lead Integrator:** Vier kleine Runtime-Anschlusskorrekturen, echte neue
  Regressionen und vollständige Log-/Hashbelege. Der native Lauf bestand im
  ersten Versuch; keine Prüfgrenze wurde gelockert. Die gemeinsamen Runtime-
  Dateien werden vom Hauptbearbeiter integriert, ohne fremde Hunks zu ersetzen.

Framebuffer-, GitLab-, APK- und Geräteblocker stehen weiterhin getrennt im
[Werkzeug- und Framebufferbefund](BUILD_CAPABILITY_20261201.md).
