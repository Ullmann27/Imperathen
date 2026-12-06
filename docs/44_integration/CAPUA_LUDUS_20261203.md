# Capua · Zwei Tafeln, eine Bank

Der kleine Schulhof in Capua ist eine fiktionale spät­republikanische Rekonstruktion. Er ist mit dem vorhandenen Handelstross vom Weidenhof begehbar. Capua ist dabei ein Binnenziel, kein Hafen. Die Reise nutzt den vorhandenen Spieler, Kamera, Eingabe und Kampagnenstand. Es gibt keinen zweiten Lebenslauf und keine neue Kampfsteuerung. Kinder dürfen beobachten und sprechen, nicht kämpfen oder fremde Ausrüstung anlegen.

Rutilus meldete sich freiwillig, um die Schuld seiner Familie abzuarbeiten. Malchio ist versklavt und kann nicht über seine Arbeit verfügen. Beide teilen eine Bank und eine Feuerstelle. Die fiktiven Häuser Calavius und Vibius führen dieselbe Getreidelieferung in unterschiedlichen Büchern. Wer beide Aussagen gehört und die Bücher verglichen hat, kann den Widerspruch öffentlich bezeugen oder nur Rutilus’ ursprüngliche Abmachung bestätigen. Erst nach echter Abreise und einer neuen Reise steht die Folge fest. Je nach Entscheidung bleibt Malchios Platz leer oder die beiden Freunde sprechen nicht mehr füreinander. Die Tafel der Häuser und das Reisebuch tragen unterschiedliche Ergebnisse. Keine Entscheidung kauft einen Menschen oder löscht seine Unfreiheit.

Die Originale `rutilus` und `malchio` haben getrennte Figuren-IDs, Metrik und Gangclips. Kurze Wege zwischen Hof und Bank nutzen ihre jeweils eigenen Clips, ohne Handrequisiten. Die Statue, Gegenfigur oder der unbesetzte dritte Mann einer angeblichen Szene werden nicht gezeigt. Der Hof, das Quartier mit Betten und Herd und die Laube mit zwei Arbeitstischen bleiben normal begehbar. Ein Gespräch unterbricht den jeweiligen Gang.

## Historische Basis

Plutarch bezeugt eine Gladiatorenschule und die unfreie Lage vieler ihrer Kämpfer in Capua vor dem Ausbruch des Spartacusaufstands. Rutilus, Malchio, der Streit, das Schulgebäude sowie die in diesem Spiel beschriebenen Besitzerhäuser sind hingegen erfunden. Es wird insbesondere kein Kamerabild als Aufnahme einer sicher identifizierten republikanischen Schulruine ausgegeben. [Plutarch, Crassus 8](https://penelope.uchicago.edu/Thayer/E/Roman/Texts/Plutarch/Lives/Crassus%2A.html)

Gelände und Innenraum sind lokal gebaut. Korb, Krug und leere Wachstafel sind lizenzierte Projekt-Requisiten aus `prototype/assets/legio`, deren vorhandene Spieleinsätze unverändert bleiben. Keine fremden Rekonstruktionsbilder, Modelle oder Waffen wurden eingebunden. Private Originalfiguren und Aufnahmen verbleiben im privaten Prüfpfad.

## Native Prüfung und offene Handfreigabe

```sh
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --script res://tests/capua_ludus_test.gd
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --script res://tests/capua_ludus_main_test.gd
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --script res://tests/capua_ludus_rounds_test.gd
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --script res://tests/hand_posture_test.gd -- --only=story_rutilus,story_malchio --library=none
```

Für jeden Main-Lauf ein leeres separates `XDG_DATA_HOME` und die echten Privatassets verwenden. Beide Zweige bestehen die Speicherprüfung (42/42). Die öffentliche Bedienfolge im Original-Main besteht 32/32 einschließlich tatsächlichem Gang zu allen drei Stationen und zweiter Fahrt. Die bewegten Rigs bestehen 12/12 Bewegungsprüfungen. Der unveränderte Händetest bleibt **6/32 rot**: Den vier Händen fehlen selbständig animierbare Finger, außerdem liegen Malchios Hände mit 1.166 und 1.117 Dreiecken unter der vorgegebenen Nahdetailgrenze. Die Nahaufnahmen dokumentieren die Ruheform und sind keine Freigabe für Griffe, Gesten mit einzelnen Fingern oder eine APK.

## Beobachtbare Hofübung

Auf der normalen Reise ab Weidenhof im Hof vor dem Schild „Übungsstunde · hier zuschauen“ stehen bleiben. Wenn beide Männer da sind und miteinander üben, gehen sie auf getrennte Markierungen, halten inne, machen einen kurzen Schritt und kehren zurück. Das Kind bleibt Zuschauer. Gespräche und das Verlassen des Zuschauerbereichs unterbrechen die Übung. Nach einer Versetzung oder Entfremdung findet sie nicht mehr statt. Die Übung ändert weder den Spielstand noch Inventar, Tagebuch oder die Wahl der Häuser.

Die Bewegungen verwenden `march` und `idle` aus den jeweiligen Originalfiguren. Die Übung ist eine fiktionale Inszenierung mit zwei verschieden langen Wegen, keine Rekonstruktion einer überlieferten Kampflektion. Sie benutzt weder Waffen noch Griffe oder Körperkontakt und schaltet keine Kampffunktion frei.

```sh
XDG_DATA_HOME="$(mktemp -d)" IMPERATHEN_ISOLATED_TEST=1 \
  godot --headless --fixed-fps 60 --path prototype --script res://tests/capua_drill_main_test.gd
```

Die Prüfung reist über den normalen Menüweg an, geht mit echter Touch-Eingabe und Kollisionskörper zur Markierung, misst Körperabstand und Hautpunkte der Originalschuhe und öffnet mitten im Schritt den vorhandenen Rutilus-Dialog. Sie prüft beide Haushaltsfolgen auch ohne laufende Wartezeit. Bei festem und variablem Bildtakt bestanden jeweils alle 22 Prüfungen. Nur während der Übung folgen Clip und Bewegung demselben Physiktakt, beim Abbruch übernehmen wieder die normalen Figuren-Updates. Rutilus legt beim Vor- und Rückweg zusammen 2,095 m zurück, Malchio 2,171 m. Ihr kleinster Körperabstand beträgt 2,793 m, beim Gespräch bewegen sich beide 0,000 m weiter. Die jeweils tiefste Schuhstelle lag an den Messpunkten zwischen 19 mm unter und 63 mm über der sichtbaren Hoffläche. Das ist keine perfekte Fußfixierung. Die unveränderte Handfreigabe bleibt davon getrennt.

Die Kameraprüfung zeigt dieselbe laufende Szene aus der üblichen Spielkamera und ergänzend aus einer erhöhten Ansicht. Die vorhandenen Kampagnen-, Hof- und Haushaltsprüfungen bleiben unverändert.
