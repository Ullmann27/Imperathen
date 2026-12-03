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
