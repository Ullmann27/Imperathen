# Valdora: Hände und Handgelenke, drei neue Bewohner, Dorfgespräche zum Einmischen – 03.12.2026

Fortschreibung von [VALDORA_BEWEGUNG_AUSBILDUNG_20261203.md](VALDORA_BEWEGUNG_AUSBILDUNG_20261203.md). Wo sich beide
widersprechen (Stand der Figuren, Guthaben), gilt dieses Dokument. Der Gesamtstand gegen die Abnahmekriterien steht in
[APK_ABNAHME_MATRIX_20261203.md](APK_ABNAHME_MATRIX_20261203.md).

**Keine Freigabe, keine APK.** Nichts wurde von Hand gespielt, nichts lief im Emulator oder auf dem Fold7. Alles
Folgende ist lokal unter Linux geprüft (Godot 4.7.2, Blender 4.3.2). Ein Headless-Messwert ist kein Bild, ein Bild unter
Linux kein Gerätebeleg. Die Figuren sind vom Auftraggeber noch nicht angesehen.

## Was dieser Abschnitt ändert

| Bereich | Stand |
|---|---|
| Finger | Nächste Detailstufe behält die Handfläche so, wie Meshy sie liefert; Fingergelenke in jedem eigenen Clip auf menschliche Winkel begrenzt; an Händen mit zusammenmodellierten Fingern folgen die vier Finger dem Mittelfinger |
| Handgelenk | Beugung auf 80° begrenzt; die Drehung der Hand wird über zwei zusätzliche Unterarmgelenke verteilt und vom Spiel in jedem Bild nachgeführt |
| Prüfung | `hand_posture_test` für jede benannte Figur: Fingergelenke, Handdreiecke, Beugung, Drehung je Gelenk; dazu die Figur, wie das Spiel sie zeigt |
| Bewohner | Gaius (Töpfer), Felix (Küfer) und Octavia (Winzerin) haben eigene Figuren; fünf weitere Bestellungen sind verworfen oder zurückgestellt |
| Dorfgespräche | Zwei Bewohner, die einander gewählt haben, sprechen sichtbar miteinander; der Spieler kann dazutreten und antworten |
| Namen | Der Ausbilder heißt in der Besetzung `magister_titus`; der Wagenführer Titus des Dorfs hat keine Figur und wird nicht gezeigt |

## Hände, Finger, Handgelenke

Auftrag von Heinz (03.12.2026): „Achte bitte auch bei der Erstellung der Charaktere und Figuren auf Finger,
Handgelenke und Handdrehung, immer passend zur Körperhaltung. […] Und bei jedem Charakter ausnahmslos, zum Beispiel
bei den Tieren, die Pfoten, überall.“

### Befunde und was dagegen getan ist

| # | Befund (gemessen) | Maßnahme | Wirkung |
|---|---|---|---|
| 1 | Die eigene Verkleinerung auf 32 000 Dreiecke nahm den Händen rund 60 % ihrer Fläche (eine Hand: 791 statt der gelieferten 1 800–2 700 Dreiecke) | Stufe 0 verkleinert überall, nur die Hände nicht; der Bau bricht ab, wenn weniger als 90 % der Handdreiecke bleiben | Messbar (z. B. Gaius 5 304 von 5 304, Julia 3 712 von 3 712), **im Bild allein kein sichtbarer Gewinn** |
| 2 | Meshy modelliert viele Hände mit geschlossenen, an der Oberfläche verbundenen Fingern (bis über 100 Kanten zwischen zwei Fingern); einzeln gebeugt zieht die gemeinsame Haut Klumpen | Ab 40 verbindenden Kanten je Hand folgen Zeige-, Ring- und kleiner Finger dem Mittelfinger; die Hand öffnet und schließt als Ganzes | **Im Bild sichtbar**: Finger liegen beim Reden geordnet nebeneinander |
| 3 | Einzelne Fingergelenke überbeugt: Aurelias rechte Kleinfingerspitze 134–175° in jedem Clip, Clip „agree“ 122–139° bei allen | Grenzen je Gelenk (95°/110°/80°, Daumen 70°) in jedem Schlüsselbild | Prüfung grün |
| 4 | Meshy hat nur ein Unterarmgelenk und dreht die Hand allein im Handgelenk um die Unterarmlinie: 89–108° beim Reden und Trinken, 120° bei Titus' Schwerthieb. Die Haut des Handgelenks wird in einem Ring ausgewrungen | Zwei zusätzliche Gelenke auf der Unterarmlinie (`ForearmTwist1/2_L/R`), die Unterarmhaut wird ihnen vom Ellbogen zum Handgelenk gleitend übergeben; das Spiel dreht sie in jedem Bild mit der Hand (halbe und ganze Drehung) | **Im Bild sichtbar**: das Handgelenk bleibt rund statt eingeschnürt; größte Drehung je Gelenk siehe Tabelle |
| 5 | Handgelenk-Beugung bis 86° (Silvanus, „agree“) | Beugung weg von der Unterarmlinie auf 80° begrenzt, die Drehung bleibt wie von Meshy animiert | Prüfung grün |

**Eigener Fehler, korrigiert:** Die erste Fassung von `hand_posture_test` las für das Handgelenk die gespeicherten
Gesamtposen des Skeletts; die werden zwischen zwei Zeitpunkten desselben Bildes nicht erneuert. Der Test meldete
deshalb für jeden Clip einer Figur denselben, harmlosen Wert (z. B. Julia 24°/9°) und hätte Befund 4 nie gefunden.
Die Messung rechnet jetzt aus den Gelenkposen selbst; erst danach wurden die 89–120° sichtbar. Die Regel „Handfläche
eines hängenden Arms zeigt nach vorn oder außen“ ist seitdem kein Fehler mehr, sondern ein Hinweis: Ein Mensch kann
den hängenden Arm so drehen; was das Bild bricht, ist die Drehung in einem einzigen Gelenk.

### Stand je Figur

| Figur | Finger mit eigenen Gelenken (L/R) | Handdreiecke Stufe 0 (L/R) | Drehung der Hand, größter Wert | davon je Gelenk vorher → nachher | Beugung | Fingergelenk | Prüfung |
|---|---|---|---|---|---|---|---|
| Aurelia | 5 / 5 | 2048 / 1948 | 95° | 96° → 48° | 77° | 97° | bestanden |
| Cassia | 5 / 5 | 1908 / 1921 | 90° | 91° → 45° | 75° | 104° | bestanden |
| Decimus | 5 / 5 | 2759 / 2720 | 106° | 106° → 53° | 75° | 97° | bestanden |
| Felix | 4 / 4 | 2339 / 2322 | 96° | 96° → 48° | 38° | 70° | bestanden |
| Gaius | 5 / 5 | 2673 / 2631 | 94° | 94° → 47° | 30° | 70° | bestanden |
| Julia | 5 / 5 | 1896 / 1816 | 95° | 95° → 48° | 75° | 106° | bestanden |
| Marcus (Dorffreund) | 5 / 5 | 2196 / 1959 | 95° | 95° → 48° | 71° | 110° | bestanden |
| Octavia | 5 / 5 | 2707 / 2685 | 95° | 96° → 48° | 38° | 70° | bestanden |
| Severus | 5 / 5 | 1961 / 1746 | 95° | 94° → 47° | 65° | 102° | bestanden |
| Silvanus | 3 / 3 | 3378 / 3017 | 105° | 108° → 53° | 80° | 93° | bestanden |
| Ausbilder Titus | 3 / 3 | 4166 / 4018 | 119° | 120° → 60° | 70° | 100° | bestanden |
| Sextus (altes Original) | 0 / 0 | 847 / 857 | 12° | – | 56° | 0° | **nicht bestanden** (4) |
| Vibius (altes Original) | 0 / 0 | 1034 / 1033 | 23° | – | 53° | 0° | **nicht bestanden** (4) |

Gemessen an den eigenen Clips jeder Figur in Schritten von 0,1 s, nächste Detailstufe. „Drehung der Hand“ ist die
größte Drehung um die Unterarmlinie gegen den Ellbogen, „je Gelenk“ der größte Anteil davon, der zwischen zwei
benachbarten Teilen liegt (Unterarm → Drehgelenk 1 → Drehgelenk 2 → Hand). Grenzen der Prüfung: 60° je Gelenk, 150°
insgesamt, 85° Beugung, 120° je Fingergelenk, Daumen und zwei weitere Finger mit eigenen Gelenken, 1 500 Dreiecke je
Hand.

### Nicht bestanden und offen

- **Sextus und Vibius** (`unit_legacy_blacksmith`, `unit_legacy_tunic_villager`, ältere Originale des Auftraggebers):
  15 Gelenke, keine Fingergelenke, 850–1 030 Dreiecke je Hand. Sie fallen durch, die Prüfung bleibt für sie rot. Sie
  sind nicht ersetzt worden (ein Ersatz wäre eine andere Person) und nicht versteckt. Ein neues Skelett mit Fingern
  für dieselben Originale ist nicht versucht; ihre Schmiede- und Gangbewegungen hängen am alten Skelett.
- **Titus' Schwerthieb** liegt mit 60° je Gelenk genau auf der Grenze.
- **Kleidung am Unterarm:** Mit der Hand dreht nur, was höchstens 6,5 cm von der Unterarmlinie liegt (auslaufend bis
  9,5 cm), damit Umhänge und weite Ärmel hängen bleiben. Bei Severus ist der Bereich enger (4,5–6 cm), weil Meshy
  Kettenärmel und Umhang an sein Unterarmgelenk gehängt hat. **Sein Umhang reißt beim Reden weiterhin in Splitter**
  (schon vor dieser Arbeit, Meshys Gewichtung); nicht behoben.
- **Bewegungsbibliothek** (470 Clips): seit dem Nachtrag unten zur Laufzeit begrenzt und gemessen.
- **Bild-Urteil, verbleibende Mängel** (Nahaufnahmen im echten Renderer, privat): Julias Handfläche ist heller als ihr
  Unterarm (Meshys Bemalung); Severus hat kurze, dicke Finger unter dem Kettenärmel; bei Cassia spreizen sich die
  Finger beim Reden unregelmäßig; Gaius hat einen dunklen Fleck an der linken Kleinfingerkuppe (Bemalung). Nicht
  behoben.
- **Ziviler Junge und Arena-Marcus** haben ein eigenes Skelett; für den Jungen gilt die eigene Griffprüfung am
  Brunnen. Sie sind nicht Teil dieser Prüfung.
- **Tiere:** Im Spiel steht noch kein Tier mit Skelett. Die Regel gilt ab dem ersten: Pfoten und Hufe mit eigenen
  Gelenken, Auftritt auf dem Boden gemessen wie die Sohlen der Menschen, Nahaufnahme jeder Pfote, kein Tier ohne
  diese Prüfung im Spiel.
- Kein Bild auf dem Gerät, keine Abnahme durch den Auftraggeber.

## Neue Bewohner

Acht Bestellungen bei Meshy (Text → Vorschau → Verfeinerung → Skelett mit Fingern → vier Clips; Gehen und Laufen
liefert das Skelett mit). Meshy hielt sich bei mehreren nicht an Geschlecht und Alter der Beschreibung. Eine Figur
spielt den Bewohner, zu dem sie passt, nicht den, für den sie bestellt war; eine Figur, die zu niemandem passt oder
deren Hände ohne Fingergelenke kamen, ist nicht gebaut.

| Bestellung | Vorschau-Aufgabe | Ergebnis | Urteil |
|---|---|---|---|
| Gaius, Töpfer | `01a23bbf-b296-73d0-b6fd-ac08a8835110` | Mann um 48, dunkle Tunika | **Im Spiel als Gaius** (`story_gaius`, 1,70 m) |
| Nerva, alter Schmied | `01a23bbf-ba9c-76ba-86fe-c24b2893d3dd` | älterer, kräftiger Mann; passt zum Küfer | **Im Spiel als Felix** (`story_felix`, 1,72 m) |
| Flavia | `01a23bbf-9fe6-7391-91b8-25ff1377478b` | grauhaarige Frau | **Im Spiel als Octavia** (`story_octavia`, 1,58 m) |
| Marius | `01a23bbf-a8f0-7517-b501-0030528ca352` | nur eine Fingerkette je Hand, Hände flach und nach außen gedreht | verworfen |
| Publius, Bote (als Wagenführer erwogen) | `01a23bbf-d14c-7403-8acc-332ae550f7de` | graues Tuch auf die Beinrückseite gemalt; Neubemalung behob das, aber das Skelett hat keine Fingergelenke (32 Gelenke) | verworfen |
| Octavia | `01a23bbf-d97d-72a9-a65e-e3e3b8d16a35` | männliches Gesicht; Neubemalung ergab ein puppenhaft geschminktes Gesicht und modernes Karomuster | zurückgestellt |
| Livia | `01a23bbf-9815-75ef-b74d-222c7519546a` | bärtiges Gesicht auf Frauenfigur, langes Gewand reißt beim Gehen | verworfen |
| Priscilla | `01a23bbf-c79b-769a-9522-afc83c13e240` | bärtiges Gesicht auf Frauenfigur, langes Gewand reißt beim Gehen | verworfen |

Originale der drei gebauten Figuren (SHA-256, im Bauwerkzeug festgeschrieben): Gaius `73b1f47b…`, Felix `fe87e5bf…`,
Octavia `d8dee4a1…`. Die Modelle liegen privat, nicht im Repo.

**Guthaben:** 376 für die acht Bestellungen (je 47), 20 für zwei Neubemalungen. Drei von acht Figuren sind brauchbar.
Lehre für die nächste Reihe: Vorschau auf Geschlecht, Alter und Hände ansehen, bevor Verfeinerung und Clips bezahlt
werden; nach dem Skelett die Gelenkliste auf Finger prüfen, bevor Clips bestellt werden.

**Offen:** 23 der 26 Bewohner des Dorfs und 7 der 14 Leute der Dorfwirtschaft haben keine freigegebene Figur, der
Wagenführer Titus eingeschlossen. Sie werden nicht gezeigt; niemand springt für sie ein.

## Dorfgespräche zum Einmischen

Bisher wählten Bewohner einander zwar als Gesellschaft (`npc_behavior.gd`, `npc_social_memory.gd`), drehten sich
zueinander und gestikulierten, sagten aber nichts, und der Spieler konnte nicht dazutreten.

- `assets/village/talks/village_talks.json`: acht Themen (Brunnenwasser, Wagen auf der Straße, Brotpreis, Werber,
  Wetter und Ernte, Markttag, Abendneuigkeiten, altes Werkzeug), je vier Zeilen im Wechsel, eine Aufforderung an den
  Spieler und drei Antworten (dem einen beipflichten, dem anderen beipflichten, nachfragen).
- `scripts/world/village/village_talks.gd`: Zwei Bewohner sprechen, wenn beide einander gewählt haben, höchstens
  1,6 m auseinander stehen und beide gezeigt werden. In Hörweite (7 m) steht die Zeile über dem, der gerade spricht,
  3,8 s je Zeile; das Thema hängt an Paar, Tageszeit und Begegnung. Näher als 3 m erscheint „E · Mitreden“.
- `game_world.gd`: Die Interaktionstaste tritt dem Gespräch bei, wenn einer der beiden der Nächste ist. Die Person,
  zu der die Geschichte den Spieler gerade schickt, behält Vorrang.
- `main.gd`: Dialog mit dem bisher Gesagten, den drei Antworten und „Zuhören und weitergehen“; der Angesprochene
  antwortet.

Nur Darstellung: Zuhören und Mitreden ändern weder Vertrauen noch Gedächtnis noch Geld (geprüft). Die Antworten haben
noch keine Folgen im Spiel; Stimmen gibt es dafür keine. **Kein Bild der Sprechzeilen im echten Renderer, kein
Gerätetest.**

## Werkzeuge in diesem Abschnitt

| Werkzeug | Eingabe | Ausgabe | Ziel | Prüfergebnis |
|---|---|---|---|---|
| Meshy (API, vorhandenes Guthaben) | acht Textbeschreibungen; zwei Neubemalungen (`01a23bd2-1681-73eb-8f36-bc13bb6393d6`, `01a23bd2-1ef6-73e9-8c2d-2643d9457c3c`) | Originale, Skelette mit Fingern, je sechs Clips | `story_gaius_*`, `story_felix_*`, `story_octavia_*` (privat) | drei von acht angenommen |
| Blender 4.3.2 | Original, Skelett, Clips | vier Detailstufen mit ganzer Hand in Stufe 0, Fingerpflege, Handgelenkgrenze, Unterarm-Drehgelenke | `tools/characters/build_story_parent.py` | Bauberichte je Figur (privat) |
| Godot 4.7.2 | Projekt | Headless-Prüfungen; Nahaufnahmen jeder Hand im echten Renderer unter Xvfb | – | siehe Prüfstand |

Meshy-Guthaben am Ende dieses Abschnitts: **302** (34 monatlich, 268 dauerhaft). Davon stammen 15 nicht aus dieser
Arbeit: Um 12:43 UTC lief auf demselben Konto eine fremde Text-zu-3D-Aufgabe (`01a23bee-9646-741d-ab79-d9b11ec5706f`,
kein Imperathen-Auftrag). Keine Käufe und keine Abos durch den Agenten.

## Nachtrag: Handpflege zur Laufzeit für Bibliothek, Übergänge und Greifposen

Die Grenzen für Handgelenk und Finger standen bisher nur in den eigenen Clips jeder Figur (beim Bau eingerechnet). Die
Bewegungsbibliothek, Überblendungen zwischen zwei Clips und gegriffene Posen liefen daran vorbei. Messung vor der
Änderung, je Figur ein Elftel der 470 Bibliotheksclips (398 Clips über elf Figuren, jeder Clip an einer Figur):

| Wert | ohne Handpflege | mit Handpflege |
|---|---|---|
| Hand gegen Unterarm gebeugt | bis 131° (Silvanus), 22 Clips über 85° | höchstens 80° |
| ein Fingergelenk gegen seine Ruhelage | bis 170° (Felix), 24 Clips über 120° | höchstens 110° |
| Handdrehung um den Unterarm | bis 149° (Julia, Ausweichrolle) = 74° auf einem Gelenk | höchstens 118° = 59° je Gelenk |

Abhilfe: `scripts/visuals/hand_care.gd`, ein Skelett-Modifikator, der bei jeder Meshy-Figur mit Fingergelenken nach
dem Clip und vor der Unterarmdrehung läuft (angehängt in `village_person.gd`). Er trennt die Pose der Hand in Drehung
um die Unterarmlinie und Beugung davon weg, begrenzt die Beugung auf 80° und die Drehung auf 118°, begrenzt jedes
Fingergelenk (95°/110°/80°, Daumen 70°) und führt bei Händen, deren Finger eine zusammenhängende Fläche sind, die vier
Finger mit dem Mittelfinger – dieselbe Regel wie beim Bau. Welche Hände das sind, steht gemessen in
`assets/meshy/characters/hands.json` (acht Figuren beidseitig; Marcus, Titus, Felix mit getrennten Fingern).

`hand_posture_test` prüft das jetzt mit (`--library=spread|all|none`, Standard `spread`): 727 Prüfungen, 8 Fehler – die
acht bekannten bei Sextus und Vibius. Grenzen des Belegs: gemessen an Skelettposen, nicht am Bild; `--library=all`
(jeder Clip an jeder Figur, 5 170 Kombinationen) ist nicht gelaufen; die Begrenzung schneidet eine überzogene Pose ab,
sie macht aus einer schlechten Bibliotheksbewegung keine gute; kein Bild auf dem Gerät.

## Nachtrag: Gesichter – Blinzeln, Mund, Lächeln, Brauen

Die Spielseite war fertig (`facial_motion.gd` bewegt fünf Formen: `Blink_L`, `Blink_R`, `JawOpen`, `Smile`,
`BrowDown`; `face_driver.gd` führt den Kiefer aus aufgenommener Sprache). Den Meshy-Figuren fehlten die Formen; ihre
Gesichter standen still.

| Punkt | Angabe |
|---|---|
| Werkzeug | `tools/characters/add_face_shapes.py` (Python mit numpy, Pillow, mediapipe 1.2.3; öffentliches Modell `face_landmarker.task`, float16, Version 1, von Googles Modellablage) |
| Eingabe | die gebaute nächste Detailstufe je Figur, `story_<name>_0.glb` (privat) |
| Vorgehen | Kopf von vorn mit eigener Textur gezeichnet, 478 Gesichtspunkte gelesen, jeden Punkt auf die Fläche zurückgeführt, von der er gezeichnet wurde; daraus Lidlinien, Lippenlinie, Mundwinkel, Brauen |
| Was sich am Modell ändert | Die Fläche wird nur an Lidern und Lippen feiner geteilt (1 544 bis 3 236 Punkte mehr je Figur; vorher etwa zehn Punkte je Auge). Form, Textur und Hautgewichte bleiben; in Ruhe sieht jede Figur aus wie zuvor. Kein Gesicht kopiert, kein Punkt eines anderen Modells |
| Formen | Lid schließt 90 % der Augenöffnung (6,6–9,2 mm); Kiefer dreht 6° um sein Gelenk (10–14 mm an der Unterlippe), die Lippen teilen sich an der Innenkante der Unterlippe, gemalte Zähne bleiben oben; Mundwinkel 4 mm; Brauen 2,5 mm |
| Export | dieselbe Datei mit fünf Formen; nur Stufe 0 (ferne Stufen bleiben still, wie das Spiel es vorsieht) |
| Zielszene | jede Szene, in der eine der elf Figuren nah steht; beim Reden öffnet das Spiel den Kiefer auf 7–20 %, geblinzelt wird alle 2,4–5,6 s |
| Prüfung | `face_shapes_test` 297/0: Formen vorhanden, bewegen nur Punkte am Kopf, Lid ≥ 3 mm, nichts über 20 mm, Blinzeln und Sprechen kommen über die Spielbewegung an, fernes Gesicht bleibt still |
| Bild | sechs Figuren im echten Godot-Renderer unter Linux (Ruhe, halbes und volles Blinzeln, Reden, voll offen, Lächeln mit Brauen); alle elf im Werkzeugbild. Privat, nicht im Repo |

Nicht bestanden und offen:

- **Kein Mundraum.** Hinter den Lippen ist nichts modelliert. Beim Reden (bis 20 %) teilen sich die Lippen um
  2–3 mm; voll geöffnet zeigt der Mund gestreckte Lippenfarbe mit Streifen statt Dunkel und Zähnen. Aufgenommene
  Sprache kann weiter öffnen als das stumme Reden.
- **Geschlossenes Auge** ist die zusammengeschobene Bemalung des offenen Auges: eine dunkle Wimpernlinie, bei Marcus,
  Decimus und Octavia zackig. Für ein Blinzeln von 0,2 s gedacht, kein Bild für langes Augenschließen.
- **Aurelias linkes Auge** hat schon in Ruhe einen dunklen Fleck (Meshys Bemalung); nicht behoben.
- **Der zivile Junge** blinzelt weiter nicht. Das Werkzeug findet sein Gesicht und trägt seine Saumformen mit, aber
  seine Datei ist in `tools/ci/valdora_gait_contact_gate.py` und `tools/integration/stage_local_originals.py` per
  SHA-256 festgeschrieben. Eine geänderte Datei hieße, diese Prüfsummen zu ändern; das ist nicht ohne Freigabe des
  Auftraggebers geschehen. Sextus und Vibius: nicht versucht.
- `live_npc_voice_test` war aus zwei Gründen rot und ist jetzt 19/0: Er startete den alten Sechs-Jahre-Spielstand,
  den die Besetzungssperre anhält (Welt ausgeblendet, niemand spricht), und suchte Julias Fläche unter dem Namen des
  alten Baukasten-Körpers („HeroBody“). Er startet jetzt über das echte neue Leben und findet die Fläche an ihrer
  Form. Alle 18 bisherigen Prüfpunkte sind unverändert geblieben, einer kam dazu (Dorf sichtbar erreicht). Belegt ist
  damit: Julias zwei aufgenommene Zeilen aus I-01 öffnen ihren Mund am neuen Modell. Für die neuen Texte gibt es keine
  Aufnahmen.
- Kein Bild auf dem Gerät, keine Abnahme durch den Auftraggeber.

## Prüfstand

| Prüfung | Ergebnis |
|---|---|
| `hand_posture_test` | 727 Prüfungen (mit Bibliothek), 8 Fehler – alle acht bei Sextus und Vibius; die elf Meshy-Figuren und die Figur im Spiel bestehen |
| `face_shapes_test` | 297 / 0 (elf Figuren) |
| `live_npc_voice_test` | 19 / 0 |
| `village_talks_test` | 52 / 0 |
| `meshy_sole_contact_test --own-only` | 147 / 0 (135 Clips gemessen); Sohlenhöhen aller elf Figuren neu gemessen und gespeichert (4 722 Clips, `ground.json`) |
| `meshy_motion_library_test` | 135 / 0 |
| `training_yard_test` | 276 / 0 |
| `training_lesson_play_test` | 33 / 0 |
| `story_reactions_test` | 62 / 0 |
| `npc_physical_conversation_test` | 14 / 0 |
| `village_childhood_test` | 632 / 0 |
| `i01_well_grip_test` | 65 / 3 rot: Haut des Jungen bis 19 mm in Kurbel und Eimer (nicht Gegenstand dieses Abschnitts, nicht behoben) |

Lokal, headless, Godot 4.7.2. Die privaten Figuren und Bewegungspakete müssen dafür installiert sein; ohne sie sind
diese Läufe kein Bestehen. Vorher/Nachher-Nahaufnahmen aller Hände liegen privat beim Auftraggeber, nicht im Repo.

## Nachtrag: Korb am Henkel getragen (03.12.2026)

Anlass: Abnahmehinweis auf PR #260 – der Abstand Handgelenk ↔ Korbursprung belegt die Anbindung, keinen Griff.

**Befund vorher (Gaius, echter Korb `neighbour_basket.glb`):** der Henkel schwebte 1 cm unter und 5,5 cm vor dem
Handgelenk, die Finger hingen 10 cm darunter; nächster Fingerpunkt 25,8 mm vom Henkel, keine Haut um den Henkel.

**Jetzt** (`scripts/visuals/handle_hook.gd`, eingebunden in `village_person.gd`, nur für Hände mit Fingergelenken):
die Hand dreht sich in die Tragehaltung (Finger nach unten-vorn, Handfläche zum Körper, Handgelenk 45° gebeugt), die
vier Finger schließen zum Haken (25°/70°/35°, innerhalb der Grenzen von `hand_care.gd`), der Henkel wird an den echten
Dreiecken der Hand in die Fingerbeuge gelegt, der Korb hängt lotrecht. Der Platz wird einmal je Modell gemessen
(lokal rund 60 ms beim ersten Zeigen) und im Raum des Handgelenks behalten.

**Messung an der Henkelgeometrie** (`tests/resident_basket_grip_test.gd`, 17 Prüfpunkte, 4 Fehler):

| Prüfpunkt | Nächste Detailstufe | Folgestufe |
| --- | --- | --- |
| Fingerbeugung über die Gelenke des Mittelfingers | 130° | 130° |
| Henkel in der Beuge, Fingerhaut darunter | ja | ja |
| Hand um den Henkel | 340° | 360° |
| Berührung Henkelfläche ↔ Haut | 0,2 mm | 0,3 mm |
| Henkel in der Haut (erlaubt 2 mm) | **5,2 mm** | **3,9 mm** |
| Luft unter den vier Fingern (erlaubt 2 mm) | **9,2 mm** | **9,8 mm** |
| Lage in der Hand über den Stufenwechsel | – | ≤ 3 mm verschoben |

**Offen:** das 2-mm-Maß. Ursache: bei dieser Figur sind die vier Finger eine zusammenhängende Fläche
(`hands.json`, „moved_as_a_whole“) und schließen als Ganzes; der Henkel ist gebogen. Er liegt deshalb an den äußeren
Fingern auf und ragt dort in die Haut, unter den mittleren bleibt Luft. Abhilfe ohne Umgehung der Schwelle: Figuren
mit getrennten Fingern (neues Skelett, Guthaben) oder je Finger eigene Beugung. Die Schwelle bleibt bei 2 mm, die
Prüfung bleibt rot. Nahaufnahmen (vorn, außen, innen, hinten, beide Stufen) liegen privat vor, nicht im Repository.

Nicht geprüft: Wassergefäß, Amphore und Becher (weiter an festem Abstand unter der Hand), der Korb im Gehen,
Abstand Korb ↔ Schurz. `resident_activity_test` prüft weiter die Anbindung (Korb 28–36 cm unter dem Handgelenk
bei Hakenhand, gleich vor und nach dem Stufenwechsel).

