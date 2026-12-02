# Marcus im Kolosseum und Truppen im Tal

## Eine spielbare Übung mit Marcus

Im Hauptmenü öffnet **Arena · Marcus spielen** die Sandfläche des bestehenden Kolosseums im Stadtmodell um 100 n. Chr. Die Übung läuft getrennt von der Valdora-Kampagne von 58 v. Chr. Der linke Stick steuert den zwölfjährigen Marcus, die rechte Bildschirmhälfte dreht die Kamera. Mit der Lauftaste beschleunigen und während des Laufs **Übung** antippen. Marcus bremst, nimmt Deckung ein, führt die kontaktlose Übungsbewegung aus, fängt sie ab und geht wieder in den Stand. Wiederholte Deckung verbraucht Ausdauer und macht das Atemholen sichtbar.

Die Figur benutzt ihr eigenes Skelett mit 17 Gelenken sowie die vorhandenen Clips `idle`, `march`, `run`, `block` und `train`. Der zivile Spielerjunge hat eine eigene Modellfamilie. Die vier Marcus-GLBs kommen aus dem bestehenden Blender-Schritt `tools/characters/build_marcus.py` und liegen auch im privaten Übergabepaket. LOD 0 der geprüften Figur hat SHA-256 `65756ee748d11ffa75b4d957c7edd99cf8514847707ded9eafd223f710ae0460`. Die Szene benutzt `ThirdPersonCam`, den Kollisionsboden `C_Arena` und eine einzige Bewegungssteuerung über `CharacterBody3D`. Ein temporärer Übungsstand liefert Deckungszeit und Ausdauer aus `CombatActions`. In der Soloübung gibt es keinen Gegner.

| Messung auf derselben Strecke bei 60 Simulationsschritten/s | Frühere Bodenanbindung | Neue Bodenanbindung |
| --- | ---: | ---: |
| Höchster Abstand der belasteten Sandale beim Bremsen | 7,12 cm | 0,037 cm |
| Endstand links / rechts | 1,17 / 5,42 cm | 0,037 / 0,037 cm |
| Höchster Abstand des freien Fußes im Lauf | 18,89 cm | 18,88 cm |
| Zusätzlicher Vorlauf des Körpers während der Standaktion | 0 m | 0 m |

Die Messung verwendet 24 skinnierte Sohlenpunkte je Fuß. Auf beiden Läufen erreicht Marcus 3,80 m/s und legt rund 4,96 m zurück. Mit der früheren Anbindung versagen zwei der 26 Prüfungen. Die korrigierte Fassung besteht 26/26, einschließlich Menüeintritt, Touch-Ereignissen, Spielfeldrand, Aktionsphasen, Erschöpfung, Pause und Rückkehr. Die Aufnahme kommt von der echten Spielkamera bei einfacher Geschwindigkeit (960 × 540, 30 Bilder/s). Touch wurde durch `InputEventScreenTouch` und `InputEventScreenDrag` auf dem Cloud-Rechner ausgelöst.

Im materialisierten Projekt aus dem Repository-Wurzelverzeichnis reproduzieren. Für Bildausgabe ist ein Grafikdisplay nötig. Der frühere Solver ist im Test gezielt zuschaltbar und soll die beiden Fußkontaktfehler aufzeigen.

```sh
IMPERATHEN_ISOLATED_TEST=1 XDG_DATA_HOME="$(mktemp -d)" godot --headless --path prototype --fixed-fps 60 --script res://tests/marcus_arena_play_test.gd -- --output=/tmp/marcus-nachher.json
IMPERATHEN_ISOLATED_TEST=1 XDG_DATA_HOME="$(mktemp -d)" godot --headless --path prototype --fixed-fps 60 --script res://tests/marcus_arena_play_test.gd -- --observe-prior-floor --output=/tmp/marcus-vorher.json
```

## Formationsbefehle und Figuren

Die **Formationsübersicht** nutzt die bestehende Tal-Simulation. 70 taktische Marken stellen acht Rollen dar. Linie, Kolonne, lockere Ordnung und Schilddach werden für die jeweils zulässigen Einheiten geprüft. Die 3.080 Positions- und Blickvergleiche in vier Durchläufen ergaben höchstens 0,00000003 m Positionsabweichung. Die Zuordnungen für Legionäre, Schwertkämpfer, Bogenschützen, Schleuderer, leichte Hilfstruppen, Speerträger, Offiziere und Reiter bleiben getrennt. Die Kampagne enthält keinen Armbrusttrupp.

Ein einzeln geprüfter Meshy-Kettenhemdträger bestand im eigenen CharacterCore 1.013 Prüfungen. Auf einem regulären Truppenplatz driftete die belastete Sohle beim Übergang bis zu 18,98 cm, bei einem Grenzwert von 1,5 cm. Er wird dort nicht eingesetzt. Bei vier Rollen scheitert der unveränderte Referenztest an fehlenden individuell einsetzbaren Animatoren. Die Übersicht und ihre 1.006 Prüfungen belegen Befehle und Stellplätze. Die visuelle Gruppenabnahme mit vier ausgerüsteten Original-Rigs steht aus.

## Eingänge und Nachweisgrenzen

Die Technik aus `2c3b6bd1a36f9a2901e1355e2f1417a0453590e4` wurde selektiv auf den laufenden Valdora-Zweig übernommen. Das ZIP `IMPERATHEN_Kampf_Codex_Uebergabe.zip` hat SHA-256 `1029c16e13a94423a66ee90c9717fd13f3d3cf4c6714e3de9005cbbb5fc7a3bf`. Seine 24 Katalogeinträge, darunter `MARCUS_01` bis `MARCUS_08`, beschreiben Bewegungsreferenzen. Für die jetzige Übung standen Bremsen, Vorbereitung, kurzer Aktionsbeat, Rückkehr und Atemholen im Vordergrund. Für eine separate Rückreaktion, das Abstützen und die übrigen Einzelreferenzen gibt es hier keine acht unabhängigen Clip-Abnahmen.

`IMPERATHEN_Codex_Uebergabe.zip` hat SHA-256 `89bfc1801100dbd9583b4999700c0bf9a66330930e3cc3845ddbf1c672778136`. Es enthält unter anderem eine Blender-Quelle und ein GLB mit 18 Entwürfen auf einem neutralen Skelett. Beide Übergaben wurden getrennt entpackt und ihre Prüfsummen überprüft. Es lag kein Rokoko-FBX oder -BVH vor. Der Technikstand ersetzt weder einen Android-Build noch einen Spieltest auf einem Galaxy Z Fold7.
