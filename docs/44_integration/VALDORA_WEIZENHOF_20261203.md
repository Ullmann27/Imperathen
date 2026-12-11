# Vom Weizenbeet zum Brot in Valdora

Nach Cassias Besorgung in I‑03 ist der Weizenhof nordöstlich des Dorfplatzes frei benutzbar. Die beschrifteten Stationen werden mit der normalen Interaktion angesteuert. Es braucht keinen Kauf, keine neue Reise und keinen Eingriff in die laufende Geschichte. Zwei Saatmaße gibt es erst beim ersten Lockern. Zwei getrennte Beete lassen sich lockern, säen, nach dem Auflaufen jäten und einmal pro Aussaat ernten. Ungejätete Beete liefern weniger. Gedroschene Ähren gehen durch Worfeln und das grobe Sieb, ein Teil wird als nächste Aussaat zurückgelegt. Erst gereinigte Körner kommen in die Handdrehmühle. An der Backstelle folgen Kneten mit Wasser, Backen unter der Tonhaube und Abholen. Das Brot ist tragbar und sättigt über **Pause → Versorgung**. Die aktiven Wachstums- und Backzeiten sind bewusst stark gerafft, ohne einen zweiten Weltkalender einzuführen. Ruhe- und Reisebuchungen wirken über den bestehenden Kalender.

| Arbeitsstelle | Interaktionspunkt x / z in m |
| --- | ---: |
| Weizenbeete West / Ost | 7,7 / −14,1 und 12,5 / −14,1 |
| Tenne | 12,5 / −11,3 |
| Worfelkorb und Sieb | 15,6 / −11,3 |
| Handdrehmühle | 15,6 / −7,7 |
| Backstelle | 12,2 / −7,7 |

Die Mengen sind Spielmaße, keine historische Gewichtsumrechnung. Jede Station verbraucht ihre tatsächlichen Vorprodukte und beachtet die Vorratsgrenzen. Saatgut, Mehl, Teig und Brot liegen separat von Dorfkorn, Handel und Missionsobjekten. Bei Reise oder spätem Wiedereinstieg werden Zwischenstufen aus der gespeicherten Weltzeit bestimmt. Der neue Speicherabschnitt wird erst durch die erste gültige Arbeit angelegt. Alte Spielstände brauchen keinen versionsändernden Umbau. Jede Arbeit wird atomar gespeichert, ein Schreibfehler nimmt sie zurück.

## Historische Basis und Quellen

- **Getreide:** frei dreschender Weizen ist für römisches Norditalien belegt, neben Gerste, Emmer und anderen Getreiden. Für Valdora ist er eine plausible Spielwahl, kein behaupteter Sortennachweis genau dort oder im Jahr 58 v. Chr. [Bosi et al., Vegetation History and Archaeobotany 29, 681–697](https://doi.org/10.1007/s00334-020-00772-4)
- **Tenne und Reinigung:** Varro beschreibt reife Ernte, ausgelesenes Saatgut, Dreschen und Worfeln bei leichtem Wind. Leichte Spreu wird fortgetragen, schwerere Körner fallen zurück. Ein grobes Sieb hält gröbere Reste zurück. Das Sieb ergänzt im Spiel das Worfeln und ersetzt es nicht. Cato belegt Siebe im landwirtschaftlichen Gerätebestand. [Varro, Landwirtschaft I.50–52](https://penelope.uchicago.edu/Thayer/E/Roman/Texts/Varro/de_Re_Rustica/1%2A.html) · [Cato, Landwirtschaft 10–13](https://penelope.uchicago.edu/Thayer/E/Roman/Texts/Cato/De_Agricultura/A%2A.html)
- **Mühle und Backstelle:** Zwei Steinlagen einer kleinen Handdrehmühle sind als Haushaltsgerät visualisiert, kein mechanisierter Großbetrieb. Cato nennt landwirtschaftliche Mahlgeräte, Mehl, Wasser, Kneten und Backen unter dem *testum*. Das Spiel bildet diesen einfachen Feuerplatz mit Tonhaube ab, keine kaiserzeitliche Großbäckerei. [Cato, Landwirtschaft 10](https://penelope.uchicago.edu/Thayer/E/Roman/Texts/Cato/De_Agricultura/A%2A.html) · [Cato, Landwirtschaft 74](https://penelope.uchicago.edu/Thayer/E/Roman/Texts/Cato/De_Agricultura/E%2A.html)

Verwendet werden ausschließlich Projektgeometrie und vorhandene Projektassets: Weizen aus `village_scenery.gd`, Korb/Krug/Feuerholz aus `assets/legio`, deren Originale respektiert werden, und das vom Projekt erzeugte Frühstücksbrot aus `assets/operation_prima` (Herkunft in `art/operation_prima/breakfast_bread_authoring.md`). Das zweite sichtbare Brot ist eine separate Werkstattinstanz, keine Änderung des I‑01-Tisches. Kein Bild und kein 3D-Modell der historischen Quellen wird übernommen. Neu lokal modelliert sind Tenne, Sieb, Handdrehmühle und Backstelle. Die Tätigkeiten nutzen die reguläre Spielfigur und deren Eingabe, keine neuen handgebundenen Animationen oder Hilfsfiguren.

## Nachweis

```sh
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --script res://tests/valdora_farm_test.gd
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --script res://tests/valdora_farm_main_test.gd
```

Für Main einen leeren, separaten `XDG_DATA_HOME` und die echten Projektassets verwenden. Optional erzeugt `IMPERATHEN_FARM_CAPTURE_PATH=/absolut/ausgabe` im grafischen Lauf fünf Godot-Aufnahmen. Der integrierte Test lädt die echte Dorfkampagne, bewegt den regulären Spielerkörper zwischen den Stationen, arbeitet per Kontextinteraktion und verbraucht das Brot per normalem Versorgungsmenü. Die Testpflege beschleunigt passiven Zeitablauf, die Wege werden physisch begangen.
