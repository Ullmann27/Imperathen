# I-01 · Becher-Einstieg: Regie, drei Eröffnungen, Prüfung, Entscheidung (10.12.2026)

Stand: **Entscheidungsvorlage mit Umsetzungsplan.** Dieses Dokument startet keinen Build
und ist keine Abnahme. Umgesetzte Teile werden im Arbeitszweig einzeln committet und
am gerenderten Bild belegt; offene Entscheidungen für Heinz stehen am Ende von Abschnitt 6
der Entscheidung.

Entstehung (getrennte Rollen nach Heinz' Auftrag „Der Anfang muss fesseln“):
1. **Regie** legt Gefühl, offene Frage, Bildsprache und Messlatte fest.
2. **Drei Autoren** schreiben unabhängig je eine Eröffnung: persönliche Spannung,
   unerwarteter Vorfall, Marcus handelt früh.
3. **Narrative Design** prüft Figurenziele und Kanon, **Gameplay/Animation** prüft die
   Machbarkeit im vorhandenen Code und Bestand (nur Meshy-Clips, Spielstand v4).
4. **Auswahl** bewertet nach Neugier, Charakterisierung und Machbarkeit und schreibt die
   verbindliche Szenenfolge.

Alle Rollen haben nur gelesen; Codeänderungen folgen getrennt.

---

## A. Regie

REGIE I-01 · Einstieg nach dem Prolog

GEFÜHL
- Sekunde 0–30: Nach Regen und Marschtritt ist plötzlich alles nah. Wärme mit einem Riss: ein enges, vertrautes Haus, Brot, Feuer, aber die Erwachsenen sind eine Spur zu still. Der Spieler fühlt sich geborgen und wird zugleich wachsam.
- Sekunde 30–60: Zugehörigkeit durch Tun. „Ich werde hier gebraucht, und ich habe etwas gesehen, das mir keiner erklärt.“ Neugier, keine Angst.

OFFENE FRAGE
„Worüber schweigen Vater und Mutter heute Morgen?“ Die Kolonne aus dem Prolog ist nur als Ton von der Straße da und wird nie zum Gesprächsthema. Die Frage ist alltäglich (Arbeit, Geld, Nachbarn) und lässt sich in Band 1 früh teilweise beantworten. Keine Prophezeiung, kein Hinweis auf Reiter oder Tod.

BILDSPRACHE
- Licht: zwei Farbtemperaturen. Warm sind Herd und Tisch. Kühl und grau sind Nordfenster und Tür, also die Seite von Straße und Regen. Die Becher stehen an der Grenze dazwischen. Kein Fülllicht, das beides einebnet.
- Tiefe: Jede Einstellung im Innenraum hat drei Ebenen. Vorn Hände und Becher, in der Mitte die sprechende Figur, hinten eine zweite Figur (Tür, Hof, Fenster). Reaktionen geschehen in der Tiefe, nicht durch Schnitt.
- Raumton: Der Regen aus dem Prolog wird zum Tropfen von der Traufe (Tonbrücke statt Schwarzbild). Dazu Feuer, Brotkruste, Silvanus' Hämmern im Hof und sehr fern Karren und Marschtritt. Spannung entsteht durch Wegfall: Das Hämmern setzt aus. Keine Musik vor der Übergabe der Kontrolle.
- Schnitt: eine ruhige Totale, danach nur auf Blicke und Reaktionen schneiden. Reaktionen eine Sekunde länger halten als Sätze. Keine Schwenks zur Blickführung; Bewegung kommt von den Figuren.

MESSLATTE (geprüft am gerenderten Bild im Fold7-Format, nicht an grünen Tests)
1. Ort und Zeit sind bis Sekunde 10 ohne Texttafel lesbar: Familienhaus, Morgen, nach dem Regen.
2. Offene Frage bis Sekunde 30, Stummtest: Ohne Ton und Untertitel benennt ein Zuschauer eine konkrete Unstimmigkeit (Innehalten, abgewandter Blick, Weiterarbeiten statt Antworten).
3. Kontrolle spätestens bei Sekunde 50 nach Prologende. Bis Sekunde 75 folgt eine Handlung mit eigener Entscheidung oder Beobachtung, nicht „geh zum Marker“.
4. Becherprobe: Der Becher löst vor jeder Erklärung eine sichtbare Reaktion einer zweiten Figur aus. Sonst wird er gestrichen.
5. Einstellungsliste: Jede Einstellung hat eine Zeile „verrät“ oder „verändert“. Fehlt der Eintrag, fliegt die Einstellung. Keine Einstellung dauert länger als 7 s ohne neue Information.
6. Innenleben: Für Julia und Silvanus lässt sich aus dem Bild je ein Satz zu „will“, „verbirgt“ und „tut anders als die anderen“ ablesen. Höchstens eine bewusste Geste pro Figur und Einstellung, kein sichtbar wiederholter Clip.
7. Führung ohne Lautstärke: Neue Information kommt über Licht, Tiefe oder Ton, nicht über Schwenk oder Musik.
8. Naht ins Spiel: Übergabe ohne Schwarzblende oder Ladebild. Kamera und Licht bleiben, die Figuren laufen in vorhandenen Meshy-Clips weiter. mother_morning, fill_water und father_morning bleiben unverändert.

Hinweis: Die Regel „am Bild prüfen, nicht an grünen Tests“ stammt nicht aus dem Auftrag, sondern aus der gespeicherten Rückmeldung feedback_bild_vor_test im Nutzerspeicher. Grundlage für Kriterium 3: VID-A in prototype/scripts/story/i01_film.gd erreicht die Wahl derzeit nach etwa 28 s und braucht dann 6,5 s für die Reaktion. Im Repository wurde nichts geändert.

---

## B. Entscheidung (verbindliche Fassung)

# I-01 · Regieentscheidung „Ein Denar im Vaterbecher“ (verbindliche Fassung)

**Kurzfassung:** Grundlage ist PERSOENLICH. Die Becherprobe rückt in den Film und gilt damit für jeden Weg. Sie braucht keine Requisiten in Erwachsenenhand: Ein harter Hammerschlag am Türpfosten lässt die einzelne Münze in Silvanus' Becher klirren, und beide Eltern erstarren. Aus MARCUS kommt der Brunnen-Beat (Loch zuhalten, hinkender Tritt aus dem Stall). Marcus ist dazu im Film als Ruf von draußen zu hören. Die Kontrolle geht bei **39,2 s** an den Spieler. Das Spielstandschema bleibt v4, kein Ereignis und keine Aktions-ID kommt hinzu. Im Repository habe ich nichts geändert.

---

## 1. Begründete Wahl

| Eröffnung | (a) schnell neugierig | (b) Figuren, Marcus besonders | (c) im Spiel inszenierbar | Summe |
|---|---|---|---|---|
| PERSOENLICH | 6 – stiller Haken; Becherprobe erst bei ~44 s und nur auf dem Weg „Helfen“ | 6 – Eltern 8, Marcus 2 | 7 – Hauptmoment ist Ton und Blick, Schema v4 bleibt, 11–15 PT | **19** |
| VORFALL | 9 – Hammer bricht ab, Fremder an der Tür, beste Becherprobe | 4 – Silvanus widersprüchlich, Julia (N2) spricht ihr Geheimnis aus, Marcus nur als Zeile | 3 – Schema v5, kein Übergabe-Clip, Laufwege für Decimus, 15–19 PT | **16** |
| MARCUS | 7 – Griff über die Lichtkante ist gut lesbar | 6 – Marcus 9, Eltern-Geheimnis im Bild nicht ablesbar | 5 – Schema v5, Marcus im Haus, pick_up passt nicht zum Regal, 14–18 PT | **18** |
| **Endfassung (Schätzung)** | 8 | 8 | 6 | **22** |

**Was den Ausschlag gibt:**
- VORFALL scheidet unabhängig von den Punkten aus. Ein Amtsträger an jeder Tür direkt nach dem Legionsprolog wirkt wie Gefahr. Die Bibel will I-01 „bevor Gefahr existiert“, und die Rolle von Decimus in der I-16-Ermittlung (valdora_raid.json) würde verfälscht.
- MARCUS beantwortet die Regiefrage „Worüber schweigen Vater und Mutter?“ kaum und nimmt I-03 die Einführung von Marcus.
- Nur PERSOENLICH stellt genau die Elternfrage (Geld, Arbeit, Nachbarn), hält die Frage bis I-04 offen und lässt den Spielstand unberührt.
- Die Bewertungen stimmen überein: Narrative 7 / 6 / 5,5, Machbarkeit 6 / 4 / 5.

**Übernommen**, nur weil es die Machbarkeit nicht gefährdet:
- Aus VORFALL:
  - Die Becherprobe kommt in den Film, vor jede Erklärung und auf jedem Weg. Statt Übergabe zwischen Erwachsenen löst sie ein Schlag aus.
  - Das Hämmern kehrt langsamer zurück.
  - WindowKey wird kühl, CameraFill entfällt, das Licht bleibt bei der Übergabe.
  - Die Zielleiste erscheint erst nach der ersten Handlung.
- Aus MARCUS:
  - Das Eimerloch als erste Spielentscheidung am Brunnen (eigener `kneel`-Clip des Jungen, Strahl über das vorhandene `water_between`).
  - Der Stall nur als Ton, in hinkendem Takt.
  - Marcus als der Laute, wo alle schweigen.
  - Hämmern und Ochse nur als Ton.

**Verworfen**, weil nicht machbar oder gegen den Kanon:
- Decimus und jede Becherübergabe zwischen Erwachsenen.
- Marcus im Haus und der Becherzustand „marcus“ (würde Schema v5 erzwingen).
- Teilung der Aufnahme `I-01.contact.marcus`.
- Marcus in der Sichtachse vom Haus aus: Es gibt keine.
- Liegendes Aufwachen (`wake_up_and_look_up`): Es gibt keinen Liegemechanismus.
  *Nachtrag 10.12.2026:* Inzwischen umgesetzt in `prototype/scripts/world/village/i01_wake.gd`. In E1 schläft der Junge auf dem Familienlager (`sleep_normally`), in E2 wacht er dort auf (`wake_up_and_look_up`). Beides sind gekaufte Meshy-Clips. Ab E3 steht er am Tisch, der Schnitt ist die Ellipse.
  Das Aufstehen (`stand_up_1`) bleibt draußen: Vom Lager aus verdecken Tisch und offener Türflügel den Vater in der Tür (gemessen). Außerdem liefe es nur außerhalb des Bildes.
- Silvanus trinkt (`sit_and_drink`, `stand_and_drink`).
- Neue Ereignis-IDs `I-01.cup.coin` und `I-01.coin.table`.

**Autorenwissen, wird in I-01 nie ausgesprochen:**
- Im Vaterbecher auf dem oberen Brett liegt über Nacht das Haushaltsgeld. Gestern waren es drei Denare.
- Silvanus hat Sextus zwei davon für neue eiserne Angeln der Haustür gegeben, sofort und bar. Sextus hätte gewartet.
- Übrig ist ein Denar, der für Cassias Bestellung. Julia weiß es und fasst den Becher heute nicht an.
- Die Tür hängt seit dem Regen schief. Silvanus schlägt am westlichen Angelpfosten die Angeln ein. Der Pfosten steht rund 2 m vom Becherbrett an der Westwand entfernt (Angel bei −0,575 | 2,15, Brett bei −2,32 | 1,05).
- Auf dem Becherbrett steht eine Öllampe (`oil_lamp` auf `cupshelf`). Daneben liegt das Südfenster. Die Becher stehen damit physisch an der Grenze zwischen warm und kalt.

---

## 2. Finale Szenenfolge

**Regeln für VID-A:**
- t = 0 ist das Ende des letzten Prologbilds. Es gibt keine Musik, keine Schwenks und keine Kapitel- oder Ortszeile im Film; „Familienhaus“ erscheint erst nach der Übergabe im HUD.
- Beatdauer = Aufnahme + Halten. Die Lesezeitformel `2 s + Zeichen/17` gilt in VID-A nicht. Sonst dauern JOKE 9,9 s und BED 10,7 s, und die Wahl läge rechnerisch bei rund 34,8 s statt der in der Regie genannten etwa 28 s.

| t (s) | Einstellung · Shot · Beat | Bild (vorn / Mitte / hinten) | Ton | verschweigt | verrät / verändert | Kontrolle |
|---|---|---|---|---|---|---|
| 0,0–6,0 | E1 ruhige Totale · `i01_room_door` (neu) · `i01_a_room` stumm | Brot und Tischkante im Warmen / Julia steht am Tisch, Hände unter der Bildkante (`idle`) / offene Tür im grauen Licht, nasse Schwelle, Silvanus mit dem Rücken zum Raum am Angelpfosten | Prologregen wird ohne Schwarzbild zum Tropfen von der Traufe (Überblendung 0–1,5 s). Feuer, Messer in Brotkruste, Hämmern etwa alle 1,6 s. Fern Karren, der Marschtritt verklingt bis 5 s | – | Familienhaus, Morgen nach dem Regen. Mutter im Warmen, Vater im Kalten, jeder arbeitet für sich | keine |
| 6,0–9,0 | E2 nah · `i01_bed` · `i01_a_wake` stumm | Deckenrand / Junge am Lager, eigener Clip `look`, sieht beim Schlag zur Tür / Julia unscharf | wie E1 | – | Wir sind der Junge, eben wach | keine |
| 9,0–14,3 | E3 über die Schulter des Jungen · `i01_door_ots` (neu) · `i01_a_joke` (Schnitt bei 0,70) | Schulter / Silvanus spricht in der Tür über die Schulter, höchstens eine Geste / grauer Hof | I01_A_JOKE (7,04 s), das Hämmern pausiert | – | Wärme: Der schiefe Becher gehört dem Jungen, der Vater sucht Kontakt | keine |
| 14,3–16,5 | E4 Reaktion · `i01_react_julia` | Brot / Julia hält den Kopf unten und arbeitet weiter / kühle Nordwand | Satzende, das Messer schneidet über die Pointe | warum sie nicht lacht | Riss: Die Mutter lacht nicht | keine |
| 16,5–21,0 | E5 Julia in der Tiefe · `i01_julia_door` (neu) · `i01_a_wait` stumm | Brot und Messer / Julia, Kopf unten / Silvanus dreht sich halb zum Raum, wartet 1,5 s, wendet sich ab (Meshy-Wendeclip; fällt er am Bild durch, wird gedreht im Schnitt) | nur Traufe und Messer, bei 20,8 s ein einzelner härterer Schlag | was er erwartet hat | **Stummtest 1:** Der Vater wartet auf eine Antwort, die Mutter gibt keine, der Vater dreht ab | keine |
| 21,0–23,5 | E6 Insert, Blick des Jungen · `i01_shelf_cups` · `i01_a_clink` stumm | drei Becher auf der Licht-grenze zwischen Öllampe und Südfenster, in der Mitte Silvanus' Becher. Das Requisit bewegt sich nicht | Nachhall des Schlags, dann **ein** heller Münzton in Ton und kurzes Nachrasseln, dann nichts | was darin liegt | Der Becher antwortet dem Hammer: Darin liegt etwas, und es ist allein | keine |
| 23,5–27,0 | E7 · `i01_julia_door` · `i01_a_hush` stumm | Messer liegt still / Julia hält inne, ihr Blick geht **zur Tür**, nicht zum Becher und nicht zum Jungen / Silvanus steht still, Hammer gesenkt | Messer bricht ab, 2,5 s nur Traufe und Feuer | beide, was der Ton bedeutet | **Becherprobe und Stummtest 2:** Die Mutter erstarrt und sieht zur Tür, der Vater steht still, keiner spricht | keine |
| 27,0–29,5 | E7 läuft weiter · `i01_a_call` | wie oben, Julias Blick löst sich | von draußen, Nordseite, fern: Kurbel, Wasserklatschen, Marcus ruft **I01_A_MARCUS_CALL**. Bei 29,0 s setzen Hämmern (langsamer, leiser) und Messer wieder ein | – | Die Welt draußen bricht die Stille; einer ist laut, wo alle schweigen | keine |
| 29,5–34,4 | E8 über die Schulter des Jungen · `i01_bed` · `i01_a_bed` (0–0,50) | Schulter / Julia wendet sich dem Jungen zu, eine Spur zu normal / Wand | I01_A_BED (8,71 s), das Hämmern bleibt langsam | alles | Sie überspielt. Bei „Regal“ (≈ 33,8 s) geht ihr Blick kurz zum Brett und zurück | keine |
| 34,4–37,1 | E9 · `i01_react_boy` (0,50–0,78) | – / Junge hört zu / helles Türlicht, Silvanus' Rücken | BED läuft | – | Der Junge hat beide im Blick | keine |
| 37,1–39,2 | E10 = Startpose der Spielkamera · `i01_choice`-Rahmung (0,78–1,0) | Schulter / Julia wartet / kühles Türlicht fällt seitlich ins Bild, Brett oder Tür am Rand lesbar (am Fold7-Bild festlegen) | Satzende ≈ 38,2 s, 1,0 s Halten | – | Angebot: helfen, reden, hinaus | **Übergabe bei 39,2 s** ohne Schnitt, Knopf, Zielkarte oder Lichtsprung |

Dauert Marcus' Ruf länger als 2,0 s, wird E7 (stumm) so gekürzt, dass die Übergabe bei höchstens 40 s bleibt.

### Spiel ab 39,2 s

Die Wahl fällt durch Hingehen; die Aktions-IDs bleiben gleich. Die Hinweise erscheinen erst in der Nähe des jeweiligen Orts: Julia, Brett, Tür.

| Zeit | Weg „Helfen“ (Brett) | Weg „Reden“ (Julia) | Weg „Hof“ (Tür) |
|---|---|---|---|
| 39–44 s | Gehen, ≈ 3,5 m | Gehen, ≈ 1 m | Gehen, ≈ 3 m |
| ≈ 44 s | `i01_help`, Raumzeile I01_A_REACT_HELP (6,8 s) | `i01_talk`, I01_A_REACT_TALK (7,8 s). Bei „Der Brunnen ist gleich draußen“ geht Julias Blick zum zweiten Mal zur Tür | `i01_yard`, I01_A_REACT_YARD (3,7 s) aus der Tiefe |
| ≈ 51–57 s | `i01_take_cups`: Münzton im Stapel. Julia hält inne, Blick zur Tür, das Hämmern setzt aus, 1,5 s Stille, dann **I01_A_KEEP »Lass ihn drin.«**. Ab ≈ 57 s hämmert Silvanus langsamer | Becher bleiben sichtbar im Regal, bis der Junge das Haus verlassen hat (nur Darstellung) | Am Vater vorbei: Das Hämmern setzt aus, Silvanus sieht ihn an und sagt nichts. Er schlägt erst weiter, wenn der Junge draußen ist |
| bis 75 s | Beobachtung erfüllt. Weiter: Becher abstellen (leiser Münzton bei Silvanus' Becher), Krug, Brunnen | Eigene Wahl und Beobachtung erfüllt (sie gibt Arbeit statt Gespräch). Weiter: Krug, Brunnen | Traufe, Kurbel, hinkende schwere Tritte. Marcus mit leckendem Eimer (≈ 13 m), Gespräch ≈ 60 s, **Entscheidung ≈ 68 s** |

### Brunnen-Beat (jeder Weg, solange `contact_open("marcus")`)

**Bild:** Marcus mit eigenen Clips an seinem vorhandenen Platz, der Brunneneimer am Boden. Aus einem seitlichen Loch spritzt Wasser (`water_between`). Von dort, wo Marcus nicht hinsieht, kommen schwere, ungleichmäßige Tritte und ein dumpfer Schlag gegen Holz.

**Dialog** „Marcus · am Brunnen“:
- `I-01.contact.marcus` (9,7 s, unverändert und ungeteilt)
- als eigener Absatz **I01_W_THUMB**
- Wahl: **„Das Loch zuhalten“** (Aktion `i01_contact_marcus`, bisher „Kurz zuhören und antworten“) oder „Weitergehen“

**Zuhalten** (etwa 6 s, Eingabe gesperrt, Spielkamera):
- Der Junge spielt `kneel` am Eimer, der Strahl versiegt.
- Die Tritte setzen wieder ein. Marcus sieht einmal hin (`look`) und sofort zurück.
- **I01_W_LOOKAWAY**, dann geht die Kontrolle zurück.

**Folgen:** nur die bestehenden. Gesprächsthema „contact“, I01_C_MARCUS, I03_A_HOOK_WELL und später I03_A_WORRY.

### Danach (Kette unverändert)

Krug → Brunnen → Einschenken → `i01_meal` → **VID-B** → mother_morning → fill_water → father_morning → VID-C → I-02 → I-03.

| VID-B Beat | Shot | Bild | Ton | verrät |
|---|---|---|---|---|
| `i01_b_table` (bestehend) | wie heute | wie heute | I01_B_TABLE | – |
| `i01_b_cups` (bestehend, 2,8 s) | `i01_cups_insert` | Die Münze liegt am Grund von Silvanus' Becher, auf jedem Weg | – | Sie ist noch da |
| `i01_b_coin` (neu, stumm, 2,2 s) | `i01_close_speaker` (Silvanus) | Er sieht in den Becher und hält inne | Feuer | Er hat sie gefunden |
| `i01_b_listen` (bestehend, vorgezogen) | `i01_react_julia` | Julia hält seinen Blick | – | Sie hat sie liegen lassen |
| `i01_b_coin_table` (neu) | Variante von `i01_cups_insert` | Die Münze liegt neben Julias Becher; der Griff fällt in den Schnitt | **I01_B_FOR_CASSIA** | Er gibt nach |
| `i01_b_sextus` und Rest | wie heute | – | I01_B_SEXTUS klingt jetzt wie eine Rechtfertigung | – |

**Teilantworten:**
- mother_morning (unverändert): „er gehört der Bestellung, nicht dir“.
- I-03: Der Denar bezahlt Cassia.
- **I-04:** Nach I04_A_MEMORY spricht Sextus **I04_A_HINGES**. Danach folgt ein stummer Schnitt auf Silvanus, der wegsieht. Den Platz bestätigt die Leitung.

**Offen bleibt:** ob die Eltern je darüber reden und ob das Geld zurückkommt.

---

## 3. Figurenblatt

| Figur | will | verbirgt | tut anders | im Bild ablesbar |
|---|---|---|---|---|
| **Julia** | einen gewöhnlichen Morgen; der Junge soll unbesorgt hinausgehen und Cassias Bestellung bezahlt werden | dass nur ein Denar übrig ist, und ihren Ärger, dass Silvanus bezahlt hat, ohne zu fragen | arbeitet weiter, wo andere innehalten; lacht nicht; sieht beim Klirren zur Tür; lässt den Becher sprechen (»Lass ihn drin.«) statt selbst | will: hält den Morgen in Gang (Brot, Frage an den Jungen) · verbirgt: Blick zur Tür, zu normaler Ton · anders: Messer über die Pointe (E4/E5) |
| **Silvanus** | dass Julia lacht; dass die Tür heute gerade hängt; niemandem etwas schulden | dass er die Angeln sofort mit dem Geld aus seinem Becher bezahlt hat | scherzt, wo alle schweigen; hört als Einziger auf zu arbeiten, bleibt aber mit dem Rücken zum Raum; legt die Münze wortlos hin | will: wartet nach dem Witz (E5) · verbirgt: Rücken zum Raum nach dem Klirren (E7) · anders: einziger Sprecher im kalten Licht |
| **Spielerjunge** | dazugehören, gebraucht werden, verstehen | bestimmt der Spieler: ob er das Klirren gehört hat und dass er lauscht | bewegt sich, während die Eltern stillstehen; hat als Einziger beide im Blick; entscheidet, wohin er geht | Blickträger (E2, E9) |
| **Marcus** | das Wasser heimbringen, bevor der Eimer leer ist, und jemanden, der mit anfasst | was im Stall seiner Familie los ist (der Ochse lahmt, wird in I-03 aufgelöst) | ist laut, wo alle schweigen; fragt keinen Erwachsenen, sondern sagt, was zu tun ist; redet schneller, wenn hinter ihm etwas zu hören ist | Ruf in die Stille (E7), Befehl am Eimer, ein Blick zum Stall und sofort weg |

Regel für alle Figuren: höchstens eine bewusste Geste pro Figur und Einstellung, kein sichtbar wiederholter Clip.

---

## 4. Sprachzeilen

**Neu (6):**

| Line-ID | Sprecher-ID | Text | Ort |
|---|---|---|---|
| I01_A_MARCUS_CALL | `marcus` | »Nicht schon wieder! Der Eimer leckt!« | VID-A E7, aus dem Off (Nordseite) |
| I01_A_KEEP | `julia` | »Lass ihn drin.« | Spiel, Weg „Helfen“, nach dem Münzton |
| I01_W_THUMB | `marcus` | »Daumen drauf, da, wo es spritzt – schnell!« | Brunnen-Dialog, zweiter Absatz |
| I01_W_LOOKAWAY | `marcus` | »Nicht hinschauen. Halt einfach fest.« | während des Zuhaltens |
| I01_B_FOR_CASSIA | `silvanus` | »Für Cassia.« | VID-B, `i01_b_coin_table`  **Zurückgestellt (10.12.2026):** 32 Seeds, beste WER 0,50; die Erkennung schreibt den Namen „Kasia“/„Kassier“, bei zwei Wörtern reißt das die Schwelle 0,12. Die Schwelle bleibt; die Zeile kommt mit VID-B zurück (längerer Satz oder Abnahme durch Hören). |
| I04_A_HINGES | `sextus` | »Die Angeln für eure Tür hat er mir gleich bezahlt, bar. Ich hätte gewartet. Schenken lässt er sich nichts.« | I-04 VID-A nach I04_A_MEMORY (Leitung bestätigt) |

Aufnahme mit dem vorhandenen lokalen Sprachgenerator, mit demselben Modell und denselben Referenzen wie die bestehenden Zeilen derselben Sprecher (Felder `model` und `reference_*` im Manifest). Danach ASR-Prüfung; keine bezahlten Dienste.

**Bestehende Zeilen bleiben:**
- I01_A_JOKE (jetzt aus der Tür).
- I01_A_BED (bleibt wahr: Die Becher stehen noch im Regal).
- I01_A_REACT_HELP, I01_A_REACT_TALK, I01_A_REACT_YARD mit unverändertem Text. Sie wandern aus dem Film ins Spiel und laufen dort als Raumzeile.
- I-01.contact.marcus (ganz), alle I01_B_* einschließlich I01_B_TABLE und I01_B_SEXTUS, alle I01_C_*.
- I-01.mother_morning (Aufnahme a771eeeb079f266c), fill_water, father_morning: alle unverändert.
- I03_A_HOOK_WELL („zugehört, als der Eimer leckte“ passt auch zum Zuhalten), I03_A_WORRY, I04_A_MEMORY.

**Entfallen:**
- I01_A_TABLE aus VID-A. Text und Aufnahme bleiben im Bestand, die Zeile erklärt nur.
- Der Film-Wahlbeat „Was tust du zuerst?“ (keine Sprachzeile).
- Optionslabel „Kurz zuhören und antworten“, ersetzt durch „Das Loch zuhalten“.

---

## 5. Umsetzungsplan für den Entwickler

**Vorbedingung:** `opening_director.gd`, `village_person.gd` und `meshy_character_registry.gd` haben nicht eingecheckte Parallel-Änderungen; die Zeilenangaben der Prüfungen haben sich verschoben. Vor jeder Änderung die Köpfe und die Parallelarbeit abgleichen. `village_person.gd` bleibt möglichst unberührt; genutzt werden nur `set_gaze_target`, `set_work_gaze`, `can_play` und vorhandene Clips.

**Unveränderlich:**
- Screenplay v4: `KEYS`, `fresh_state`, `validate`, `expected_events`, `migrate`.
- Alle Aktions- und Ereignis-IDs. Die Obergrenze von 24 Ereignissen wird nicht berührt.
- Die Save-Schritte mother_morning, fill_water und father_morning.

**Neu sind nur:** Darstellungsflags, Shot- und Beat-IDs, Line-IDs und Sequenzversionen.

### Phase 1 · Bausteine

1. **`scripts/audio/room_sound.gd`** (neu, gehört Welt oder main, nicht dem Regisseur, damit es über `_release_opening` hinweg läuft)
   - Pool von `AudioStreamPlayer3D` mit eigenem Bus „Raum“.
   - Schleifen: Traufe, Feuer, Kruste/Messer an Julia, Hämmern mit den Zuständen `regular`, `pause` und `slow`, hinkender Tritt am Marcus-Ort.
   - Einzelereignisse: harter Schlag, Münzton, Kurbel, Wasserklatschen, Karren, Marsch.
   - Zustände werden aus dem Spielstand abgeleitet und nicht gespeichert. Nach VID-A gilt das Hämmern als `slow`, solange Silvanus an der Tür steht.
   - Rückfallnote: Ist das am Fold7 nicht hörbar sauber zu mischen, wird es nicht über Musik gelöst.
2. **`tools/audio/synth_sfx.py`**
   - Neue Materialien `clay` (Tonbecher) und `coin` (kleine Silberscheibe, hohe Moden, kurz).
   - Neue Erzeuger: Tropfen, Feuerknistern, Kruste, Karren, ferner Marsch (Ableitung aus `footstep`), Hinken (schwere, ungleiche Doppeltritte auf Stroh).
   - Der Hammer nutzt das vorhandene Paar `metal_wood` (heavy/light), die Kurbel `crank`.
   - Ausgabe nach `prototype/assets/audio/sfx/room/` mit Einträgen in `sfx_manifest.json`, mit festen Seeds.
3. **Raumzeilen-Spieler** (in `main.gd` oder als neue Datei `scripts/audio/room_line_player.gd`)
   - Spielt aufgenommene Zeilen bei `screen == "playing"`: `VoiceLines.find`/`stream_for` plus vorhandener `FaceDriver`, HUD-Untertitel, keine Eingabesperre.
   - Zeilen-Zeitmarken können Blick-Cues auslösen (Julias zweiter Blick zur Tür).
   - Wird genutzt für REACT_*, I01_A_KEEP und I01_W_LOOKAWAY.
4. **Cue-Spur im Film** (`scripts/cinematic/opening_director.gd`)
   - Pro Beat eine Liste `cues: [{at, kind: sfx|gaze|turn|clip|tone, ...}]`, abgetastet über die Filmzeit. Es gibt keine Laufwege.
   - Beim Überspringen oder bei einem Sprung auf Beat N gilt der Endzustand aller Cues vor N.
   - Blicke: Vorrang hat ein Meshy-Clip (Julia `look`, Silvanus Wendeclip aus der Bibliothek nach Abnahme am Bild) mit Wurzeldrehung am Schnitt. Das vorhandene `set_gaze_target` nur in seiner heutigen Form. Ist ein Blick nicht ohne neue Pose lesbar, wird er durch einen Schnitt ersetzt. Pro Punkt höchstens 2–3 Versuche, dann gilt der Rückfall.
5. **Silvanus an der Tür**
   - `scripts/story/i01_three_cups.gd` `presentation()`: neu `silvanus_at_door` (status `pending`, `i01_meal == "pending"`, `completed == 0`). `silvanus_at_table` gilt nur noch bei `i01_meal == "done"`, solange status `pending`.
   - POINTS: neu `silvanus_door` als Richtwert innen am westlichen Angelpfosten, Welt ≈ (−13,35 | 12,9), und `home_door` ≈ (−13,0 | 12,6). Beides am Bild festlegen; der Durchgang muss mindestens 0,6 m frei bleiben.
   - `scripts/world/companion_world.gd` `home()`: Türmarke bei `silvanus_at_door`, Ausrichtung über `set_work_gaze` auf den Pfosten.
   - `opening_director.gd` `_face_family`: Ausnahme für Silvanus in VID-A, er wird nicht zur Familie gedreht.
   - `scripts/world/village/breakfast_acting.gd`: unverändert, es greift ohnehin erst bei `silvanus_at_table`.
   - Der Platzwechsel von der Tür an den Tisch liegt unter dem ersten Schnitt von VID-B.
6. **Wahl durch Hingehen** (`i01_three_cups.gd`)
   - Optionen in `I-01.json` bekommen einen Ort: talk → `julia_table` (≤ 1,8 m), help → `home_shelf` (≤ `POINT_RANGE`), yard → `home_door` (≤ `POINT_RANGE`).
   - `reason()` prüft je Option ihren Ort. `interactables()` liefert für `i01_choice` drei Einträge.
   - `hud_place()` kennt `home_door`. `village_childhood.gd` POINTS werden nur gespiegelt, falls das HUD sie nutzt.
7. **Übergabe** (`scripts/main.gd`)
   - Sequenz-Flag `auto_handoff`: Der angehängte `objective_handoff` läuft ohne Knopf „Selbst spielen“ weiter.
   - Die Kamera-Rückgabe über `_last_character_view` und `begin_story_camera_return` bleibt. Bei „Bewegung reduzieren“ gibt es einen harten Schnitt ohne Schwarz.
   - Die Zielleiste erscheint erst nach der ersten I-01-Aktion oder nach 20 s ohne Handlung.
8. **Licht** (`opening_director.gd` `_apply_interior_rig` und `finish`)
   - WindowKey kühl (Richtwert 0,74 / 0,82 / 0,95).
   - CameraFill in I-01-Shots aus.
   - HearthWarm am Bild der Öllampe auf dem Becherbrett zuordnen. Heute sitzt es bei Tisch + (−1,25 | 0,55 | 1,95), also in der Südwestecke; der gebaute Herd steht laut `household_designs.gd` (HEARTH) in der Südostecke bei (1,62 | 1,50).
   - Das Rig wandert in ein weltgeführtes Raumlicht (z. B. in `i01_props.gd` oder als neue Datei `i01_room_light.gd`). Es bleibt an, solange I-01 aktiv ist und der Spieler im Haus steht.
   - Die Filmfarbkorrektur wird in E10 auf 0 gefahren, damit `finish()` keinen Sprung erzeugt. Schatten im SafeVegetation-Pfad bleiben aus. Die Leistung auf dem Fold7 messen.

### Phase 2 · Film

9. **`scripts/story/i01_film.gd`**
   - `vid_a()` mit den Beats `i01_a_room`, `i01_a_wake`, `i01_a_joke`, `i01_a_wait`, `i01_a_clink`, `i01_a_hush`, `i01_a_call`, `i01_a_bed`, jeweils mit Cues.
   - Ohne `i01_a_table`, Wahlbeat und Reaktionsbeat.
   - Felder `hold` statt Lesezeitformel; `SPEAKERS` um `marcus` ergänzen; leere Kapitel- und Ortszeile im Overlay.
   - `version` 3 → 4.
   - `vid_b()`: `i01_b_coin` und `i01_b_coin_table` einfügen, `i01_b_listen` vorziehen, `version` 2 → 3.
10. **`opening_director.gd`**: neue Shots `i01_room_door`, `i01_door_ots` und `i01_julia_door` in `SHOT_IDS` und `I01_SHOTS` sowie in `_i01_framing`, mit Anker `i01_door`. Kamera in I-01 ruhig halten, keine Schwenks. Die Besetzung bleibt player, julia, silvanus; Marcus ist im Film nur Ton, es gibt kein LOD-Risiko.
11. **`scripts/cinematic/opening_checkpoint.gd`**: Die Sequenzversion wird mitgespeichert. Weicht sie bei `childhood_home` oder `i01_vid_b` ab oder fehlt sie, startet VID-A bei Beat 0; VID-A schreibt nichts in den Spielstand. VID-B wird über `restore()` ab Beat 0 neu aufgebaut. Andere Sequenzen bleiben unverändert.
12. **`scripts/story/opening_story.gd`** `childhood()`: VID-A nur bei leerem `i01_path`. Alte Stände mit gesetztem Weg laufen direkt im Spiel weiter (Sequenz ohne Beats).
13. Prolog-Ende: Der letzte I-00-Beat bekommt Regen- und Marschschleife aus `room_sound`. Prüfen, dass zwischen I-00 und VID-A weder ein Schwarzbild noch eine Texttafel erscheint.

### Phase 3 · Spiel

14. **`scripts/world/village/i01_props.gd`**
    - Münz-Requisit aus `assets/legio/household_denar.glb`, verkleinert. Der Ort wird aus dem Zustand abgeleitet:
      - `i01_meal == "pending"`: in Silvanus' Becher, egal ob auf dem Brett, in der Hand oder auf dem Tisch; nach dem Einschenken unter Wasser.
      - Mahlzeit erledigt oder I-01 vollständig, solange `completed == 0`: neben Julias Becher. Während VID-B vor `i01_b_coin_table` gilt eine Filmübersteuerung, analog zu `settle_film_pour`.
      - `completed ≥ 1`: ausgeblendet, dann führt `mission_documents.gd` den Denar. Nie zwei Münzen gleichzeitig.
    - Signale für den Münzton bei `i01_take_cups` und `i01_place_silvanus`.
    - Weg Reden/Hof: Die Becher bleiben sichtbar im Regal, bis der Junge das Haus einmal verlassen hat. Das ist reine Darstellung; beim Laden springen sie direkt an den Tisch.
15. **`main.gd`** (Marcus-Zweig um „Marcus · am Brunnen“)
    - Text = Kontaktzeile + Absatz I01_W_THUMB.
    - Label „Das Loch zuhalten“, Aktion `i01_contact_marcus`.
    - Nach Erfolg der Zuhalte-Beat: `kneel`, Strahl aus über `scripts/world/village/i01_water_motion.gd` (`water_between`, `bucket_at`), Hinken, Marcus `look`, I01_W_LOOKAWAY. Antippen verkürzt ihn auf den Endzustand.
    - Ist der Kontakt erfolgt, steht der Eimer ohne Strahl da.
    - Der Brunneneimer tropft im ganzen I-01 leicht, auch bei `i01_well`.
    - Marcus wird nicht versetzt. Woher der Stallton kommt, entscheidet die Leitung, weil Marcus' Elternhaus im Layout nicht festgelegt ist. Bis dahin kommt er aus Richtung Gasse hinter seinem Platz.
16. **Help-Weg:** Ablauf aus Abschnitt 2; Raumzeilen und Cues laufen nur über den Raumzeilen-Spieler.

### Phase 4 · Daten, Stimmen, Folgemission

17. **`assets/story/missions/band1/I-01.json`**
    - Neue Lines.
    - Optionslabels und Orte für `i01_choice`, Objective-Text für die verzögerte Zielleiste.
    - Den veralteten Eintrag `open_decisions` zu mother_morning korrigieren.
18. **`assets/story/missions/band1/I-04.json`** und **`scripts/story/i04_film.gd`**: I04_A_HINGES nach I04_A_MEMORY, stummer Schnitt auf Silvanus; I-04-Version anheben.
19. **`assets/audio/voice/manifest.json`** sowie `lines/*.ogg` und `visemes/*.json` für die 6 neuen Zeilen.

### Phase 5 · Tests

20. **Bestehende Tests anpassen:** `i01_family_eyeline_test` (Ausnahme Silvanus), `i01_flow_test`, `i01_playthrough_test`, `i01_slice_test`, `childhood_integration_test`, `i01_cast_preflight_test`.
21. **Neue Tests:**
    - Taktung: Übergabe ≤ 40 s, keine Einstellung > 7 s ohne Cue, kein `await_choice` in VID-A.
    - Je ein Test für Wahl durch Hingehen, Münzableitung, Checkpoint-Version, Cue-Endzustand beim Überspringen und Spielstand-Unverändert (v4 wird gelesen und geprüft).
    - Alle neuen Zeilen sind als `recorded` gekennzeichnet.

| Fall | Verhalten |
|---|---|
| Überspringen VID-A | Sprung zur Übergabe, Endzustände aller Cues (Silvanus an der Tür, Hämmern `slow`, Becher und Münze im Regal, Raumlicht an, Farbkorrektur 0) |
| Überspringen VID-B | Wie heute bis zur offenen Themenwahl; die Münze liegt dann neben Julias Becher |
| Laden mit leerem Weg | VID-A ab gespeichertem Index, nur bei gleicher Version, sonst ab 0 |
| Laden mit gesetztem Weg | Kein VID-A, weiter im Spiel; Darstellung aus dem Spielstand |
| Laden während oder nach dem Zuhalten | Kein Replay; Eimer ohne Strahl, Kontakt erfolgt |
| Neustart | `fresh_state` wie heute |

**Aufwand:** etwa 13–16 Personentage, davon etwa 8–10 für Bausteine. Gespart gegenüber den Entwürfen: Schema v5, Laufwege und Becher in Erwachsenenhand.

---

## 6. Abnahmetests

Alles wird am gerenderten Fold7-Bild abgenommen, auf Innen- und Außendisplay. Grüne Tests allein zählen nicht.

**Bildprüfung gegen die Messlatte:**
1. Bis 10 s ohne Text lesbar.
2. Unstimmigkeit bis 30 s benennbar.
3. Kontrolle bei höchstens 40 s, eigene Handlung bis 75 s auf allen drei Wegen.
4. Becherprobe bei 21–27 s.
5. Jede Einstellung hat einen Eintrag „verrät“ oder „verändert“ und dauert höchstens 7 s.
6. Ein Satz pro Feld des Figurenblatts aus dem Bild.
7. Keine Schwenks, keine Musik.
8. Bilddifferenz zwischen letztem Filmframe und erstem Spielframe: kein Schwarzframe, mittlere Helligkeitsänderung ≤ 5 %; die Figuren laufen in Meshy-Clips weiter.

**Ohne-Ton-Test:** VID-A stumm, ohne Untertitel und ohne Overlay, drei ungebriefte Personen.
- Erwartet bis 30 s: „Der Vater wartet auf eine Antwort, die Mutter reagiert nicht, er dreht ab“ und „Die Mutter hört auf und starrt zur Tür, der Vater steht still.“
- Bestanden, wenn mindestens 2 von 3 eine dieser Unstimmigkeiten konkret benennen.

**Ohne-Bild-Test:** nur Ton, Augen zu.
- Erwartet: Morgen zu Hause nach Regen (Tropfen, Feuer, Brot); jemand hämmert; ein Witz, auf den keiner lacht; ein harter Schlag und ein helles Klirren; alles hört auf; draußen ruft ein Junge, der Eimer leckt; die Mutter klingt betont normal.
- Bestanden, wenn mindestens 2 von 3 sagen: „Etwas klirrte, danach waren alle still.“

**Ungebriefte Prüfung:** Prologende bis Ende VID-B, jeder Weg mindestens einmal, mindestens drei Personen.

| Frage | Erwartete Antwort | Bestanden, wenn |
|---|---|---|
| Wer ist Marcus? | Der Nachbars- oder Freundesjunge am Brunnen; laut, eilig, sagt einem, was zu tun ist | mindestens 2/3 nennen ihn und einen Zug (laut, eilig, bestimmend) |
| Was wollte er? | Dass ich das Loch im Eimer zuhalte, damit er Wasser heimbringt; dazu bot er eine Abkürzung zum Markt an. Ergänzung: Ich sollte nicht zum Stall schauen | mindestens 2/3 nennen Eimer oder Hilfe |
| Welcher Moment blieb hängen? | Das Klirren im Vaterbecher und wie beide Eltern erstarrten, oder die Münze, „Für Cassia“ | mindestens 2/3 nennen Becher oder Münze; Legion oder Krieg darf nicht vorherrschen |
| Wann konnte man selbst handeln? | Gleich nach Julias Frage, nach etwa 40 s, ohne Knopf: Ich bin zum Brett, zu Julia oder zur Tür gegangen | alle nennen unter einer Minute; niemand erwähnt „Selbst spielen“ oder ein Menü |

**Offene Entscheidungen für Heinz:**
1. Platz von I04_A_HINGES.
2. Welches Haus gehört Marcus' Familie (Richtung des Stalltons).
3. Ob der vorhandene Kopfblick `set_gaze_target` unter die Meshy-Regel fällt; sonst gilt überall Blickwechsel im Schnitt.
4. Liegendes Aufwachen später nur nach Clip-Abnahme.
5. I01_B_TABLE später streichen.

---

**Geprüfte Fakten (nur gelesen):**
- Beatlänge = max(2 s + Zeichen/17, Aufnahme): `i01_film.gd` `_beat`, `main.gd:2085`. Der Wahlbeat bei `main.gd:1762` wartet auf den Knopf.
- Sprachdauern: JOKE 7,04 s, BED 8,71 s, REACT_HELP 6,82 s, REACT_TALK 7,79 s, REACT_YARD 3,65 s, contact.marcus 9,68 s.
- I04_A_MEMORY hat Sprecher `sextus`. Die Sprecher-IDs `marcus`, `julia`, `silvanus` und `sextus` sind im Manifest vorhanden.
- Hausgeometrie in `household_designs.gd`: Tür S; Angel bei −0,575; Becherbrett W mit Öllampe; Herd SO bei (1,62 | 1,50); Nordfenster.
- `breakfast_acting.gd` greift erst bei `silvanus_at_table`.
- Der Marcus-Dialog spielt Absätze einzeln ab (`main.gd` `_play_live_dialogue`).
- Es gibt kein Tür-Requisit für Silvanus' Arbeitsplatz im Hof; Marcus hat kein Haus im Layout.
- Im Repository wurde nichts geändert.

**Aus dem Nutzerspeicher angewendet:**
- `feedback_nur_meshy_animation`: keine eigenen Posen, keine Requisitenbewegung, Griffe in den Schnitt.
- `feedback_bild_vor_test`: Abnahme am Bild.
- `feedback_keine_dauerschleife`: 2–3 Versuche je Bildpunkt, dann Rückfall.
- `feedback_imperathen_repo_scope`: Projektfakten gehören ins Imperathen-Repository.

Neues für den Speicher: keines.

---

## C. Die drei Eröffnungen (Entwürfe)

### Entwurf `persoenlich`

# I-01 · „Ein Denar im Vaterbecher“

**1. Titel und Spannungsquelle**
Im Becher des Vaters, dem Sparbecher der Familie auf dem oberen Brett, liegt nur noch ein einziger Denar. Julia will nicht zeigen, wie knapp das Geld ist, und Silvanus will nicht zeigen, dass er es ausgegeben hat.

**2. Szenenfolge** (t = Prologende; keine Musik, keine Schwenks; Bildspalte = vorn / Mitte / hinten)

| t (s) | Einstellung | Bild | Ton | verrät / verändert |
|---|---|---|---|---|
| 0–6 | E1 Totale | Bettecke / Julia im Herdlicht beim Brot, Rücken zur Tür / offene Tür im grauen Licht, nasse Schwelle, Silvanus arbeitet mit dem Rücken zum Raum | Der Prologregen läuft über den Schnitt und wird zum Tropfen von der Traufe; Feuer, Brotkruste, Hämmern; fern Karren, Marschtritt verklingt | Familienhaus, Morgen nach Regen; Julia steht mit dem Rücken zum Vater |
| 6–9,5 | E2 Nah Junge | Gesicht / – / Tür | Hämmern | Der Junge wacht auf (`wake_up_and_look_up`) und blickt zur Tür; Schnitt auf den Blick |
| 9,5–17 | E3 über die Schulter des Jungen | Schulter / Julia / Silvanus wendet sich um | I01_A_JOKE (7,0 s) | Wärme: Der schiefe Becher gehört dem Jungen. Julia lacht nicht und schaut nicht auf. Am Satzende geht Silvanus' Blick zu ihr |
| 17–22 | E4 Reaktion Julia | Brot und Messer / Julias Augen bleiben unten / Silvanus wartet 1,5 s, wendet sich ab | nur Tropfen und Messer, dann ein einzelner, härterer Schlag | **Stummtest:** Der Vater wartet auf eine Antwort, die Mutter arbeitet weiter, der Vater dreht ab |
| 22–26,5 | E5 Nah Julia, zum Jungen gewandt | Tisch / Julia / kaltes Nordfenster | I01_A_BED, Anfang | „Du bist wach“ klingt, als hätte sie den Scherz nicht gehört; bei „Regal“ hebt sich ihr Blick |
| 26,5–28,5 | E6 Insert Regal (Schnitt auf ihren Blick) | drei Becher genau auf der Grenze zwischen Herd- und Fensterlicht | I01_A_BED läuft weiter | Der Gegenstand ist eingeführt, ohne Erklärung |
| 28,5–34 | E7 Junge setzt sich auf, über die Schulter | Junge / Julia / Silvanus' Rücken, dahinter Marcus am Brunnen (Sichtachse prüfen) | Satzende bei ~31 s, Reaktion bis 33 s gehalten | Alle drei Wahlorte sind im Bild; **Übergabe bei 34 s ohne Schnitt** |

I01_A_TABLE (Erzähler) fällt in VID-A weg; Ort und Zeit trägt das Bild.

**3. Der Becher** (Weg „Helfen“; Julias Blick lenkt dorthin)
- **~38 s** am Regal: I01_A_REACT_HELP („Vorsichtig – der schiefe kippt gern“) lenkt auf den falschen Becher.
- **~44 s** `i01_take_cups`: Beim Anheben klirrt es einmal in Silvanus' Becher, danach klappert es leise im Stapel, bei jedem Schritt. In der Mitte bricht Julia ihre Arbeit ab (Wechsel auf den Idle-Clip, keine Pose). Ihr Blick geht **zuerst zur Tür, nicht zum Jungen**. Hinten setzt das Hämmern aus; Silvanus dreht sich nicht um. Zwei Sekunden lang sind nur Tropfen und Feuer zu hören.
- **~52 s** `i01_place_silvanus`: vorn Hand und Becher mit der Münze, in der Mitte Julia, hinten Silvanus' Rücken. Julia: »Lass ihn drin.« Sie schneidet weiter. Bei ~55 s setzt das Hämmern wieder ein, langsamer.

Der Spieler hört *eine* Münze statt vieler. Er sieht beide Eltern innehalten, ohne dass sie einander ansehen, bevor irgendwer etwas erklärt.

Andere Wege:
- „Hof“: Der Junge steht neben Silvanus, als drinnen beim Decken das Klirren kommt; der Hammer stoppt direkt vor ihm.
- „Reden“: Julia deckt selbst; dafür muss ein Becher in Julias Hand neu angelegt werden.

Rückfallebene für jeden Weg ist VID-B:
- Das vorhandene Insert `i01_b_cups` (2,8 s) zeigt die Münze unter Wasser.
- Silvanus hält vor dem Trinken inne. Schnitt auf Julia, die seinen Blick hält. Zurück auf Silvanus: Er trinkt trotzdem (`sit_and_drink`), wie in seinem eigenen Scherz.
- Nach einem Schnitt liegt die Münze neben Julias Becher. Den Griff in den Becher zeigt das Bild nicht, weil es dafür keinen Clip gibt. Silvanus: »Für Cassia.«
- I01_B_SEXTUS klingt danach wie eine Rechtfertigung.

**4. Kontrolle**
Der Spieler übernimmt bei **34 s**, ohne Menü: Die letzte Filmkamera wird zur Startpose der Spielkamera. Die erste Handlung ist die Wahl durch Gehen: zu Julia (`i01_talk`), zum Regal (`i01_help`) oder zur Tür (`i01_yard`). Die Aktions-IDs bleiben gleich; neu ist nur, dass die Wahl am Ort ausgelöst wird. Die Reaktionszeilen laufen, während der Spieler steuert. Die Beobachtung am Becher folgt spätestens bei ~46 s.

**5. Figuren**

| | will gerade | will nicht zeigen | tut anders |
|---|---|---|---|
| Julia | einen normalen Morgen; der Junge soll unbesorgt aus dem Haus gehen | dass nur ein Denar übrig ist; ihren Ärger auf Silvanus | arbeitet weiter, wo andere innehalten; schaut beim Klirren zur Tür |
| Silvanus | dass Julia lacht; die Tür fertig bekommen | dass er das Geld ausgegeben hat | scherzt, wo alle schweigen; hört als Einziger auf zu arbeiten, bleibt aber mit dem Rücken zum Raum; trinkt trotzdem |
| Junge | dazugehören: helfen oder zu Marcus hinaus | (bestimmt der Spieler) ob er das Klirren gehört hat | bewegt sich, während die Eltern stillstehen; hat als Einziger beide im Blick |
| Marcus | schnell Wasser holen und den Freund mitnehmen | dass der Ochse lahmt (I03_A_WORRY) | ist als Einziger laut und schnell; der Brunneneimer tropft wie die Traufe |

**6. Sprachzeilen**
Neu (3):
1. Julia: »Lass ihn drin.«
2. Silvanus: »Für Cassia.«
3. Sextus (I-04 nach `deliver_kindling`, die Leitung entscheidet): »Die Angeln? Hat dein Vater bezahlt, ehe ihn selbst einer bezahlt hat. Schenken lässt er sich nichts.«

Weiterverwendet: I01_A_JOKE, I01_A_BED, I01_A_REACT_HELP/TALK/YARD, I-01.contact.marcus, I01_B_SEXTUS, I01_B_JULIA_*, I01_B_TOPIC_*, mother_morning (laut Manifest gibt es eine Aufnahme zum aktuellen Text, Schlüssel a771eeeb…), father_morning, I01_C_*.

**7. Übergang und Offenes**
- Der Ablauf bleibt gleich: Krug → Brunnen (Marcus) → Krug abstellen → Becher → Einschenken (über die Münze) → Frühstück → VID-B → **mother_morning** → **fill_water** → **father_morning** → VID-C → I-02 → I-03.
  - **mother_morning:** Julia legt genau diese Münze als Haushaltsdenar hin. „er gehört der Bestellung, nicht dir“ bekommt dadurch Gewicht.
  - **father_morning:** „ein Versprechen braucht jemanden, der es hält“.
  - **I-02:** Der Junge bringt den Korb zu Aurelia.
  - **I-03:** Der Denar bezahlt Cassias Päckchen. Marcus' zwei Asse zeigen dieselbe Knappheit im Nachbarhaus.
- Teilantwort in I-04: Silvanus hat bei Sextus Angeln bezahlt, für eine Arbeit, deren Lohn noch aussteht.
- Offen bleibt: Wessen Tür ist es? Kommt das Geld zurück? Sprechen die Eltern darüber?
- Spielstand: Schritte und Reihenfolge bleiben unverändert. Neu sind nur Screenplay-Ereignisse in `village.childhood.screenplay`, z. B. `I-01.cup.coin` (mit Angabe, wer den Becher hob) und `I-01.coin.table`.
- Neu nötig:
  - ein Münz-Requisit
  - Geräusche für Traufe, Münze in Ton und Hammer, prozedural aus den Bausteinen von `synth_sfx.py` (modal/contact/impact); für Herdfeuer und Brotkruste braucht es neue Erzeuger
  - die Auslösung der Wahl am Ort
- Am Bild prüfen:
  - Laufen `wake_up_and_look_up`, `sit_and_drink` und `idle_turn_*` sauber auf Julia, Silvanus und dem Jungen?
  - Sind vom Regal und vom Tisch aus Julia und die Tür im Bild?
  - Das Hämmern bleibt Raumton, weil `heavy_hammer_swing` laut Name ein schwerer Schwung ist.

*Speicherbezug: Dass Innehalten als Clipwechsel läuft und der Griff zur Münze hinter dem Schnitt bleibt, folgt feedback_nur_meshy_animation. Die Prüfung am Bild folgt feedback_bild_vor_test. Im Repository wurde nichts geändert.*

### Entwurf `vorfall`

# 1. Der Becher an der Schwelle

**Spannungsquelle:** Vor dem Frühstück steht Decimus mit einem Anliegen aus Aquileia in der Tür. Er lehnt den angebotenen Becher ab, und Silvanus trinkt ihn an seiner Stelle leer; worum es ging, sagt niemand.

*Autorenwissen, wird nie ausgesprochen:* Decimus erfasst in jedem Haus trockenes Holz für Lager und Tross. Bezahlt wird später gegen eine Kerbe. Silvanus hat zugesagt, ohne Julia zu fragen. Das ist historisch plausibel: Caesar zieht 58 v. Chr. drei Legionen bei Aquileia ab und hebt zwei neue aus (BG 1,10).

**Startzustand (neu):** Silvanus' Becher steht voll an der Lichtgrenze zwischen warm und grau auf dem Tisch; darin ist das letzte Wasser. Zwei Becher stehen im Regal, der leere Krug steht auf der Bank am Bett.

# 2. Szenenfolge

| Zeit · Einstellung | vorn / Mitte / hinten | Ton | verschweigt | verrät/verändert |
|---|---|---|---|---|
| 0–6 Totale (i01_table_wide) | Krug / Julia schneidet Brot, voller Becher an der Lichtgrenze / Tür: Tropfen von der Traufe, nasse Schwelle, Silvanus hämmert | Regen wird zum Tropfen von der Traufe; Feuer, Kruste, Hämmern, fern Karren und Marschtritt | – | Haus, Morgen, nach dem Regen |
| 6–10 Junge (i01_bed) | Krug / Junge wacht auf (wake_up_and_look_up) / Julia unscharf | wie zuvor | – | Blickträger |
| 10–14 Julia nah | Becher unscharf / Messer bleibt in der Kruste stecken / Decimus tritt neben Silvanus | Hämmern bricht mitten im Takt ab | Julia schweigt | Etwas kommt von außen |
| 14–20 hinter Julia (Aufnehmen im Schnitt) | Hand mit Becher / Julia geht ins Graue / Decimus bleibt auf der Schwelle | Schritte | – | Der Becher wandert ins Kalte |
| 20–25 Schwelle (duo_ots, neu gesetzt) | Becher über der Schwelle / Decimus, Hände am Gürtel: **N1** / Hof | N1 | warum er nicht eintritt | Der Nachbar ist heute kein Gast |
| 25–30 Julia nah (Übergabe im Schnitt) | Ihre leere Hand bleibt 1 s zu lang oben / Julia / Silvanus trinkt den Becher in einem Zug leer (stand_and_drink), Blick auf Decimus | Schlucken | Silvanus' Ärger | Die Abweisung trifft; **Stummtest** |
| 30–36 Zweier vom Bett | Schulter des Jungen / Julia schneidet weiter, zu gleichmäßig / Decimus redet, Silvanus hört zu (listening_gesture), leerer Becher in der Hand | Worte gehen unter einem fernen Karren unter; die Becher im Regal klirren einmal | Julia sieht nicht hin, der Junge verbirgt sein Lauschen | Das Gespräch ist nicht für ihn |
| 36–41 Silvanus in der Tür | Junge unscharf / Silvanus bleibt nach einem Schritt stehen, der Junge ist wach / Decimus geht zur nächsten Tür | Schritte entfernen sich | seine Zusage | Der Vater weiß, dass er gesehen wurde |
| 41–44 Insert (Abstellen im Schnitt) | Leerer Becher an der Grenze, nasser Ring / Silvanus' Rücken / Julia sieht nicht hin | Becher setzt auf; das Hämmern kommt langsamer zurück | – | Das Wasser ist weg, keiner räumt ab |
| 44–46 über die Schulter des Jungen = Spielkamera | Schulter / Julias Lächeln kommt einen Takt zu spät / Tür | keine Musik | Julia | Übergabe ohne Schnitt |

# 3. Der Becher

Julia reicht das letzte Wasser über die Schwelle. Decimus nimmt es nicht, Silvanus trinkt es leer, und Julias Hand bleibt leer in der Luft. Der Spieler sieht, bevor irgendetwas erklärt wird: Ein Nachbar schlägt Wasser aus, der Vater schluckt demonstrativ, die Mutter erstarrt. Danach stehen der leere Becher und der leere Krug im Bild. Die Aufgabe wächst also aus dem Vorfall.

# 4. Kontrolle

Bei **0:46** geht die Kontrolle an den Spieler, ohne Marker. Die Zielleiste erscheint erst nach der ersten Handlung (neu). Die Wahl fällt im Raum statt im Menü; die Options-IDs bleiben dieselben:
- **Krug oder Regal**: i01_help mit I01_A_REACT_HELP. Auf dem Weg ist Decimus an der nächsten Tür zu sehen. Am Brunnen sagt Marcus zuerst N4, dann seine Kontaktzeile.
- **Julia**: i01_talk mit N2, danach I01_A_REACT_TALK. Julia arbeitet weiter und weicht aus.
- **Tür**: i01_yard mit I01_A_REACT_YARD aus der Tiefe. Silvanus hört auf zu hämmern (N3), in der Gasse steht Decimus an einer Nachbartür.

Bis etwa 1:10 bringt jeder Pfad eine eigene Beobachtung.

# 5. Figuren

| | will gerade | will nicht zeigen | tut anders |
|---|---|---|---|
| Julia | den Morgen zusammenhalten | dass sie nicht gefragt wurde | arbeitet weiter, während die Männer reden |
| Silvanus | die Sache draußen klären | seinen Ärger und seine Zusage | trinkt den abgelehnten Becher; hämmert danach im falschen Takt |
| Junge | verstehen, gebraucht werden | dass er zusieht | schaut als Einziger auf den leeren Krug |
| Marcus | schnell Wasser holen, trotz löchrigem Eimer | dass ihn das Schweigen seines Vaters beunruhigt | spricht als Einziger aus, was verschwiegen wird |

Pro Figur und Einstellung höchstens eine bewusste Geste, und kein Clip ist sichtbar doppelt.

# 6. Sprachzeilen

**Neu:**
- N1 Decimus: »Lass nur, Julia. Ich muss heute noch an jede Tür.«
- N2 Julia: »Decimus hatte mit deinem Vater zu reden. Nicht mit mir.«
- N3 Silvanus: »Nicht jetzt. Erst hängt die Tür gerade.«
- N4 Marcus: »Bei euch war Decimus auch? Bei uns schon vor dem Hahn. Seitdem sagt mein Vater kein Wort.«

**Weiterverwendet:** I01_A_REACT_TALK/HELP/YARD, I-01.contact.marcus, I01_B_SEXTUS und I03_A_HOOK_WELL. I01_A_JOKE rückt an den Anfang von VID-B; dort bekommt »wer trotzdem daraus trinkt« einen Subtext. mother_morning und father_morning bleiben unverändert. I01_A_TABLE und I01_A_BED entfallen im Einstieg: Die Chronik erklärt, was das Bild zeigen soll, und »drei Becher im Regal« stimmt nicht mehr. Die Aufnahmen bleiben erhalten.

# 7. Übergang und Offenes

Danach folgen die vorhandenen Schritte: Krug, Brunnen, Becher (zwei aus dem Regal, der dritte steht schon), Einschenken, Frühstück, VID-B, mother_morning, fill_water und father_morning. Der Satz »ein Versprechen braucht jemanden, der es hält« bekommt dadurch Gewicht.

Teilantworten:
- N4: Es betrifft alle Nachbarn.
- mother_morning: Der Denar »gehört der Bestellung«.
- I-03: Cassias »Kerbe ins Holz« klingt nach Decimus' Kerbholz.
- I-04: »Die schweren Stämme bleiben liegen.« Neu wäre, dass sie Kerben tragen, Sextus' Bündel aber nicht.

Offen bleibt, ob bezahlt wird, ob Julia zustimmt und was bei Marcus' Familie verlangt wurde.

**Neu oder zu ändern:**
- VID-A-Beats in prototype/scripts/story/i01_film.gd und die Startrequisiten.
- i01_take_cups und i01_set_table auf zwei Becher umstellen; das ist keine Save-ID.
- Die Wahl im Raum auslösen.
- WindowKey in opening_director.gd ist heute warmweiß (1.0/0.95/0.86) und soll kühl werden. Das Kamera-Fill fällt weg. Das Rig blendet bei der Übergabe heute aus und soll bleiben.
- Neue Töne über synth_sfx.py; unter assets/audio/sfx gibt es noch keinen davon.
- Ein Laufweg für Decimus (story_decimus ist vorhanden) und optional ein Kerbholz.

Alle Clips kommen aus der Meshy-Bibliothek, stand_and_drink nutzt story_reactions.gd bereits. Ob jeder Clip auf die jeweilige Figur passt, muss am Bild geprüft werden.

Aus dem Nutzerspeicher habe ich zwei Vorgaben übernommen: nur Meshy-Clips (feedback_nur_meshy_animation) und Prüfung am Bild (feedback_bild_vor_test). Im Repository habe ich nur gelesen.

### Entwurf `marcus`

# I-01 · „Der schiefe Becher geht aus dem Haus“

**Spannungsquelle:** Marcus nimmt ungefragt den schiefen Becher, weil der Brunnen-Eimer leckt, und die Eltern sehen nicht ihn an, sondern einander.

## 2. Szenenfolge (t = Sekunden nach Prologende)

- **E1 · 0–6 · Totale** (`i01_table_wide`)
  - Bild: Vorn stehen drei Becher auf der Lichtkante. In der Mitte bricht Julia am Tisch Brot (`sit_idle`). Hinten sind die offene Tür, der nasse Hof und Silvanus an seiner Tür.
  - Ton: Der Prologregen wird ohne Schwarzbild zum Tropfen von der Traufe. Dazu Feuer, Brotkruste und Hämmern, sehr fern Karren und Marschtritt.
  - Verrät: Familienhaus, Morgen, nach dem Regen.
- **E2 · 6–11 · Über die Schulter des Jungen**
  - Bild: Julia sieht zu Silvanus. Er hämmert weiter und sieht nicht auf. Hinter ihm schlüpft Marcus herein, nass bis zu den Knien.
  - Verschweigt: Julia, was sie Silvanus sagen wollte.
  - Verändert: Ihr Blick bleibt unbeantwortet.
- **E3 · 11–17 · Halbnah auf Marcus**
  - Bild: Marcus grüßt Julia nicht und geht gleich zum Regal (`march`).
  - Ton: vorhandene Zeile, Teil A: »Du auch schon wach? Ich soll Wasser holen, aber der Eimer am Brunnen hat ein Loch.«
  - Verrät: Er hat ein eigenes Ziel und Eile.
- **E4 · 17–22 · Insert**
  - Bild: Marcus’ Hand hebt den schiefen Becher (`pick_up`) aus dem warmen ins graue Licht.
  - Ton: Die Kruste verstummt, dann setzt das Hämmern aus. Nur die Traufe ist noch zu hören.
  - Verändert: Am Tisch fehlt jetzt ein Becher.
- **E5 · 22–29 · Reaktion in der Tiefe**
  - Bild: Julia steht halb auf (`stand_up`) und streckt die Hand vor. Hinten sieht Silvanus Julia an, nicht Marcus. Eine Sekunde geschieht nichts. Julia setzt sich wieder (`sit`), das Hämmern setzt langsamer wieder ein.
  - Verschweigen: Beide verbergen, worüber sie sich gerade wortlos verständigt haben.
  - Stummtest: Die Mutter will aufstehen und bleibt doch sitzen. Der Vater sieht sie an, nicht den Becher.
- **E6 · 29–34 · Marcus in der Tür, im Gegenlicht**
  - Bild: Marcus sagt **M1** und rennt los (`run`). Die Tür bleibt eine Sekunde leer.
  - Ton: Draußen quietscht die Kurbel, Wasser klatscht.
  - Verschweigt: Marcus, warum sein Vater im Stall bleibt.
- **E7 · 34–41 · Silvanus auf der Schwelle**
  - Bild: Silvanus vorn, hinten Julia im warmen Licht. Julia lacht nicht.
  - Ton: `I01_A_JOKE` (»… wer trotzdem daraus trinkt«).
  - Verrät: Er macht einen Witz, sie schweigt. Die Eltern stehen auf zwei Seiten.
- **E8 · 41–46 · Spielkamera hinter dem Jungen, ohne Schnitt**
  - Bild: Links die kühle Tür mit dem Brunnenton, rechts Julia im warmen Licht. Vorn steht der leere Krug, im Regal ist eine Lücke. Der Junge sieht sich um (`look`), die Einstellung wird eine Sekunde länger gehalten.
  - Ton: Bis hierher keine Musik.

## 3. Der Becher

Entscheidend ist Marcus’ Griff über die Lichtkante. Noch bevor jemand etwas erklärt, verstummt die Kruste und das Hämmern bricht ab. Julia steht halb auf und setzt sich wieder, Silvanus sieht sie an. Danach hat Silvanus’ Witz eine zweite Bedeutung: Jemand von draußen trinkt aus dem, was der Familie gehört. Der Vater lässt es zu, die Mutter nur halb.

## 4. Kontrolle

Der Spieler bekommt die Kontrolle bei **0:46**. Er wählt nicht im Menü, sondern indem er hingeht. Die Ereignisse `I-01.choice.talk/help/yard` bleiben erhalten.

- **Zur Tür:** Julia sagt `I01_A_REACT_YARD`, ohne aufzusehen.
  - Gegen 0:55 steht der Eimer spritzend am Boden, Marcus sagt **M2**.
  - Gegen 0:58 entscheidet der Spieler: das Loch zuhalten (`kneel`) oder den Becher zurücknehmen (**M4**).
  - Während er das Loch zuhält, hört er aus dem Nachbarstall eine leise Männerstimme und schwere, ungleichmäßige Tritte. Marcus sieht nicht hin.
  - Danach gibt Marcus den Becher zurück und sagt Teil B: »Wenn du nachher zum Markt gehst – ich kenne eine Abkürzung an der Gasse.« Das löst `I-01.contact.marcus` aus.
- **Zu Julia:** `I01_A_REACT_TALK`. Sie spricht vom Wasser statt von Marcus, und der Spieler bemerkt das Ausweichen.
- **Zum Krug:** **J1**. Am Brunnen entscheidet der Spieler dann, wer zuerst schöpft (**M3**).

Jeder Weg führt bis etwa Sekunde 70 zu einer eigenen Entscheidung.

## 5. Figuren

| | will gerade | will nicht zeigen | tut anders als die anderen |
|---|---|---|---|
| Julia | alle drei Becher am Tisch | dass sie jedes As zählt | arbeitet weiter, statt zu antworten; lässt den Becher los |
| Silvanus | die Tür fertigbekommen; einen Sohn, der ungefragt hilft | dass er den Nachbarn ohne Lohn hilft *(neu)* | sieht Julia an und macht einen Witz |
| Junge | dazugehören und verstehen | (bestimmt der Spieler) | sieht als Einziger beide Eltern an |
| Marcus | Wasser nach Hause bringen; dafür braucht er ein zweites Paar Hände | den lahmen Ochsen (Thema in I-03) | fragt keinen Erwachsenen und nimmt sich, was er braucht |

## 6. Sprachzeilen

**Neu (5):**
- M1 Marcus: »Vater kommt heute nicht aus dem Stall. Kommst du?«
- J1 Julia: »Dann nimm den Krug von der Bank. Wir brauchen Wasser – und deinen Becher bringst du wieder mit.«
- M2 Marcus: »Daumen drauf, da, wo es spritzt – schnell!«
- M3 Marcus: »Du zuerst. Ich halt zu – dann du für mich.«
- M4 Marcus: »Schon gut. Ist ja deiner.«

**Weiterverwendet:**
- `I-01.contact.marcus`: Die Aufnahme wird in der Pause nach „Loch.“ geteilt, nach etwa 5,3 s. Neu sind nur die Teil-IDs und der Schnitt der Lippenspur.
- `I01_A_JOKE`, `I01_A_REACT_TALK` und `I01_A_REACT_YARD`.
- Später VID-B, VID-C und `I03_A_HOOK_WELL`.

**Entfallen:**
- `I01_A_TABLE`: Die Zeile erklärt nur.
- `I01_A_BED` und `I01_A_REACT_HELP`: Laut diesen Zeilen stehen drei Becher oben im Regal. Nach Marcus’ Griff stimmt das nicht mehr.

## 7. Übergang und was offen bleibt

- **Ablauf:** Die Kette `i01_take_jug → … → i01_meal` bleibt. Der dritte Becher kommt erst auf den Tisch, wenn er zurück ist. In VID-B zeigt `i01_cups_insert` ihn wieder am Platz des Jungen.
- **Erste Teilantwort:** Die Sextus-Geschichte in VID-B. `i01_b_listen` hält dabei auf Julias Gesicht.
- **Unverändert:** `mother_morning`, `fill_water`, `father_morning` und I-02. Julias Satz in `mother_morning` (»gehört der Bestellung, nicht dir«) zeigt bereits, wie knapp das Geld ist.
- **I-03:** Mit `I03_A_WORRY` (»Unser Ochse lahmt … Sag das keinem«) kann der Spieler Stall, Schweigen und Becher verbinden.
- **Offen bleibt:** Hilft Silvanus den Nachbarn ohne Lohn, und was hält Julia davon? Mein Vorschlag *(neu, Heinz entscheidet)*: Es geht um Geld und Nachbarn, ohne Gefahr und ohne Vorausdeutung.
- **Neu zu bauen:**
  - Marcus startet an der Tür.
  - Die Einstellungen müssen Marcus rahmen können. `i01_close_speaker` kennt bisher nur Julia und Silvanus.
  - Ein neuer Becherzustand „bei Marcus“ im Screenplay. Die Save-Schritt-IDs bleiben unberührt.
  - Die Wahl durch Hingehen statt im Menü.
  - Ein Wasserstrahl aus dem Eimerloch.
  - Neue Geräusche über `synth_sfx.py`.
- **Silvanus:** Der Bibliotheksclip `heavy_hammer_swing` kommt nur infrage, wenn er am Bild nach Arbeit aussieht. Sonst bleibt Silvanus in `idle2` und man hört das Hämmern nur.
- **Ochse:** Es gibt kein Ochsen-Asset, er ist nur zu hören.
- **Clips:** Alle genannten Clips sind vorhanden.

---
Hinweise:
- **Geprüfte Fakten im Repository (nur gelesen):**
  - Die Clip-Namen habe ich direkt aus den GLB-Dateien gelesen:
    - `story_marcus_0`: kein `kneel`, kein `drink`.
    - `story_julia_0` und `story_silvanus_0`: `sit`, `sit_idle`, `stand_up`.
    - `story_player_youth_0`: nur `idle`, `look`, `march`, `run`, `wave`, `catch_breath`, `kneel`.
  - `heavy_hammer_swing` steht in `assets/meshy/motions/catalog.json`.
  - Die Pausen in `visemes/I-01.contact.marcus.json` liegen bei 5,09 s bis 5,5 s.
  - Ein Ochsen-GLB habe ich nicht gefunden.
- **Aus dem Nutzerspeicher:** Die Regel „nur Meshy-Clips, keine selbst gebauten Posen“ stammt aus `feedback_nur_meshy_animation`. Deshalb arbeitet Julias unterbrochene Bewegung mit `stand_up` und `sit` statt mit einem eingefrorenen Bild.
- **Repository:** Im Repository wurde nichts geändert. Den Entwurf gibt es zusätzlich als `/tmp/claude-0/s/548220357861/scratchpad/i01_marcus.md`.

---

## D. Narrative-Prüfung

{
 "ratings": [
  {
   "key": "persoenlich",
   "score": 7,
   "strengths": "Passt am besten zur Kampagnenbibel und zur Regie-Frage („Arbeit, Geld, Nachbarn“). Die Münze hält über I-01 bis I-04 zusammen: Silvanus legt sie in VID-B mit »Für Cassia« hin, in mother_morning wird sie der Haushaltsdenar (»gehört der Bestellung, nicht dir«), in I-03 bezahlt sie Cassias Päckchen, Marcus' zwei Asse spiegeln die Knappheit, und in I-04 kommt die Teilantwort über Sextus. Silvanus' Stolz (»Schenken lässt er sich nichts«) passt zur Sextus-Geschichte; I01_B_SEXTUS klingt danach wie eine Rechtfertigung. Das gibt dem Vaterbecher Gewicht für das spätere Erinnerungsbild (I-09 »wo du deinen Becher abstellst«, IV-23) und deutet trotzdem keinen Tod an. Die Figuren verhalten sich klar verschieden: Julia arbeitet weiter, Silvanus scherzt, hält dann als Einziger inne und bleibt mit dem Rücken zum Raum, der Junge bewegt sich. Julias Blick geht beim Klirren zuerst zur Tür und nicht zum Jungen; das ist ein starkes stummes Indiz. Kontrolle schon bei 34 s. Die Timings stimmen mit dem Bestand: I01_A_JOKE 7,04 s, I01_A_BED 8,7 s, wake_up_and_look_up 3,5 s, die Aufnahme zu mother_morning a771eeeb ist vorhanden. Die eingeplanten Clips sind fast alle echte Meshy-Clips (Wechsel auf Idle statt Pose).",
   "weaknesses": "Im Film (0–34 s) ist der Becher noch ein Gegenstand. Die Becherprobe (Messlatte 4) kommt erst im Spiel bei ~44 s und nur auf dem Weg „Helfen“. Auf „Hof“ sieht der Spieler nur, dass der Hammer stoppt, den Becher sieht er nicht. „Reden“ braucht neue Requisitenlogik. Damit ist Heinz' Kernforderung nicht für jeden Spieler erfüllt. Die Neugier hängt bis 17 s an sehr leisem Spiel: Julias Augen bleiben unten, sie lacht nicht. Auf dem Fold7 in Totale oder über die Schulter ist das kaum lesbar, und Blickrichtung lässt sich nicht als Clip steuern. Es gibt keinen Meshy-Clip zum Brotschneiden oder für Küchenarbeit; im Katalog geprüft, nur charged_axe_chop. Julias zentrales „Weiterarbeiten“ ist also nicht animierbar. Logiklücken: (a) Ein täglich benutzter Trinkbecher dient zugleich als Sparbecher der Familie. (b) „Eine Münze statt vieler“ setzt voraus, dass der Spieler weiß, wie viele sonst drin sind; das weiß er nicht. (c) Silvanus hört beim Hämmern quer über den Hof ein Klirren im Tonbecher. (d) »Lass ihn drin« bedeutet, dass Wasser über die letzte Münze gegossen wird; ohne sichtbare Absicht wirkt das schräg. Marcus bleibt fast leer: Er steht im Hintergrund am Brunnen, ob die Sichtachse von E7 trägt, ist ungeprüft, und sein verborgener Ochse hat in I-01 kein sichtbares Zeichen. Die Bibliotheksclips außerhalb von PORT_GESTURES (wake_up_and_look_up, sit_and_drink, idle_turn_*) sind laut meshy_motion_library.gd für diese Rigs nicht validiert.",
   "must_fix": "1) Die Becherprobe muss auf jedem Weg vor jeder Erklärung und spätestens bei ~50 s sichtbar sein. Entweder kommt das Klirren schon in den Film, etwa wenn Julia im Insert E6 Silvanus' Becher anhebt und hinten das Hämmern aussetzt, oder es wird pro Weg eine Becherreaktion verbindlich festgelegt (Hof: der Becher ist durch die Tür im Bild; Reden: Julia hebt ihn selbst an, mit vorhandenem pick_up). 2) Die Sparbecher-Logik klären: Die Münzen bleiben über Nacht im Vaterbecher und werden morgens entnommen, heute meidet Julia ihn. Den Anspruch „Spieler erkennt Knappheit am Klirren“ streichen; das Klirren erzeugt nur Neugier. 3) Für Julias Weiterarbeiten einen echten Meshy-Clip benennen, z. B. sit_idle oder pick_up, dazu Messerton bei Händen außerhalb des Bildes. Den Stummtest 17–22 s so bauen, dass er allein über Silvanus' Warten und Abwenden (idle_turn) trägt, nicht über Julias Augen. 4) Silvanus reagiert nicht aufs Hören, sondern auf etwas Sichtbares, z. B. Julias Abbruch in seiner Sichtachse, oder er steht gerade zwischen zwei Schlägen. 5) Marcus bekommt einen sichtbaren eigenen Beat mit Ziel: Er hantiert am Brunnen mit dem tropfenden Eimer und blickt einmal zum eigenen Stall. Die Sichtachse aus E7 ist am Bild nachzuweisen."
  },
  {
   "key": "vorfall",
   "score": 6,
   "strengths": "Die schnellste und am besten lesbare Neugier: Bei 10 s bricht das Hämmern mitten im Takt ab, ein Fremder steht an der Tür, und das Messer bleibt in der Kruste stecken. Die Becherprobe ist am stärksten umgesetzt: Julia reicht das letzte Wasser über die Schwelle, Decimus nimmt es nicht, Silvanus trinkt es aus, und die Aufgabe (leerer Krug) wächst aus dem Vorfall. Ein Zuschauer ohne Ton benennt die Unstimmigkeit sicher. Die Lichtsprache ist konsequent (der Becher wandert ins Kalte), und die technische Diagnose stimmt: WindowKey ist heute warmweiß 1.0/0.95/0.86, CameraFill vorhanden, laut opening_director.gd. Gute Tondramaturgie: Worte gehen unter einem Karren unter, das Hämmern kommt im falschen Takt zurück. Marcus' N4 gibt ihm eine eigene Stimme (spricht vorlaut aus, was verschwiegen wird), und Silvanus' N3 klingt wie father_morning. Gelungen sind die Kerben-Echos zu Cassia (I-03) und zum Holzlager (I-04), ebenso die Verschiebung von I01_A_JOKE nach VID-B mit Subtext. Kontrolle bei 46 s, je Weg eine Beobachtung bis 70 s. Historisch korrekt belegt (BG 1,10).",
   "weaknesses": "Der Bibel-Konflikt ist der größte Mangel. Direkt nach dem Legionsprolog klopft ein Amtsträger an jede Tür. Der Spieler liest das als Aushebung oder Kriegsabgabe, also als drohende Gefahr für den Vater. I-01 soll aber vertraut machen, „bevor Gefahr existiert“, und die Regie verlangt eine alltägliche Frage. Die eigentliche Antwort (Holz für Lager und Tross) wird nie ausgesprochen, entgegen „in Band 1 früh teilweise beantworten“. Kollision mit valdora_raid.json: Decimus ist in I-16 Verdächtiger („hat das Dorf an das Lagerhaus verkauft“, Schuldschein über Saatgut). Ein zweiter, unerklärter Geldfaden um Decimus in Minute 1 verfälscht diese Ermittlung oder macht ihn zu früh verdächtig. Silvanus ist in sich widersprüchlich: Laut Tabelle verbirgt er seinen Ärger, im Bild trinkt er demonstrativ mit Blick auf Decimus. Warum er auf Decimus wütend ist, obwohl er selbst zugesagt hat, bleibt unklar. Julias N2 (»…Nicht mit mir.«) spricht genau aus, was sie laut Tabelle verbirgt; Marcus' Beunruhigung ist ebenso ausgesprochen statt verborgen. Technik: (a) „Leere Hand bleibt 1 s zu lang oben“ ist eine eingefrorene Pose; die Bibliothek hat keinen Reich- oder Überreichclip (geprüft), das verletzt feedback_nur_meshy_animation. (b) stand_and_drink dauert 8,9 s und ist ein ruhiges Trinken; „in einem Zug leer“ in einer 5-s-Einstellung trägt das nicht. (c) Auch hier gibt es keinen Brotschneide-Clip. Mit 10 Einstellungen und vier Figuren in 46 s ist es auf dem Fold7 sehr dicht, und Decimus wird erst nachträglich über N2 benannt. Ohne I01_A_BED fehlt jede verbale Einladung zur Wahl.",
   "must_fix": "1) Den Besuch eindeutig zivil und dörflich machen: Decimus als Dorfverwalter mit Wachstafel, Anliegen aus dem Dorf (Abgabe für Speicher oder Gemeinschaftsarbeit), keine Nähe zur Kolonne. Bis I-03/I-04 eine ausdrückliche Teilantwort geben, z. B. Silvanus oder Sextus sagt, wofür das Holz ist und dass gegen Kerbe bezahlt wird. 2) Mit der Ermittlung in valdora_raid.json (t_decimus_debt, sus_decimus) abgleichen: Entweder wird das derselbe Faden (Lagerhausschuld), oder ausdrücklich ein harmloser, ohne Vorab-Verdacht. 3) Silvanus' Trinken umdeuten: Er nimmt Julia den abgelehnten Becher ab, damit ihre Geste nicht ins Leere geht, Blick auf Julia statt auf Decimus. Verborgen bleibt seine Zusage, nicht ein sichtbarer Ärger. Den Clip am Bild prüfen (eigener drink-Clip oder stand_and_drink geschnitten), „in einem Zug“ streichen. 4) Die gehaltene Hand durch einen Clip-Beat ersetzen: Julia bleibt im idle auf der Schwelle stehen und wendet sich dann mit idle_turn ab, oder sie stellt den Becher auf den Türbalken. 5) N2 ausweichend formulieren, z. B. »Frag deinen Vater.« ohne aufzusehen. 6) Ein Spielangebot ohne Menü sichtbar machen (leerer Krug im Vordergrund, Julias Blick zur Bank), weil I01_A_BED entfällt."
  },
  {
   "key": "marcus",
   "score": 5.5,
   "strengths": "Charakterisiert Marcus mit Abstand am besten: nass bis zu den Knien, in Eile, nimmt sich ungefragt, was er braucht, verschweigt den Stall. Das Geräusch aus dem Nachbarstall (schwere, ungleichmäßige Tritte) und M1 bereiten I03_A_WORRY vor, ohne etwas zu erklären, und I03_A_HOOK_WELL (»als der Eimer leckte«) wird eingelöst. Die stärkste erste Spielhandlung: Daumen aufs Loch (kneel ist im Spieler-GLB vorhanden) oder den Becher zurückfordern, eine echte Entscheidung schon bei ~58 s. M3 (»Du zuerst … dann du für mich«) spiegelt das Hilfe- und Gegenseitigkeitsthema von Sextus und der späteren Julia-Abhängigkeit. Der Stummtest ist sehr lesbar: Julia steht halb auf und setzt sich wieder, Silvanus sieht sie an und nicht den Becher. Danach bekommt I01_A_JOKE einen zweiten Sinn. Die Animationen sind am realistischsten geplant, weil die Figuren überwiegend eigene GLB-Clips nutzen (geprüft: stand_up, sit, sit_idle, pick_up bei Julia und Marcus). Hammer nur als Ton, Ochse nur als Ton.",
   "weaknesses": "Widerspruch im Entwurf: In E1 stehen die drei Becher vorn auf der Lichtkante, in E4 heißt es „am Tisch fehlt jetzt ein Becher“. In E3 geht Marcus aber zum Regal, in E8 klafft eine Lücke im Regal, und i01_take_cups holt vom Regal. Warum Marcus einen Becher braucht, wird nirgends begründet: Ein leckender Eimer erklärt keinen Trinkbecher. Damit bleibt das zentrale Objekt ohne Grund in der Welt. Dass Marcus ohne Gruß in ein fremdes Haus geht und den Becher des Nachbarjungen nimmt, ist mehr als „etwas frech“ und macht ihn unsympathisch. Julias Aufspringen wegen eines Bechers wirkt kleinlich; das widerspricht „warm, liebevoll“. Das Elterngeheimnis ist am Bild nicht ablesbar: Silvanus hilft ohne Lohn, Julia zählt jedes As; der Blickwechsel liest sich nur als „lass ihn“. Damit beantwortet die Eröffnung die Regie-Frage nach den Eltern kaum. Sie verlagert I-01, dessen Kanonbesetzung Julia, Silvanus und Spieler ist, auf Marcus und nimmt I-03 („Marcus kennt eine Abkürzung“) die Einführung. Technik: Der march-Clip für einen Jungen im Haus wirkt direkt nach dem Legionsprolog militärisch. Halb aufstehen und die Hand vorstrecken gibt stand_up nicht her, ein Reichclip fehlt. pick_up ist ein Bücken nach unten, kein Griff ins obere Regal. Wie der Becher zurückkommt und wann I-01.contact.marcus auslöst, ist nur für den Weg „Tür“ festgelegt, nicht für „Reden“ und „Krug“. Für den Jungen fehlt die Spalte „verbirgt“.",
   "must_fix": "1) Einen Becherort festlegen (Tisch oder Regal) und Startzustand, E1, E4, E8 und i01_take_cups angleichen. 2) Marcus einen lesbaren Grund für den Becher geben, z. B. Wasser aus dem lecken Eimer auffangen, um den Rest heimzutragen. Ein kurzer Gruß an Julia gehört dazu (wave aus seinem GLB oder ein Blick, den sie nicht erwidert), damit er frech und nicht rüpelhaft wirkt. 3) Julias Reaktion mit etwas über den Becher hinaus verbinden, damit „sie zählt jedes As“ und Silvanus' Geheimnis im Bild ankommen; sonst kein Elterngeheimnis behaupten. Der Fokus bis 30 s muss auf der Frage nach den Eltern bleiben, Marcus ist der Auslöser, nicht der Mittelpunkt. 4) march durch run oder Gehen ersetzen. „Halb aufstehen + Hand vor“ nur mit nachgewiesenem Clipverlauf (stand_up abgebrochen, dann sit) am Bild abnehmen, die Hand-Geste streichen. Den Griff als Insert so rahmen, dass das Bücken von pick_up nicht sichtbar wird. 5) Für jeden Weg festlegen, wie der Becher zurückkommt und wann I-01.contact.marcus und I03_A_HOOK_WELL gelten, auch für „Reden“ und „Krug“. Marcus' Rolle so kurz halten, dass I-03 die eigentliche Freundschaftseinführung bleibt."
  }
 ],
 "summary": "Rangfolge nach „Neugier schnell + Figuren glaubwürdig“: PERSOENLICH 7 > VORFALL 6 > MARCUS 5,5. Keine Eröffnung erfüllt die Messlatte ohne Nachbesserung.\n\nPERSOENLICH ist am stimmigsten mit Bibel und Folgemissionen: Die Münze trägt über VID-B, mother_morning und I-03 bis I-04. Diese Eröffnung zeigt das Innenleben der Eltern am glaubwürdigsten. Sie erfüllt aber Heinz' Kernforderung zur Becherprobe nur auf einem von drei Wegen und erst nach der Übergabe. VORFALL hat den stärksten, schnellsten Haken und die beste Becherprobe. Sie bringt aber Staat und Krieg direkt nach dem Prolog ins Haus (gegen „bevor Gefahr existiert“), kollidiert mit Decimus' Rolle als Verdächtiger in der I-16-Ermittlung, und Silvanus' Motiv widerspricht sich. MARCUS charakterisiert Marcus und die erste Spielhandlung am besten. Sie hat aber einen inneren Widerspruch beim Becherort, keinen Grund für Marcus' Griff, verlagert I-01 von der Familie weg und nimmt I-03 die Einführung von Marcus. Empfehlung: PERSOENLICH als Basis nehmen. Den Becherbeat aus VORFALL übernehmen, also eine sichtbare Becherreaktion vor der Übergabe im Film. Aus MARCUS den Brunnen-Beat mit Eimerloch und Stallgeräusch als Spielhandlung übernehmen.\n\nWas alle drei betrifft (im Repository nur gelesen, nichts geändert):\n1) Im Meshy-Katalog (assets/meshy/motions/catalog.json, 656 Clips) gibt es keinen Clip für Brotschneiden oder Küchenarbeit, keinen zum Reichen oder Überreichen und fürs Hämmern nur heavy_hammer_swing (Kategorie Fighting/AttackingwithWeapon). Julias „Weiterarbeiten“ und jede gehaltene Handgeste müssen über vorhandene Clips plus Ton und Bildausschnitt gelöst werden.\n2) Laut prototype/scripts/visuals/meshy_motion_library.gd sind auf diesen Rigs nur die PORT_GESTURES validiert. wake_up_and_look_up, sit_and_drink, stand_and_drink (8,9 s) und idle_turn_* müssen am gerenderten Fold7-Bild abgenommen werden.\n3) Die Wahl durch Hingehen ist in allen drei Entwürfen neu. VORFALL und MARCUS streichen I01_A_BED und brauchen deshalb ein sichtbares Angebot im Bild.\n4) Kontrolle: A bei 34 s, B und C bei 46 s, alle innerhalb von 50 s.\n\nGeprüfte Fakten: Sprachdauern aus assets/audio/voice/manifest.json (I01_A_JOKE 7,04 s, I01_A_BED 8,7 s, Aufnahme zu mother_morning a771eeeb vorhanden). Clips der Story-GLBs: Der Spieler hat nur idle/look/march/run/wave/catch_breath/kneel, Marcus hat stand_up/sit_idle/pick_up/march, aber kein kneel oder drink. WindowKey ist heute warmweiß, und es gibt CameraFill (prototype/scripts/cinematic/opening_director.gd). Decimus' Rolle steht in prototype/assets/story/investigation/valdora_raid.json, der Rückgriff auf den Becher in I-09 in prototype/assets/story/missions/band1/I-09.json.\n\nAus dem Nutzerspeicher angewendet: feedback_nur_meshy_animation (keine eingefrorenen oder handgebauten Posen; Grundlage für die Kritik an der „gehaltenen Hand“ und der „vorgestreckten Hand“) und feedback_bild_vor_test (Abnahme nur am Bild). Neues Speicherwürdiges habe ich nicht gefunden."
}

---

## E. Machbarkeitsprüfung im Code

{
 "ratings": [
  {
   "key": "persoenlich",
   "score": 6,
   "strengths": "Am besten durch vorhandenen Code gedeckt. Die Enthüllung entsteht fast nur aus Ton (ein Klirren) und Blick; dafür gibt es set_work_gaze und set_gaze_target (village_person.gd:2534, 2486), ganze Körperbewegungen sind kaum nötig.\n\nDie Zeiten passen zu den echten Aufnahmen:\n- I01_A_JOKE dauert 7,04 s, I01_A_BED 8,71 s (assets/audio/voice/manifest.json), also Satzende bei etwa 31 s.\n- Die Aufnahme zum aktuellen mother_morning-Text gibt es wirklich (Zeile I-01.mother_morning.a771eeeb079f266c, 16,26 s). Der Eintrag „open_decisions“ in I-01.json ist dazu veraltet.\n\nWeitere vorhandene Teile:\n- Ein Münzmodell ist da (assets/legio/household_denar.glb, mission_documents.gd:6-9).\n- Das Einschenk-Insert mit Live-Wasser kann die Münze unter Wasser zeigen (i01_film.gd:119-123, i01_props.gd sample_film_pour/cinematic_pour_focus).\n- Aktions-IDs, Schrittfolge und die drei Save-Schritte bleiben unverändert. Im Weg „Helfen“ kommt i01_take_cups wirklich zuerst (i01_three_cups.gd:142-143).\n- Die Kamera-Rückgabe aus der letzten Filmlinse gibt es schon (main.gd:1821-1843 _last_character_view, game_world.gd:1890 begin_story_camera_return).\n- Das Hämmern als Raumton ist mit vorhandenen Impacts metal_wood_heavy/light möglich (assets/audio/sfx).",
   "weaknesses": "Sichtachse zu Marcus (E7): Der Brunnen bei (-7,6) liegt nordöstlich hinter der Rückwand. Die Haustür liegt auf +Z, also südlich (village_layout.gd:11, Hausachsen in household_designs.gd:193/198). Marcus' Startpunkt (-3,0,4) (npc_behavior.gd:555-556) ist noch weiter weg. Durch die Tür gibt es keine Sichtachse, durch das Ostfenster rechnerisch auch nicht.\n\nSilvanus:\n- Er steht während I-01 „pending“ am Tisch und nicht an der Tür (companion_world.gd:30-34, i01_three_cups.gd:103-104).\n- Das Blickspiel am Frühstück setzt beide Eltern am Tisch voraus (breakfast_acting.gd:64-65).\n- _face_family dreht alle drei zueinander (opening_director.gd:941-971). „Rücken zum Raum“ verlangt dort eine Ausnahme.\n\nJulia:\n- Die Bibliothek hat keinen Clip zum Brotschneiden oder für Arbeit am Tisch. Julias eigene Clips sind idle, look, sit, drink, stand_up, pick_up, talk*, listen, wave, agree.\n- „Arbeitet weiter / bricht die Arbeit ab“ ist deshalb nicht als Wechsel zum Idle-Clip sichtbar, weil sie bereits Idle spielt.\n\nAufwachen:\n- wake_up_and_look_up (3,5 s, Sleeping) braucht einen Jungen, der auf dem Bett liegt. Heute steht er am Bett.\n- story_player_youth hat keinen eigenen stand_up (eigene Clips: idle, look, march, run, wave, catch_breath, kneel). Wenn er bei 34 s sitzend übergeben wird, springt die Figur bei der ersten Eingabe.\n\nWeitere Lücken:\n- Reaktionen im Spiel (Julias Blick zur Tür, Hammer setzt aus, „Lass ihn drin“ während der Steuerung) haben keine Grundlage. Der DialoguePlayer läuft nur in Film und Dialog (main.gd:1885-1887), ein Spiel-Hämmern gibt es nicht.\n- Ton gibt es im Spiel überhaupt nicht: CombatSfx wird nur in tests/combat_sfx_test.gd erzeugt. Es fehlen Assets für Regen, Traufe, Feuer und Kruste. synth_sfx.py hat kein Ton- oder Keramikmaterial (MATERIALS, Zeile 32-51).\n- Rückfallebene VID-B: sit_and_drink und Silvanus' eigenes drink (11,17 s) sind sitzend, Silvanus steht aber ohne Sitz am Tischende. Becher hält heute nur der Spieler (i01_props.gd:364, 384-388).\n- Weg „Hof“: Julia „deckt“ heute in null Sekunden, die Becher springen beim Wählen auf den Tisch (i01_three_cups.gd:417-421). Das Klirren beim Decken hat deshalb keinen Körpermoment.",
   "must_fix": "1. Marcus am Brunnen aus E7 streichen oder an die Südseite verlegen. Den Ton allein über Raumton führen.\n\n2. Silvanus während i01=pending an eine neue Türmarke setzen und für VID-B an den Tisch zurückholen. Betroffen:\n- companion_world.home()\n- I01.presentation silvanus_at_table\n- breakfast_acting.gd\n- Ausnahme in _face_family\n\n3. Keine neuen Ereignis-IDs wie I-01.cup.coin oder I-01.coin.table ohne Anpassung an drei Stellen:\n- expected_events (i01_three_cups.gd:510-543)\n- die Obergrenze von 24 (Zeile 569)\n- den Gleichheitsvergleich (614-622)\nBesser ist, den Ort der Münze rein aus i01_meal, i01_topic und completed abzuleiten.\n\n4. Julias Innehalten über Blick und Ton erzählen. Einen Ersatz-Arbeitsclip (z. B. female_stand_pick_fruit_basket, 6,17 s) nur nach Prüfung am Bild verwenden.\n\n5. Aufwachen:\n- Den Jungen auf das Bett legen (es gibt keinen Sitzmechanismus für story_player_youth, seat_action.gd unterstützt nur CIVIL_YOUTH).\n- Vor der Übergabe einen Bibliotheksübergang zum Stehen ketten (sit_to_stand_transition_male oder stand_up_*).\n\n6. Wahl im Raum:\n- reason() verlangt für alle drei Optionen höchstens 3,2 m zu Julia (i01_three_cups.gd:286-293). Die Tür ist etwa 4,1 m entfernt.\n- interactables() liefert für i01_choice nichts (641-659). Eine Marke home_door anlegen.\n- Der Endbeat wartet heute auf den Knopf „Selbst spielen“ (main.gd:1756-1762). Er muss automatisch übergeben.\n\n7. Eine Schicht für Raumton anlegen (Schleifen und Ereignisse an Beat-Zeiten) und die neuen Laute synthetisieren.\n\n8. Für VID-B stand_and_drink statt sit_and_drink verwenden. Den Becher an Silvanus' Handknochen binden, ohne IK.\n\nAufwand ca. 11–15 Personentage, davon ca. 8–10 für gemeinsame Bausteine."
  },
  {
   "key": "vorfall",
   "score": 4,
   "strengths": "Decimus ist als Figur vorhanden:\n- eigene Meshy-Figur story_decimus mit Clips idle, march, run, talk*, look, listen, agree, pick_up, sit_down, sit_idle, stand_up, wave (meshy_character_registry.gd:15-16, 43, 52, 110)\n- in der Dorfwelt vorhanden (village_life_world.gd:484, 683-684), über get_cinematic_figure erreichbar (game_world.gd:550-553)\n\nDecimus' Stimme gibt es mit Lippenspuren (manifest: village.idle.decimus 9,6 s, I-07.patrol_*). Die Rede, die „unter dem Karren untergeht“, lässt sich daher mit einer vorhandenen Aufnahme gedämpft umsetzen.\n\nstand_and_drink (8,87 s), listening_gesture und hand_on_hip_gesture sind in der Bibliothek. listening_gesture wird bereits vorgewärmt (village_person.gd:150, 744-755).\n\nDie technischen Angaben stimmen:\n- WindowKey warmweiß 1.0/0.95/0.86 und CameraFill (opening_director.gd:1253, 1268)\n- das Rig blendet bei der Übergabe aus (651, finish 223-258)\n\nDer Spannungsanlass kommt aus der Welt und ist historisch plausibel. Die Save-Schritte bleiben erhalten.",
   "weaknesses": "Die Startlage ist entgegen der Angabe „keine Save-ID“ eine Änderung am Spielstandformat:\n- fresh_state legt alle drei Becher auf „shelf“ (i01_three_cups.gd:39-41).\n- validate verlangt vor der Wahl dreimal „shelf“ (584-585) und verbietet im Weg „Helfen“ die Mischung aus shelf und table (587-588).\n- expected_events schreibt für jeden Becher am Tisch „I-01.cup.<owner>“ (519-521). Ein Becher, der von Anfang an auf dem Tisch steht, ergibt daher „Ereignisprotokoll und Weltzustand widersprechen sich“ (621-622).\n\nDie Schlüsselhandlung ist eine Becherübergabe zwischen zwei Erwachsenen:\n- Die Bibliothek hat keinen Clip zum Anbieten oder Übergeben.\n- „Julias leere Hand bleibt 1 s zu lang oben“ ginge nur mit einem eingefrorenen Bild, und das verbietet die Meshy-Regel aus dem Speicher.\n- Becher in Julias oder Silvanus' Hand gibt es nicht; i01_props bindet nur an den Spieler (i01_props.gd:364, 387-388).\n- „In einem Zug leer“ ist nur ein Ausschnitt aus den 8,87 s von stand_and_drink. Dazu kommen listening_gesture mit Becher in der Hand und das Abstellen.\n\nDecimus braucht Laufwege:\n- im Film zur Schwelle und weiter, im Spiel „an der nächsten Tür“\n- Filme versetzen heute keine Figuren (opening_director.gd:592)\n- es gibt kein Werkzeug für Laufwege im Film\n\nKamera und Licht:\n- duo_* rahmen immer gegen den Jungen (opening_director.gd:808-864). Für „Julia/Decimus an der Schwelle“ passt keine vorhandene Einstellung.\n- duo_* schalten außerdem das Innenlicht ab (_interior_weight, 1201-1211).\n- Das Rig im Spiel zu behalten heißt drei zusätzliche Lichter pro Frame. Der Schatten ist im SafeVegetation-Pfad ohnehin aus (1279).\n\nDie Aussage „story_reactions nutzt stand_and_drink bereits“ stimmt nur für Tests. story_actor.gd wird nur von tests/story_reactions_test.gd verwendet.\n\nWie bei den anderen Eröffnungen:\n- Silvanus steht im Spiel am Tisch, nicht an der Tür (companion_world.gd:30-34).\n- Es fehlt jede Ton-Wiedergabe.\n- Die Wahl im Raum scheitert an der 3,2-m-Regel (i01_three_cups.gd:291).\n\nDie Kontrolle kommt erst bei 0:46, und die Szene davor hat die meisten Hand-Requisit-Momente aller drei Eröffnungen.",
   "must_fix": "1. Neues Screenplay-Schema v5:\n- fresh_state, validate, expected_events und presentation anpassen.\n- Eine Migration für laufende Spielstände mit leerem Weg schreiben.\n- Den Becherinhalt (voll/leer) aus dem Zustand ableiten.\n- Tests ergänzen.\n\n2. Übergabe und erhobene Hand vollständig in den Schnitt legen. Keine Bildhalte.\n\n3. Becher an die Handknochen von Julia und Silvanus binden, ohne IK.\n\n4. stand_and_drink zeitlich beschneiden und am Bild prüfen.\n\n5. Eine Akteursspur im Film bauen (Clip, Blickrichtung, Position, Laufen nach OWNER_STRIDES). Sie muss bei Überspringen und Laden einen festen Endzustand haben.\n\n6. Decimus Posten und Laufwege für Film und I-01-Spiel geben (Runden im village_life_world).\n\n7. Neue I01-Einstellungen für die Schwelle anlegen und _interior_weight erweitern.\n\n8. WindowKey kühl stellen und das Rig im Spiel erhalten. Die Leistung auf dem Fold7 messen.\n\n9. Wahl im Raum, Raumton und Silvanus an der Tür wie bei „persoenlich“.\n\n10. Vier neue Sprachzeilen, dazu die Leitungsentscheidung zu I01_A_TABLE und I01_A_BED.\n\nAufwand ca. 15–19 Personentage."
  },
  {
   "key": "marcus",
   "score": 5,
   "strengths": "Marcus spielt fast nur mit eigenen Meshy-Clips: march, run, pick_up, look, talk, wave (story_marcus_0.glb). Seine Kinderfigur ist installiert (registry YOUTH_FRIEND, Zeile 38).\n\nDie technischen Angaben des Autors stimmen alle:\n- Marcus hat kein kneel und kein drink.\n- Julia und Silvanus haben sit, sit_idle und stand_up.\n- Der Junge hat nur idle, look, march, run, wave, catch_breath, kneel.\n- heavy_hammer_swing steht im Katalog.\n- Ein Ochsen-GLB gibt es nicht.\n- Die Sprechpause in visemes/I-01.contact.marcus.json liegt bei 5,09–5,5 s.\n\nDie Teilung der Zeile wird von der vorhandenen Wiedergabe getragen: _play_live_dialogue spielt Absätze einzeln (main.gd:1897-1900).\n\nFür das Eimerloch gibt es mit water_between() schon einen Wasserstrahl (i01_water_motion.gd:288).\n\nTeil A der Kontaktzeile dauert etwa 5,1 s und passt damit in E3 (6 s). I01_A_JOKE dauert 7,04 s und passt knapp in E7.\n\nDer Hauptmoment lässt sich als Insert mit Schnitt erzählen.",
   "weaknesses": "Der neue Becherzustand „bei Marcus“ greift tief in die Spiellogik:\n- validate erlaubt nur shelf, hand und table (i01_three_cups.gd:562), vor der Wahl nur shelf (584).\n- Im Weg „Helfen“ müssen alle Becher gemeinsam abgenommen werden (587).\n- take_jug, well, pour und meal verlangen _table_set (343, 352-353, 364-365, 369-370).\n- In den Wegen „Reden“ und „Helfen“ fehlt eine Regel, wann der Becher zurückkommt. Ohne sie bleibt der Ablauf stecken.\n\nMarcus muss ins Haus kommen:\n- get_cinematic_figure(„marcus“) liefert den Begleiter (game_world.gd:548-549). Sein gespeicherter Startpunkt (-3,0,4) liegt etwa 12 m vom Haus entfernt (npc_behavior.gd:555-556).\n- Das Haus hat einen erhöhten Boden. Filme haben keine Laufwege und versetzen keine Figuren (opening_director.gd:592).\n- Die I01-Besetzung lädt nur player, julia und silvanus in Nahdetail (1001-1004). Marcus stünde im Insert in niedriger LOD-Stufe; set_cinematic_detail lädt sonst synchron nach (village_person.gd:2219-2227).\n- i01_close_speaker kennt nur Julia und Silvanus (opening_director.gd:724-726).\n- Seine gespeicherte Beobachtungsposition darf nicht im Haus landen.\n\npick_up passt nicht zum Regal: Der Clip ist male_bend_over_pick_up (7,17 s) und greift zum Boden. Das obere Brett liegt auf 1,08 m (i01_props.gd:21).\n\nJulia sitzend:\n- An Julias Platz auf der Nordseite gibt es keinen Sitz. Ihre Marke liegt bei i01_three_cups.gd:21, der einzige Hocker steht auf der Südseite (settlement_dressing.gd:146-150).\n- Julias „sit“ ist chair_sit_idle_female, ein Sitz-Idle ohne Hinsetzen. Ihr stand_up ist sit_to_stand_transition_female (4,7 s).\n- Halb aufstehen und wieder setzen geht nur über einen Schnitt oder rückwärts abgespielte Clips.\n\nWeitere Punkte:\n- Die Teilung der Kontaktzeile braucht zwei neue Manifest-Einträge mit Text-Hash, geschnittenem Audio und verschobenen Visemes. Die Suche läuft über den genauen Text (voice_lines.gd).\n- Die neuen Entscheidungen M3 und M4 brauchen neue Ereignis-IDs und damit Änderungen an validate.\n- Fünf neue Sprachzeilen.\n- Ton, Silvanus an der Tür und die Wahl im Raum fehlen wie bei den anderen.",
   "must_fix": "1. Schema v5 mit Becherwert „marcus“:\n- validate, expected_events und presentation anpassen, Migration schreiben.\n- Eine feste Rückgaberegel festlegen, damit _table_set nicht blockiert, z. B. Rückgabe automatisch beim Brunnenkontakt oder spätestens vor i01_take_jug.\n\n2. Marcus' Auftritt im Film zeigen, ohne ihn in der Welt zu versetzen:\n- Der Auftritt muss sich bei Überspringen und Laden zurücksetzen.\n- Den Brunnen als gespeicherten Ort erst über eine geprüfte Transaktion setzen.\n\n3. In prepare_cinematic_cast für I01 „marcus“ ergänzen und i01_close_speaker auf Marcus erweitern.\n\n4. Den Griff zum Regal als Insert mit Schnitt erzählen. Becher an Marcus' Handknochen binden.\n\n5. Für Julia einen Sitz an ihrem Platz anlegen. Den Übergang zum Hinsetzen aus der Bibliothek holen (stand_to_sit_transition_male oder step_to_sit_transition) und am Bild prüfen. Das halbe Aufstehen über einen Schnitt lösen.\n\n6. I-01.contact.marcus bei etwa 5,3 s teilen und den Manifest-Eintrag neu bauen.\n\n7. Eimerstrahl mit water_between() und bucket_at() umsetzen. Am Bild prüfen, ob kneel beim Jungen auf das Loch trifft.\n\n8. Raumton, Silvanus an der Tür und Wahl im Raum wie bei „persoenlich“.\n\nAufwand ca. 14–18 Personentage."
  }
 ],
 "summary": "Prüfung nur lesend. Im Repository wurde nichts geändert, kein Build wurde gestartet. Achtung: opening_director.gd, village_person.gd und meshy_character_registry.gd werden gerade parallel bearbeitet (noch nicht eingecheckte Änderungen). Die Zeilenangaben für opening_director.gd gelten für den Stand vom 10.12. gegen 03:10 UTC.\n\n**Bewertung**\n- „persoenlich“: 6/10, ca. 11–15 Personentage. Am besten machbar, weil der Hauptmoment nur Ton und Blick braucht.\n- „marcus“: 5/10, ca. 14–18 Personentage.\n- „vorfall“: 4/10, ca. 15–19 Personentage. Hier hängt alles an Requisiten in den Händen Erwachsener, und dafür fehlt ein passender Meshy-Clip zum Übergeben.\n\n**Was allen drei fehlt (ca. 8–10 Personentage gemeinsam)**\n\n1. **Akteursspur im Film.** Filme bewegen heute keine Figuren und starten keine Bewegung zu einer Beat-Zeit. Sprecher spielen nur Sprech- und Zuhör-Clips (opening_director.gd:592, 662-686). Nötig ist eine Spur pro Beat mit Clip, Zeitpunkt, Blick, Richtung und Position, abgetastet nach der Filmzeit. Bausteine dafür gibt es: sample_pose (village_person.gd:1496), can_play (1647), OWNER_STRIDES. story_actor.gd ist nicht verdrahtet und läuft in Echtzeit.\n\n2. **Ton.** Im Spiel wird gar kein Geräusch abgespielt: CombatSfx wird nur in tests/combat_sfx_test.gd erzeugt. Es gibt keine Assets für Regen, Traufe, Feuer, Kruste, Karren oder Marschtritt. Brauchbar sind nur metal_wood als Hammer und crank als Brunnenkurbel. synth_sfx.py hat kein Material für Ton oder Keramik.\n\n3. **Wahl im Raum und Übergabe.**\n   - reason() verlangt für alle drei Wahlen höchstens 3,2 m zu Julia (i01_three_cups.gd:286-293).\n   - interactables() bietet für i01_choice nichts an (641-659).\n   - Der Endbeat wartet auf den Knopf „Selbst spielen“ (main.gd:1756-1762).\n   - Reaktionszeilen während der Steuerung gibt es nicht. Der DialoguePlayer läuft nur auf Dialog- und Filmbildschirmen (main.gd:1885-1887).\n   - Vorhanden und nutzbar: die Kamera-Rückgabe aus der letzten Filmlinse (main.gd:1821-1843, game_world.gd:1890).\n\n4. **Silvanus an der Tür.** Im Spiel steht er während I-01 am Tisch (companion_world.gd:30-34, i01_three_cups.gd:103-104, breakfast_acting.gd:64-65). Eine Tür in Arbeit, Hammer oder Arbeitsclip gibt es nicht. heavy_hammer_swing ist ein Kampfclip von 1,83 s, also bleibt das Hämmern Ton. Auch Julia hat keinen Clip zum Brotschneiden oder für Tischarbeit.\n\n5. **Prüfung am Bild auf dem Fold7.** Alle Einstellungen, alle drei Wege.\n\n**Risiken**\n\n- **Spielstand-IDs.** Neue Becherzustände und neue Ereignis-IDs scheitern an validate und expected_events. Das betrifft die Abgleiche (i01_three_cups.gd:510-543, 614-622), die zulässigen Becherwerte (562, 584, 587-594) und die Obergrenze von 24 Ereignissen (569). „vorfall“ und „marcus“ brauchen deshalb Schema v5 mit Migration. Die angebliche „keine Save-ID“ stimmt also nicht. Die Save-Schritte mother_morning, fill_water und father_morning bleiben in allen drei Eröffnungen unangetastet.\n- **Filme sind reine Funktionen des Spielstands** (i01_film.gd:2-5). Jeder neue Bildzustand (Münze, leerer Becher, Becher bei Marcus) muss sich aus dem Spielstand ableiten lassen.\n- **Überspringen** springt zur offenen Wahl oder zum Ende (main.gd:2169-2185). Die neuen Bewegungen brauchen deshalb einen festen Endzustand.\n- **Fortsetzen.** Der Film-Checkpoint speichert nur den Index, mit globaler VERSION (opening_checkpoint.gd:10-18). Ändert sich die Beatliste von „childhood_home“, setzt ein alter Stand an einem verschobenen Beat fort.\n- **Kamera-Rückgabe** greift nur, wenn die Linse höchstens 6 m vom Spieler entfernt ist und „Bewegung reduzieren“ aus ist (main.gd:1821-1824). Das Innenlicht blendet bei der Übergabe aus (opening_director.gd:651, 223-258).\n- **Leistung auf dem Handy.**\n  - Das Übertragen eines Bibliotheksclips kostet auf einem Desktop-Kern 17–68 ms (meshy_motion_library.gd:362-368). Alle neuen Clips müssen vor dem Film über prepare() vorgewärmt werden.\n  - set_cinematic_detail lädt die Detailstufe 0 synchron (village_person.gd:2219-2227). LOD0 ist bei Marcus 10,2 MB groß, bei Decimus 7,3 MB. Beide vorher laden.\n  - Den Schatten des Fensterlichts im SafeVegetation-Pfad aus lassen (opening_director.gd:1279).\n\n**Geometrie**\n\nVon innen gibt es keine Sichtachse zum Brunnen. Die Tür liegt auf +Z, der Brunnen bei (-7,6) hinter der Rückwand (village_layout.gd:11, household_designs.gd:193-201). Die Silvanus-Marke father (-16.2,16.7) sieht man durch die Tür nur aus dem Ostteil des Raums.\n\n**Aus dem Nutzerspeicher**\n\nZwei Vorgaben habe ich angewendet: nur Meshy-Clips, also keine eingefrorenen Bilder oder Posen (feedback_nur_meshy_animation), und Prüfung am Bild (feedback_bild_vor_test). Daraus folgt meine Empfehlung, Übergaben und das halbe Aufstehen in den Schnitt zu legen. Becher sollen an Handknochen gebunden werden, ohne neue IK. Bestehende prozedurale Handführungen gibt es bereits in i01_props.gd (_wrists) und in market_jug_handoff.gd (_reach).\n\n**Für den Speicher**\n\nNichts Neues. Projektfakten gehören laut feedback_imperathen_repo_scope ins Imperathen-Repository, nicht in den allgemeinen Speicher."
}
