# Valdora: individuelle Gangart und Prüfung des Legaten

Valdora setzt keine alten Helden- oder Bewohnerkörper für unzugeordnete Kinder oder Jugendliche ein. Die vorhandenen Originale des Spielers und von Marcus behalten getrennte Identitäten. Bei einer fehlerhaften Detailstufe bleibt ein bereits geladenes Modell derselben Familie sichtbar. Ein fremder Körper wird nicht eingesetzt. Dialog-, Berufs-, Kampagnen- und Spielstanddaten bleiben unverändert.

Julia (`walking_woman`), Gaius (`casual_walk`) und Felix (`quick_walk`) nutzen dezent unterschiedliche Armbewegungen aus den bereits vorhandenen Meshy-Clips. Die normale Wegbewegung, Schrittphase, Beine und Hände behalten die vorhandene Autorität. Die vollen Alternativclips sind keine austauschbaren Gehzyklen: Zwei enthalten drei Schritte je Fuß, manche verwenden Eigenbewegung. Deshalb werden nur die vier geprüften Ober- und Unterarmrotationen der passenden Teilzyklen bei freiem Gehen und naher Detailstufe verwendet. Beim Tragen, Sprechen, Stehen oder in einer vorgeschriebenen Pose bleiben sie aus. Bei unvollständigen Fingergelenken wird der präzise Korbgriff nicht aufgerufen.

## Legat

Das unveränderte texturierte Nutzeroriginal wurde in Godot am tatsächlichen I-00-Feldzeichen in Aquileia aufgenommen. Die Aufnahme ist eine explizite statische Modellprüfung außerhalb der Kampagne. Es gibt keine Änderung an Caesar oder Labienus, keine Ersatzbesetzung und keine freigeschaltete Begegnung.

Das Original umfasst 2.210.554 Dreiecke und hat keine Skelett- oder Animationstracks. Die Texturfassung enthält drei Bilder. Nach geometrischer Zusammenfassung der Texturinseln liegen Körper, Rüstung und Umhang auf einer gemeinsamen Oberfläche mit 99,71 Prozent der Punkte. Der körpernahe Mantel und die bereits gekrümmten Hände sind keine geprüfte Bindepose. Das Kopieren von Bewegungen oder fremden Knochennamen würde weder geeignete Gewichte noch offene Hände nachweisen. Lauf- und Griffanimationen benötigen diesem Original zugeordnete Hautgewichte und gesonderte praktische Prüfungen. Die statischen Originale und Aufnahmen verbleiben im privaten Übergabepaket.

## Prüfen mit privatem Modellbestand

```sh
godot --headless --path prototype --script res://tests/valdora_named_cast_test.gd
godot --headless --path prototype --script res://tests/valdora_resident_walk_style_test.gd
godot --path prototype --rendering-method gl_compatibility --resolution 1152x720 \
  --script res://tests/roman_legate_camp_review.gd -- /absolut/Roman_Legate_3D.glb /absolut/ausgabe
```

Der letzte Aufruf akzeptiert ausschließlich die geprüfte Texturfassung und braucht einen grafischen Godot-Lauf. Die native Gangtest-Szene verwendet die tatsächlichen Figuren und Gaius’ und Felix’ vorhandene Wege. Nachweis der Armvariante ist kein vollständiger visueller Animations-, Griff- oder Mobiltest.
