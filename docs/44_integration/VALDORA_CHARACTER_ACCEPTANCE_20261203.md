# Valdora, Vorspann, Arena: Charakter- und Animationsabnahme – Stand 03.12.2026

Fortschreibung von [VALDORA_CHARACTER_ACCEPTANCE_20261202.md](VALDORA_CHARACTER_ACCEPTANCE_20261202.md).
Prüfbasis PR #260 (`qa/imperathen-valdora-playable-kuwojo` → `integration/valdora-zero-20261202`).

**Nachprüfung vom 04.12., keine Freigabe:** Mit den verifizierten Archivdateien öffnet sich die Kampagne. Lokal in Godot 4.7.2 bestehen die I‑01-Besetzungsprüfung (28/28), der Kindheitsablauf (103/103) und der I‑01-Ablauf (311/311). Das sind keine Bild- oder Geräteabnahmen. Die I‑01-Bildprüfung lädt denselben Besetzungsstand; die Bilder für ihre Prüfung bleiben auf dem Runner, übertragen werden nur Textberichte.

Für die Valdora-Prüfung lädt `stage_family_review.sh --world-acceptance` die 13 namentlich zugeordneten Dorf-/Trainingsfiguren aus dem `runtime/`-Archiv `f09c95ff` sowie den separaten Arena-Marcus. Die Gangmessung verlangt den **wirklich geladenen Dorf-Marcus** (`story_marcus_0.glb`, 70 Gelenke, feste SHA-256); sein Arena-Modell (17 Gelenke) und die alten A/B-Profile dürfen ihn nicht ersetzen. Auf der Referenzstrecke (`--shifts 0`) besteht der zivile Junge. Dorf-Marcus rutscht beim Gehen in der Ebene bis 68,1 cm; beim Bremsen am Hang sinkt die Sohle bis 18,3 cm ein. Die 6-cm-Driftgrenze und die 1-cm-Rückfallsperre sind unverändert. Am Brunnen bestehen 67/69 Messungen: Die linke Hand dringt beim Loslassen 9,2 mm in den Krug, die rechte 10,3 mm in die Kurbel (Grenze: 2 mm). Beides bleibt ein Sperrgrund, kein fehlendes CI-Asset.

Der eigene Arenabesuch über **Extras → Arena · Marcus spielen**, Verlassen und erneutes Betreten besteht lokal mit 30/30 Prüfungen, ohne Kampagnenschreibzugriff. Das ist kein Kampf- oder Bildnachweis. Der [GitHub-Story-Lauf auf `22ff3970`](https://github.com/Ullmann27/Imperathen/actions/runs/47345245198) ist grün. Im [NPC-Lauf desselben Stands](https://github.com/Ullmann27/Imperathen/actions/runs/47345244840) besteht auch `LOCOMOTION_PASS`; die nächste Prüfung verlangt noch den historischen generischen Jungen und eine `frontier`-Bewohnerin. Ohne zugelassenen Animator bricht sie jetzt mit Fehler statt nach drei Minuten per Zeitüberschreitung ab. Keine Altfigur einsetzen. Auch die Inventarprüfung ist noch kein vollständiger Nachweis: Ihr unabhängiger Katalog kennt nur Sextus und Vibius; er meldet daher unter anderem die tatsächlich geladenen Originaleltern als unbesetzt. Beim Erweitern des Katalogs je Rolle alle vier Hashes und geladene Szenen prüfen, nicht die Sichtbarkeit pauschal freigeben.

**Historischer Stand vom 03.12., keine Freigabe.** Die Kampagne bleibt gesperrt, es gibt keine APK, nichts wurde auf Android oder im Emulator
geprüft, und keine Pflichtprüfung ist in GitHub oder GitLab tatsächlich gelaufen.

Spalten: **Code** = im Zweig vorhanden · **Auto** = lokal automatisiert geprüft (Headless-Linux, Godot 4.7.2,
60 Hz) · **Sicht** = im echten Godot-Renderer angesehen (GL Compatibility, Software-Rasterung unter Linux) ·
**Gespielt** = von Hand im laufenden Spiel durchgespielt · **Android** = auf Gerät oder Emulator geprüft.

| Pflichtpunkt | Code | Auto | Sicht | Gespielt | Android | Stand / nächster Fix |
|---|---|---|---|---|---|---|
| Ziviler Spieler ist `hero_meshy_italia_civil_0`, getrennt vom Arena-Marcus | ja | ja (Sohlenschranke, Griff- und Hindernisprüfung verlangen den Modellpfad) | Brunnen, Teststrecke | nein | nein | An Cassias Stand nicht ansehbar, solange die Kampagne gesperrt ist. Armhaut neu aufgebaut, siehe „Armhaut der zivilen Figur" |
| Julia und Silvanus: nur die freigegebenen Meshy-Originale | nein | Sperre greift (`main.gd::_start_cast_problem`) | nein | nein | nein | **Blockiert.** Beide Original-GLBs sind von hier nicht privat abrufbar (Drive-Anbindung lädt höchstens 10 MB, kein Rechnerordner verbunden). Nichts ersetzt, Sperre unberührt |
| Jede sichtbare Figur in Valdora hat ein freigegebenes, wirklich geladenes Modell | Prüfung ja | **schlägt an** (`valdora_world_acceptance_gate.py --only cast`) | nein | nein | nein | **Blockiert.** Nur vier Figuren haben einen Körper: Spieler, Marcus, Sextus, Vibius. 41 Rollen ohne freigegebenes Modell, siehe Liste unten. Verbotene Ersatzfiguren werden nicht gezeigt (`schutz_ok`) |
| Abbremsen: belastete Sohle bleibt am Kontaktpunkt (Junge, Marcus) | ja | ja, 7/7 Phasen | ja, Vorher/Nachher | nein | nein | Erledigt bis auf den steifen Halt ([Bericht](YOUTH_BRAKE_SOLE_DRIFT_20261202.md)) |
| Stand, Anlaufen, Gehen, Joggen, 90°-Wende, Kehrtwende, Hang | ja | ja (Drift ≤ 6 cm je Abschnitt, Rückfallsperre 1 cm) | nur Abbremsen | nein | nein | Kehrtwende: 5,1 cm Restdrift, über dem 3,5-cm-Ziel. Offen |
| Treppen, Sprint | – | – | – | – | – | In Valdora gibt es weder Treppen noch eine Sprintstufe. Die Hausrampe (etwa 23°) wird im Hausgang begangen, ihr Sohlenkontakt ist nicht eigens vermessen |
| Kopf- und Blickführung | nur Brunnen | nur Brunnen: Kopf beim Werk in 95 % der Stichproben (vorher 54 %) | Clip Brunnen | nein | nein | Siehe „Blick am Brunnen". Gehen, Gespräche und Markt sind nicht geprüft; die Figur hat keine Augäpfel |
| Kampf- und Trefferanimationen | Prüfung ja | **schlägt an** (`--only combat`) | nein | nein | nein | **Blockiert.** Die Rigs von Legionär und Axtkämpfer sind zurückgehalten; die Prüfung meldet das jetzt als Fehler statt leer zu bestehen |
| Marcus in der Arena | ja | ja (`marcus_arena_play_test`) | nein | nein | nein | Automatisiert grün, nicht angesehen |
| Brunnen: Krug, Kurbel und Eimer werden wirklich gegriffen | ja | **schlägt an**, 62/65 (`i01_well_grip_test`): Haut von Fingern und Handwurzel liegt bis 19,0 mm in den echten Dreiecken der Griffe | ja, Standbilder und Clips | nein | nein | **Sperrkriterium offen.** Siehe „Griff am Brunnen" und „Haut gegen echte Dreiecke". Nächster Fix: Finger mit eigenen Gelenken am Quellmodell |
| Becher beim Frühstück wirklich gegriffen | nein | nein | nein | nein | nein | **Sperrkriterium offen.** Ohne Elternmodelle nicht prüfbar. Marcus (17 Gelenke), Sextus und Vibius (15 Gelenke) haben keine Fingergelenke und können keinen Fingergriff zeigen |
| Niemand läuft durch Wände, Möbel oder den Brunnen; Familienhaus begehbar | ja | ja, 3665 Prüfungen (`valdora_solid_world_test`), Gegenprobe schlägt an | nein | nein | nein | Siehe „Feste Welt". Andere Häuser als das Familienhaus sind nicht begangen |
| Familienmitglieder ansprechbar | nein | nein | nein | nein | nein | **Blockiert** durch die fehlenden Elternmodelle |
| Vorspann: römische Soldaten nach denselben Regeln | nein | nein | nein | nein | nein | Offen. Der Vorspann dieses Stands zeigt keine Figuren |
| Vorspann: Fahne epochengerecht | ja | Asset-Bau und Import | ja, Vorher/Nachher | nein | nein | Erledigt, siehe Stand vom 02.12. |
| Pflichtprüfungen in GitHub und GitLab | ja | lokal ausgeführt | – | – | – | **In keiner CI gelaufen:** GitHub Actions startet keinen Job („account is locked due to a billing issue"), GitLab ist von hier nicht erreichbar |
| Voll-APK | nein | nein | – | – | nein | Nicht gebaut, nicht freigegeben. Der Export ist durch die Weltqualitätssperre (`tools/imperathen_delivery_quality.py`, Commit `03981409`) blockiert; der verlangte Nachweis `native_loaded_world_v1` existiert nicht |

## Griff am Brunnen

Vorher: Die Finger des zivilen Jungen wurden nie bewegt (`HandPose` kannte nur die alte Figur). Die
Handgelenke wurden auf die Griffe gesetzt, die halb offene Hand hing daneben.

Nachher (`hand_pose.gd`, `village_person.gd`, `i01_props.gd`):

- Die Hand schließt über die echten Gelenke `Palm`, `FingerCurl`, `Thumb`. Sie nähert sich offen, schließt beim
  Ankommen, bewegt den Gegenstand nur geschlossen und öffnet, bevor sie sich löst.
- Die Hand richtet sich am Griff aus: Finger quer zum Stab, der Stab in der Fingerbeuge. Am Eimerbügel hängen
  die Finger von oben über den Bügel und folgen dem gehobenen Arm, sobald der Bügel auf Schulterhöhe steigt.
  Die Kurbelhand behält ihre Lage, während sich der Griff in ihr dreht.
- Der Kurbelgriff ist im Spiel ein 3,8 cm dicker Vierkant. Eine Kinderhand mit 5,5 cm langen Fingern umschließt
  ihn nicht als Faust; die Handfläche liegt deshalb an einer Seite, die Finger greifen über die Oberkante.
- Die Handfläche behält die Seite des Stabs, die sie einmal genommen hat. Zuvor kippte die Hand an zwei Stellen
  um 180°, weil die Schulter genau in der Achse von Kurbelgriff und Bügel liegt.

Prüfung `prototype/tests/i01_well_grip_test.gd` (echter Brunnen, echte Figur, echte Spielersteuerung):

| Messung | Ergebnis |
|---|---|
| Prüfungen | 62 von 65 bestanden; es scheitern „Haut der linken Hand", „Haut der rechten Hand" und „Haut der Arme" gegen die echten Dreiecke |
| Handgelenk am Ziel, während etwas gehalten wird | höchstens 18,1 mm Abweichung |
| Griff liegt in der Fingerbeuge der geschlossenen Hand | unter 0,1 mm daneben |
| Haut der Hand reicht um den Griff (am Netz gemessen) | Kurbel 200°, Eimerbügel 280–360°, Krughenkel 360° |
| Haut im Griff versunken (Vorprüfung an modellierten Stäben) | höchstens 3,9 % |
| Größte Handdrehung zwischen zwei Bildern (60 Hz) | 7,0° (Rückgriff an den Bügel) |
| Größter Handgelenkschritt zwischen zwei Bildern | 2,3 cm |
| Gegenprobe „Finger nicht angetrieben" (`--probe-open-hands`) | 26 Fehler |
| Gegenprobe „Faust statt Griff über die Kante" an der Kurbel | 3 Fehler, 30 % der Haut im Holz |

`i01_water_interaction_test` (51 Prüfungen, alle Detailstufen) und `village_water_carry_test` bestehen weiter.

### Haut gegen echte Dreiecke

Die Umschließung oben ist eine Vorprüfung an modellierten Stäben. Seit dem 03.12. misst derselbe Test zusätzlich
jeden Hautpunkt von Händen, Armen, Rumpf, Kopf und Beinen gegen die echten Dreiecke von Kurbel, Bügel, Eimer,
Krug, Welle, Pfosten und Steinring (`TriangleMesh.intersect_ray`, sechs Strahlen je Punkt, innen ab vier
Treffern durch Innenflächen). Grenze: 2 mm.

| Gruppe | Ergebnis (908 Stichproben, 60 Hz) |
|---|---|
| Arme | **scheitert** seit der vollständigen rechten Hand: Handwurzel 16,1 mm im Kurbelgriff (`raise_bucket` 3,65 s). Mit der halben Hand des Vorstands (`085420a5`) bestand diese Gruppe |
| Rumpf, Kopf und Beine | besteht |
| Linke Hand | **scheitert:** 10,3 mm in den Eimerdauben (`return_bucket` 10,65 s), 9,2 mm im Krug (`release_jug` 0,83 s), 8,6 mm in den Dauben (`support_bucket` 7,52 s) |
| Rechte Hand | **scheitert:** 19,0 mm im Kurbelgriff (`raise_bucket` 3,63 s; Vorstand mit halber Hand: 17,6 mm) |

Ursache: Die vier Finger sind ein einziges Gelenk (`FingerCurl`). Eine Faust aus einem Stück kann einen 3,8 cm
dicken Vierkant oder eine Daubenkante nicht umfassen, ohne dass Haut im Holz liegt; an der Kurbel liegt der
Griff zudem zu nah an der Handwurzel. Nächster Fix: Finger mit
eigenen Gelenken am Quellmodell (verändert das geprüfte Original, braucht die Freigabe des Eigentümers). Bis
dahin bleibt `grasp` rot; die Grenze wird nicht gelockert.

Mit dem Umbau steht der Junge vor dem Kurbelpfosten statt daneben. `village_smart_objects_test` verlangte 1,4 m
Abstand zwischen Spielerplatz und Bewohnerplatz, gemessen sind jetzt 1,245 m. **Die Schwelle wurde bewusst auf
vier Körperradien (1,16 m) gesenkt**; Bewohner warten, solange der Spieler am Brunnen arbeitet.

### Gießen: Eimer, Krug und Körper

Vorher (Stand PR #260 und alle Stände davor): Der Eimer wurde zwischen Jungen und Krug gehoben und von ihm weg
gekippt. Dabei schwenkte der Eimerboden in den Jungen. Gemessen am Hautnetz: in 73 Bildern der Gießphase
lagen bis zu 991 Eckpunkte des Kopfes bis 10,9 cm tief im Eimer; in der Bereitstellung davor lag die Brust
8,3 cm tief im Eimer. Mit dem alten Standpunkt steckte beim Hineinbeugen das rechte Schlüsselbein 2,9 cm im
Pfosten der Winde. Aus den Posen gerechnet, nicht am Netz gemessen: Der Eimerboden stand in der Bereitstellung
auf 0,82 m über einem Krug, dessen Rand auf 1,01 m liegt. Keine Prüfung hat das gemeldet.

Nachher (`i01_props.gd`):

- Der Krug steht mit dem Henkel zum Jungen seitlich auf dem Brunnenrand, frei von Pfosten und Welle.
- Der Junge zieht den Eimer zu sich, greift den Bügel mit beiden Händen, nimmt die rechte Hand an die
  Eimerwand und kippt den Eimer vor seinem Körper seitlich über den Krug, während er ihn anhebt. Die Lippe
  bleibt 4 cm über dem Krugrand und 3 cm vor der Mitte der Öffnung.
- Der Standpunkt für Krug und Eimer liegt 5 cm weiter vom Pfosten entfernt.
- Das Anheben des vollen Eimers dauert 0,59 s statt 0,47 s.

Dauerhaft in `i01_well_grip_test.gd` verankert, am Hautnetz der echten Figur (5637 Hautpunkte von Rumpf, Kopf
und Beinen, 693 Punkte des Krugs):

| Messung | Vorher | Nachher |
|---|---|---|
| Rumpf, Kopf und Beine im Eimer, im Bügel oder im Seil | 10,9 cm (Kopf), 8,3 cm (Brust) | 0 cm in 168 Stichproben (jedes zweite Bild, vom Griff nach dem Eimer bis zum Loslassen) |
| Eimer im Krug, in der Welle oder in einem Pfosten | nicht gemessen (siehe oben) | 0 cm |
| Rumpf, Kopf und Beine in Welle oder Pfosten | 2,9 cm (Schlüsselbein im Pfosten) | 0 cm (jedes vierte Bild des ganzen Gangs) |

Die Schranke liegt bei 1 cm; Bügel und Seil gelten als berührt, wenn Haut näher als 1 cm an ihre Mittellinie
kommt. Sie hat während der Umstellung viermal angeschlagen (Brust 8,3 cm, Krugrand 2,1 cm, Kopf am Bügelende
1,6 cm, Schlüsselbein 2,9 cm); jeder dieser Stände wurde verworfen. Der Spielraum ist begrenzt: Die Haltung besteht
bei 24° bis 30° Oberkörperneigung beim Gießen (ohne Blickführung gemessen); gewählt sind 25°, weil der Junge
den Kopf jetzt zum Krug dreht.

Nicht gemessen: Arme und Hände gegen Pfosten, Welle und Krug; der Körper gegen den Steinring; die Kurbelphase
gegen die Kurbel selbst.

### Blick am Brunnen

Vorher: Der Kopf folgte nur dem Oberkörper. Beim Kurbeln sah der Junge waagrecht geradeaus, etwa 45° am Eimer
vorbei; beim Griff nach dem Eimer bis 59° daneben.

Nachher (`village_person.gd::set_work_gaze`, `i01_props.gd`): Solange der Brunnengang läuft, nennt er der Figur
jedes Bild den Punkt, an dem die Hände arbeiten (Krugöffnung beim Abstellen, Füllen und Aufnehmen, Eimerbügel
beim Ablassen, Heben und Holen). Die vorhandene Kopfschicht (`head_gaze.gd`, Grenzen ±60° seitlich, ±25° in der
Höhe) dreht den Kopf dorthin; der Blick wandert von einem Punkt zum nächsten, er springt nicht mit der Phase.
Ohne Aufruf kein Blick: außerhalb des Brunnengangs ändert sich nichts. Ein Gesprächspartner hat Vorrang.

| Messung (908 Stichproben, 60 Hz) | Vorher (`--probe-no-work-gaze`) | Nachher |
|---|---|---|
| Kopf höchstens 30° neben dem Werk | 54 % der Stichproben | 95 % |
| Mittlere Abweichung | 30° | 15° |
| Schnellste Kopfdrehung zwischen zwei Bildern | 3,3° | 2,3° |

Die größte Abweichung nachher (67°) ist der Augenblick, in dem das Ziel vom Krug zum Eimer wechselt. Die Figur
hat keine eigenen Augäpfel; gemessen ist die Kopfrichtung, nicht die Blickrichtung der Augen. Kopf- und
Blickführung außerhalb des Brunnengangs (Gehen, Gespräche, Markt) sind weiterhin nicht geprüft.

## Armhaut der zivilen Figur

Anlass: In den Nahaufnahmen fehlten Teile des Oberarms, Ellbogen und Handgelenk waren aufgerissen.

Ursache: Die zivile Figur wird aus dem gerüsteten Meshy-Original gerechnet (`build_youth_civil_outfit.py`
schneidet die Rüstung weg und setzt eine Tunika auf). Unter Schulterstücken und Armschienen hat die Hülle des
Originals keinen Arm. Gemessen an Detailstufe 0: 1088 offene Randkanten in 175 Randschleifen auf der Haut,
zwischen Ärmel und Ellbogen nur Fetzen, am Handgelenk der ausgefranste Kragen der Armschiene. Abweichende
Gewichte gab es nicht (0 Stellen). Der römische Soldat ist dagegen ein vollständig modelliertes Original.

Behebung: `tools/characters/rebuild_youth_civil_arms.py` (vierter Schritt in `stage_youth_civil.py`) ersetzt auf
allen vier Detailstufen die Haut zwischen Schulter und Handwurzel durch einen geschlossenen Schlauch je Seite
(Detailstufe 0: 2576 Dreiecke je Arm, 0 offene Randkanten; entfernt 1038 alte Flächen links, 986 rechts), mit
Gewichten nach der Konvention des Rigs einschließlich der `UpperArmTwist`- und `ForearmTwist`-Gelenke. Die
Ausgaben bleiben privat und werden nicht eingecheckt; `stage_local_originals.py` und die Sohlenschranke kennen
die neuen Prüfsummen.

Rechte Hand: Das gerüstete Original hält ein Schwert. Nach dem Wegschneiden des Griffs blieb rechts eine halbe
Hand (Detailstufe 0: 186 Flächen, 155 cm² Haut; links 428 Flächen, 269 cm²). Dasselbe Werkzeug setzt jetzt die
gespiegelte linke Hand starr auf die Gelenke der rechten Hand (größte Abweichung der vier Handgelenke 0,7 mm)
und zieht den offenen Rand beider Hände an den Arm. Weil die neue rechte Hand ein Spiegelbild der linken ist,
schließt sie im selben Drehsinn; `hand_pose.gd` misst den Drehsinn deshalb einmal je Modell am Netz
(`bend()`), statt ihn je Seite fest anzunehmen – die gerüstete Figur mit Schwerthand bleibt unverändert.
`stage_youth_civil.py` schreibt den Arbeitsordner nicht mehr in den Bewegungsbericht; zwei Läufe in
verschiedenen Ordnern liefern jetzt dieselben fünf Prüfsummen (zuvor hing die des Berichts vom Ordner ab).

| Prüfung | Ergebnis |
|---|---|
| Bau aus den geprüften Originalen (`stage_youth_civil.py`) | läuft durch, Ausgaben reproduzierbar |
| `tests/stage_local_originals_safety_test.py` | 11 bestanden |
| Sohlenschranke (`valdora_gait_contact_gate.py`, 7 Phasen, Junge und Marcus) | besteht |
| `i01_water_interaction_test` | 51 von 51 |
| `village_smart_objects_test` | 72 von 72 (Schwelle gesenkt, siehe oben) |
| Arme gegen echte Dreiecke am Brunnen | scheitert an der Kurbel (Handwurzel, siehe oben) |
| `youth_authored_support_test`, `youth_mocap_test`, `village_foot_lock_test`, `meshy_owner_story_test`, `village_water_carry_test` | bestehen |
| Sicht | Detailstufe 0 im echten Renderer angesehen, Vorher/Nachher; Detailstufen 1–3 nicht angesehen |

Weiter sichtbar offen an `hero_meshy_italia_civil_0`:

1. Kleine Falte am Übergang von der Handwurzel zum Arm (beide Hände), leicht ausgefranste Knöchel.
2. Der neue Arm trägt einen einheitlichen Hautton ohne Zeichnung.
3. Die Finger sind ein einziges Gelenk. Einzelne Finger, ein anliegender Daumen und ein Becher zwischen
   Fingerkuppen sind mit diesem Modell nicht darstellbar.

Nicht erneut geprüft nach dem Armumbau: `opening_flow_test` (bricht in dieser Umgebung nach 400 s ab, weil die
Werkstatt-Backen `valdora_taberna_01`/`valdora_fabrica_01` fehlen; Ausgangswert unbekannt) und die schon zuvor
scheiternden Tests aus dem Übersichtslauf.

## Feste Welt

`prototype/tests/valdora_solid_world_test.gd` baut die echte Welt und führt die echte Spielersteuerung im Gehen
und Rennen an jede freie Seite jedes festen Körpers im Umkreis von 60 m.

| Messung | Ergebnis |
|---|---|
| Feste Körper | 325: 184 Wände, 73 Möbel, 67 weitere, der Brunnen |
| Anläufe | 1824 |
| Prüfungen | 3665 von 3665 bestanden |
| Größte Überlappung am Ende eines Anlaufs | 0,48 cm |
| Familienhaus | hinaus, hinein, hinaus, hinein durch die Tür, Boden auf Haushöhe |
| Gegenprobe „Spieler ohne Kollision" (`--probe-ghost`, 6 Körper) | 48 Fehler |

Die Prüfwelt stellt zurückgehaltene Bewohner als unsichtbare Kollisionskörper auf; im Spiel verhindert die
Besetzungssperre diesen Zustand. Die Marke im Haus liegt deshalb neben der Türachse.

## Rollen ohne freigegebenes Modell

decimus, aelia, varro, aurelia, fabius, cassia, quintus, drusa, julia, silvanus, severus, valeria, antonia,
livia, cassian, aulus, titus, flavia, marius, sabina, gaius, nerva, priscilla, octavia, publius, lucius,
sergius, rufina, marcellus, tullia, domitius, bassa, felix, gaia, hilarus, irena, leontius, mina, naso,
terentia, licinia.

Es wurde nichts ersetzt und kein Modell erzeugt. Ob dafür Meshy-Guthaben verwendet wird, entscheidet der
Eigentümer.

## Pflichtprüfungen

`tools/ci/valdora_world_acceptance_gate.py` führt jede Prüfung in einem eigenen leeren Profil aus und besteht
nur ohne Skriptfehler, mit Erfolgsmarke und ohne Fehlerzeile.

| Prüfung | Lokal | GitHub (`valdora-gait-contact-gate.yml`) | GitLab (`valdora-gait-contact.yml`) |
|---|---|---|---|
| `cast` | schlägt an (41 Rollen) | Schritt vorhanden | `valdora-cast` |
| `solids` | besteht | Schritt vorhanden | `valdora-solid-world` |
| `grasp` | **schlägt an** (Finger und Handwurzel bis 19,0 mm in den Griffen) | Schritt vorhanden | `valdora-well-grasp` |
| `combat` | schlägt an (Rigs fehlen) | Schritt vorhanden | `valdora-combat-contact` |
| `arena` | besteht | Schritt vorhanden | `valdora-combat-contact` |
| Sohlenkontakt | besteht | Schritt vorhanden | `valdora-gait-contact` |

Ein fehlendes Original, ein verbotener Ersatz, ein fehlendes Rig, ein offener Griff, ein Griff durch das Holz
und ein Gang durch eine Wand lassen die jeweilige Prüfung scheitern.

## Übersichtslauf über die Godot-Tests

Ein Lauf aller 305 Testskripte, jedes in einem leeren Profil, wurde nach 141 Skripten durch einen Neustart der
Arbeitsumgebung abgebrochen und nicht wiederholt: 82 endeten mit Rückgabewert 0, 59 mit einem Fehler (darunter
die schon bekannten `formation_stride_contact_test`, `core_gait_calibration_test`, `i01_flow_test`,
`i01_playthrough_test`, `i03_flow_test`, `market_r01_visual_test`). Ein falsches Grün fiel auf:
`formation_agents_test` meldet Erfolg, obwohl ein Teiltest mit einem Skriptfehler abbricht
(`formation_agents_test.gd:498`, Netz nicht geladen). 164 Skripte sind nicht gelaufen.

## Was für eine Freigabe fehlt

1. Die beiden Elternmodelle privat bereitstellen (verbundener Rechnerordner oder privater Speicher), per SHA-256
   prüfen und integrieren.
2. Freigegebene Modelle für Cassia und die übrigen 38 Rollen, oder eine Entscheidung, welche Rollen in der
   ersten Mission auftreten.
3. Modelle mit Fingergelenken für alle, die etwas greifen; Finger und rechte Hand des Jungen im Quellmodell
   nacharbeiten.
4. GitHub-Abrechnungssperre aufheben und die GitLab-Pipeline einmal ausführen.
5. Durchspielen von Hand und Prüfung auf Android.
