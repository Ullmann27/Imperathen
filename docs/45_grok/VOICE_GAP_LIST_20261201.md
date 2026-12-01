# Stimmen-Lückenliste Band 1 (generiert)

Erzeugt mit `python tools/story/voice_gap_report.py --markdown <Datei>`. Abgleich wie `voice_lines.gd`: exakter Text (SHA-256, 16 Zeichen) und Sprecher.
Erzähler/Chronik und Spielerzeilen sind ausgenommen. I-00 steht nicht in den Missions-JSONs (Texte in `opening_story.gd`), dessen Aufnahmen sind unten bei den nicht über Missionsdaten gebundenen Aufnahmen gelistet.

- NPC-Texte gesamt: 92
- mit passender Aufnahme: 28
- **ohne Aufnahme: 64**
- Aufnahmen im Manifest: 45, davon über Missionsdaten gebunden: 36

## Wartet auf Entscheidung Heinz

Ist-Zustand, nichts geändert: `I-01.fill_water.result`, `I-01.mother_morning` haben einen nach der Aufnahme geänderten Text und werden nicht abgespielt (Untertitel bleibt). Neu aufnehmen oder Text zurücksetzen entscheidet Heinz.

## Lücken (NPC-Text ohne Aufnahme)

| # | Mission | Stelle | Sprecher | Text |
|---|---|---|---|---|
| 1 | I-01 | `slice/steps/i01_topic/text` | silvanus | »Sextus hat mir einmal geholfen, ohne dass ich fragen musste. Und du – worüber willst du reden?« |
| 2 | I-01 | `slice/contact_lines/marcus` | marcus | »Du auch schon wach? Ich soll Wasser holen, aber der Eimer am Brunnen hat ein Loch. Wenn du nachher zum Markt gehst – ich kenne eine Abkürzung an der Gasse.« |
| 3 | I-01 | `slice/contact_lines/cassia` | cassia | »Früh unterwegs? Ich lege gerade die Waren aus. Sag deiner Mutter, ihre Bestellung liegt bereit, sobald jemand mit dem Denar kommt.« |
| 4 | I-01 | `slice/contact_lines/aelia` | aelia | »Siehst du diesen Stein? Er trägt drei andere. Wenn er fehlt, fällt die Ecke. So ist das mit vielen Dingen im Dorf.« |
| 5 | I-03 | `steps/deliver_food/text` | julia | »Du hast zugehört und die richtige Bestellung gebracht. Dein Vater möchte, dass du heute Sextus kennenlernst, seinen ältesten Freund. Frag ihn, was du in die Schmiede mitbringen sollst; dann kommst du nicht mit leeren Händen.« |
| 6 | I-03 | `slice/steps/i03_coin/text` | cassia | Marcus hält Cassia zwei Asse hin: »Gestern hast du zwei gesagt!« Cassia schüttelt den Kopf: »Für diesen Topf sind es drei.« |
| 7 | I-03 | `slice/lines/I03_A_STREET` | marcus | »Da bist du ja. Ich soll für meine Mutter Salz holen, zwei Asse hat sie mir mitgegeben. Durch die Gasse sind wir schneller am Markt als über den Platz.« |
| 8 | I-03 | `slice/lines/I03_A_WORRY` | marcus | »Unser Ochse lahmt. Wenn das nicht besser wird, muss ich im Sommer mit aufs Feld und darf nicht mit Varro in den Wald. Sag das keinem.« |
| 9 | I-03 | `slice/lines/I03_A_REACT_TOGETHER` | marcus | »Gut. Dann gehen wir zusammen.« |
| 10 | I-03 | `slice/lines/I03_A_REACT_LATER` | marcus | »Dann bis gleich bei Cassia. Aber komm wirklich, ich warte am Stand.« |
| 11 | I-03 | `slice/lines/I03_A_REACT_APART` | marcus | »Wie du willst. Ich bin trotzdem zuerst da.« |
| 12 | I-03 | `slice/lines/I03_B_CASSIA` | cassia | »Zwei Asse kostet das kleine Maß. Deine Mutter hat mir aber den großen Topf geschickt, und das große Maß kostet drei. Gestern habe ich dir den Preis für das kleine genannt. Gelogen hat keiner von uns.« |
| 13 | I-03 | `slice/lines/I03_B_MARCUS_WATCH` | marcus | »Mutter hat mir zwei Asse gegeben und gesagt, das reicht. Mehr weiß ich auch nicht.« |
| 14 | I-03 | `slice/lines/I03_B_MARCUS_OFFER` | marcus | »Du musst das nicht für mich machen. Aber wenn du es ernst meinst, vergesse ich es dir nicht.« |
| 15 | I-03 | `slice/lines/I03_B_MARCUS_OBJECT` | marcus | »Du hättest dich nicht einmischen müssen. Ich habe nur gesagt, was sie mir gestern gesagt hat.« |
| 16 | I-03 | `slice/lines/I03_B_RESOLVE_CLARIFY` | cassia | »Dann messen wir das kleine Maß ab. Füll es selbst in den Topf, dann sieht seine Mutter, wie viel zwei Asse sind.« |
| 17 | I-03 | `slice/lines/I03_B_RESOLVE_SERVICE` | cassia | »Das große Maß also. Für das fehlende As bringt ihr mir einen Krug Wasser vom Brunnen, dann ist es bezahlt. Angeschrieben wird nichts.« |
| 18 | I-03 | `slice/lines/I03_B_RESOLVE_DEBT` | cassia | »Das große Maß also. Das dritte As bringst du mir morgen, Marcus. Ich schneide eine Kerbe ins Holz, und dein Freund hat es gehört.« |
| 19 | I-03 | `slice/lines/I03_B_RESOLVE_REFUSE` | cassia | »Dann bleibt das Salz heute hier. Nimm deine zwei Asse wieder mit und frag deine Mutter, welches Maß sie will.« |
| 20 | I-03 | `slice/lines/I03_C_OPEN_FRIENDLY` | marcus | »Das mit dem Salz hätte ich allein nicht so hinbekommen. Gehen wir zusammen zurück?« |
| 21 | I-03 | `slice/lines/I03_C_OPEN_DEBT` | marcus | »Morgen muss ich ihr das As bringen. Wenn ich es vergesse, erinnerst du mich. Gehen wir zusammen zurück?« |
| 22 | I-03 | `slice/lines/I03_C_OPEN_NONE` | marcus | »Jetzt komme ich ohne Salz heim. Wenigstens habe ich die zwei Asse noch. Kommst du mit?« |
| 23 | I-03 | `slice/lines/I03_C_OPEN_DISPUTE` | marcus | »Vor Cassia hast du so geredet, als hätte ich mir den Preis ausgedacht. Das merke ich mir.« |
| 24 | I-03 | `slice/lines/I03_C_TOGETHER` | marcus | »Dann komm. Bis zur Gasse haben wir denselben Weg.« |
| 25 | I-03 | `slice/lines/I03_C_TOGETHER_TENSE` | marcus | »Von mir aus. Aber reden müssen wir nicht.« |
| 26 | I-03 | `slice/lines/I03_C_APART` | marcus | »Gut. Bis morgen.« |
| 27 | I-03 | `slice/lines/I03_C_APOLOGY` | marcus | »Schon gut. Ich war auch laut. Bis zur Gasse haben wir denselben Weg.« |
| 28 | I-03 | `slice/lines/I03_A_HOOK_WELL` | marcus | »Heute Morgen am Brunnen hast du mir zugehört, als der Eimer leckte. Dafür zeig ich dir jetzt die Abkürzung.« |
| 29 | I-04 | `steps/woodcutter_request/text` | silvanus | »Sextus kennt mich länger, als du lebst. Am Holzlager westlich des Dorfes liegt ein markiertes Bündel Kleinholz für seine Esse. Nimm nur das kleine Bündel; die schweren Stämme bleiben liegen. Mach erst die Arbeit – reden können wir danach immer noch.« |
| 30 | I-04 | `steps/deliver_kindling/text` | sextus | »Du bist also Silvanus’ Kind. Dein Vater und ich kennen uns länger, als du lebst. Du hast den Weg selbst gemacht und das richtige Holz gebracht. Wenn du etwas nicht kannst, sag es. Dann kann ich es dir zeigen. Wenn du einen Probemorgen versuchen möchtest, rede vorher mit deinem Vater.« |
| 31 | I-04 | `steps/apprentice_permission/text` | silvanus | »Du musst nicht der Stärkste sein. Du musst wissen, wann du stehenbleibst. Ein Probemorgen ist in Ordnung, wenn Sextus dabeibleibt und du auf seine Anweisungen hörst. Geh heute noch zu ihm und vereinbare, was du morgen tun darfst.« |
| 32 | I-04 | `steps/smith_trial/text` | sextus | »Morgen zeige ich dir Blasebalg, Amboss und Kühlbottich. Heute ruhst du dich aus. Du fasst kein heißes Werkstück an, bevor ich es dir sage. Sieh hin, bevor du Kraft brauchst.« |
| 33 | I-04 | `slice/steps/i04_work/text` | sextus | »Hier fasst du nichts Heißes an. Aber es gibt genug zu tun: Das Kleinholz muss an die Esse, und Fabius wartet auf eine Nachricht von mir. Oder du siehst erst einmal nur zu.« |
| 34 | I-04 | `slice/steps/i04_note_give/text` | fabius | »Von Sextus? Zeig her. Zwei Körbe bis zum Markttag, das schaffe ich. Sag ihm, die Kohle kommt trocken.« |
| 35 | I-04 | `slice/steps/i04_topic/text` | sextus | »Komm her an den Amboss. Sieh dir diese beiden Zangen an, bevor du mich etwas fragst.« |
| 36 | I-04 | `slice/lines/I04_A_SILVANUS` | silvanus | »Sextus, das ist mein Junge. Er hat das Bündel allein vom Holzlager hergetragen.« |
| 37 | I-04 | `slice/lines/I04_A_MEMORY` | sextus | »Allein? Dein Vater bringt mir das Holz für diese Esse, seit ich ihm auf dem Weg nach Aquileia die Achse geflickt habe. Ich habe ihm nie gesagt, dass das nur ein halber Tag Arbeit war.« |
| 38 | I-04 | `slice/lines/I04_A_ASK` | sextus | »Hier fasst du nichts Heißes an. Aber es gibt genug zu tun: Das Kleinholz muss an die Esse, und Fabius wartet auf eine Nachricht von mir. Oder du siehst erst einmal nur zu.« |
| 39 | I-04 | `slice/lines/I04_A_REACT_STACK` | sextus | »Gut. Nimm immer nur so viel, wie du mit einem Arm halten kannst, und schichte es neben den Blasebalg.« |
| 40 | I-04 | `slice/lines/I04_A_REACT_MESSAGE` | sextus | »Dann nimm dieses Wachstäfelchen. Fabius ist der Holzfäller. Sag ihm, ich brauche bis zum Markttag zwei Körbe Kohle.« |
| 41 | I-04 | `slice/lines/I04_A_REACT_WATCH` | sextus | »Auch gut. Wer zuerst hinsieht, verbrennt sich seltener. Bleib auf dieser Seite vom Amboss.« |
| 42 | I-04 | `slice/lines/I04_B_SEXTUS` | sextus | »Die eine hält noch ein Jahr, die andere bricht beim nächsten heißen Eisen. Von außen sehen sie fast gleich aus. Darum prüfe ich jedes Werkzeug, bevor ich es ins Feuer halte.« |
| 43 | I-04 | `slice/lines/I04_B_WORK_STACK` | sextus | »Dein Holz liegt trocken und luftig. So brennt es, wenn ich es brauche.« |
| 44 | I-04 | `slice/lines/I04_B_WORK_MESSAGE` | sextus | »Fabius hat die Nachricht, sagst du. Dann kommt die Kohle rechtzeitig.« |
| 45 | I-04 | `slice/lines/I04_B_WORK_WATCH` | sextus | »Du hast zugesehen und nichts angefasst. Das ist mehr, als mancher Erwachsene schafft.« |
| 46 | I-04 | `slice/lines/I04_B_TOPIC_CRAFT` | sextus | »Eisen verzeiht keine Eile. Hier, ein kalter, krummer Nagel. Wenn du wiederkommst, zeige ich dir, wie man ihn gerade richtet. So lange bleibt er auf dem Ambossstock liegen.« |
| 47 | I-04 | `slice/lines/I04_B_TOPIC_RIDING` | sextus | »Die Händler nach Aquileia bringen mir ihre Pferde, wenn ein Huf ausbricht oder am Zaumzeug ein Ring fehlt. Ein Pferd merkt, ob du Angst hast. Wenn eines hier steht, darfst du den Strick halten, mehr nicht.« |
| 48 | I-04 | `slice/lines/I04_B_TOPIC_FATHER` | sextus | »Dein Vater redet nicht viel über sich. Frag ihn nach der Achse und dem Winter. Und wenn er abwinkt, frag mich noch einmal.« |
| 49 | I-04 | `slice/lines/I04_C_LESSON_CRAFT` | sextus | »Und der Nagel wartet auf dem Ambossstock, bis du wiederkommst.« |
| 50 | I-04 | `slice/lines/I04_C_LESSON_RIDING` | sextus | »Wenn morgen ein Händler mit Pferd kommt, rufe ich dich.« |
| 51 | I-04 | `slice/lines/I04_C_LESSON_FATHER` | sextus | »Und frag deinen Vater nach der Achse.« |
| 52 | I-06 | `steps/deliver_hinge/text` | cassia | »Das ist der Griff für meine Truhe. Ein Versprechen wiegt genau so viel wie die Ware, die am Ende wirklich ankommt. Zwei Denare sind dein vereinbarter Botenlohn. Hilfst du mir auch bei der Abrechnung einer kleinen Nachbarschaftsbestellung?« |
| 53 | I-06 | `steps/market_trade/text` | cassia | »Du kannst feilschen. Du kannst mich aber nicht dazu bringen, fünf Säcke aus drei zu machen. Also: Du kannst den vereinbarten Lohn von zwei Denaren nehmen. Oder du lässt einen Denar beim Nachbarn, dessen Krug zerbrochen ist. Ich merke mir beides: einen eingehaltenen Preis und eine freiwillige Hilfe.« |
| 54 | I-06 | `steps/smith_apprentice/text` | sextus | »Du bist wiedergekommen, hast das Werkstück geliefert und Rechenschaft abgelegt. Du kannst bei mir weiterlernen. Ein paar Arbeitsfolgen machen dich noch nicht zum Meister; wir nehmen uns Zeit.« |
| 55 | I-07 | `steps/family_report/text` | julia | »Du hast heute Menschen geholfen und selbst etwas verdient. Beides hat Zeit gekostet. Leg die Arbeit für heute beiseite; morgen kannst du den Wachmann nach einer begleiteten Dorfrunde fragen.« |
| 56 | I-07 | `steps/patrol_brief/text` | decimus | »Ich brauche keine Heldenmeldung. Ich brauche eine Zahl, einen Ort und jemanden, der dort wirklich steht. Du gehst mit dem Wachmann, nicht allein auf Wache: innerer Weg, Wagenstraße, Tor. Ihr beobachtet und meldet; ihr sucht keinen Kampf.« |
| 57 | I-07 | `steps/patrol_report/text` | decimus | »Zeig mir, was du weißt. Nicht, was du vermutest. – Gut. Du hast die ganze Runde gemacht und nur berichtet, was du gesehen hast. Für heute reicht es; geh zu deiner Familie zurück.« |
| 58 | I-07 | `steps/healer_request/text` | aurelia | »Er braucht Ruhe und soll heute nicht am Tor stehen. Bring ihm dieses vorbereitete Päckchen. Danach kann er mit deinen Eltern klären, ob du für einen kurzen Tagesdienst am Tor aushelfen darfst.« |
| 59 | I-07 | `steps/deliver_medicine/text` | severus | »Danke. Ich bleibe heute hier. Decimus teilt die Wache ein; du könntest nach der bekannten Runde eine kurze Nachricht überbringen. Frag erst deinen Vater. Die Leihsachen bleiben Eigentum der Wache.« |
| 60 | I-07 | `steps/watch_permission/text` | silvanus | »Du musst nicht der Stärkste sein. Du musst wissen, wann du stehenbleibst. Decimus bleibt verantwortlich; eine kurze Aushilfe am inneren Tor ist erlaubt. Du gehst nicht auf einen Feldzug und kommst mit den Leihsachen zum Wachmann zurück.« |
| 61 | I-07 | `steps/borrow_gear/text` | severus | »Helm und kleiner Holzschild gehören der Wache. Prüfe den Weg, bleib im bekannten Torabschnitt und melde Cassia, dass ihr Wagen passieren kann. Danach bringst du alles zurück.« |
| 62 | I-07 | `steps/watch_message/text` | cassia | »Gut, dann schicke ich den Wagen über den geprüften Weg. Geh jetzt zum Wachmann und gib die Leihsachen ab. Ein Dienst endet mit einer ordentlichen Übergabe.« |
| 63 | I-07 | `steps/return_gear/text` | severus | »Du hast die Nachricht gebracht und die Sachen vollständig zurückgegeben. Zwei Denare sind dein Botenlohn. Ich erhole mich und übernehme meine bisherige Stelle wieder, sobald sie frei ist. Geh nach Hause.« |
| 64 | I-09 | `steps/family_evening/text` | julia | »Ein Haus ist nicht nur Holz. Es sind die Menschen, die wissen, wo du deinen Becher abstellst. Du kennst inzwischen den Markt, die Werkstätten und den Weg zum Tor. Für heute essen wir zusammen und machen die Tür zu.« |

## Zuordnung der vorhandenen Aufnahmen

Status: `bound` = exakter Text+Sprecher in den Daten; `stale_text` = Ziel-ID existiert, Text wurde nach der Aufnahme geändert (Aufnahme spielt nicht); `unbound` = keine passende Stelle in Missionsdaten/I-00 (z. B. Text aus `main.gd`/`village_childhood.gd`).

| line_id | Sprecher | Dauer s | gebunden an | Status |
|---|---|---|---|---|
| `I-00.i00_caesar` | caesar | 4.124 | `I-00/opening_story.gd/i00_caesar` | bound |
| `I-00.i00_departure` | caesar | 6.931 | `I-00/opening_story.gd/i00_departure` | bound |
| `I-00.i00_detail` | narrator | 11.027 | `I-00/opening_story.gd/i00_detail` | bound |
| `I-00.i00_labienus` | labienus | 5.379 | `I-00/opening_story.gd/i00_labienus` | bound |
| `I-00.i00_legions` | narrator | 11.369 | `I-00/opening_story.gd/i00_legions` | bound |
| `I-01.family_voice` | julia | 9.409 | – | unbound |
| `I-01.father_morning` | silvanus | 14.863 | `I-01/steps/father_morning/text` | bound |
| `I-01.father_morning.result` | narrator | 4.72 | `I-01/steps/father_morning/result` | bound |
| `I-01.fill_water.result` | narrator | 7.671 | – | stale_text – **wartet auf Entscheidung Heinz** (Aufnahme spielt nicht) |
| `I-01.fill_water.result.78742b072f1202c1` | narrator | 6.004 | `I-01/steps/fill_water/result` | bound |
| `I-01.home_morning` | narrator | 10.763 | – | unbound |
| `I-01.mother_morning` | julia | 19.669 | – | stale_text – **wartet auf Entscheidung Heinz** (Aufnahme spielt nicht) |
| `I-01.mother_morning.a771eeeb079f266c` | julia | 16.258 | `I-01/steps/mother_morning/text` | bound |
| `I-01.mother_morning.result` | narrator | 6.736 | `I-01/steps/mother_morning/result` | bound |
| `I-01.village_lives` | narrator | 9.324 | – | unbound |
| `I-02.i02_basket` | aurelia | 9.818 | – | unbound |
| `I-02.i02_basket.result` | narrator | 1.855 | – | unbound |
| `I-02.i02_correct` | julia | 7.476 | – | unbound |
| `I-02.i02_correct.result` | narrator | 3.382 | – | unbound |
| `I-03.market_meeting` | cassia | 10.802 | `I-03/steps/market_meeting/text` | bound |
| `I-03.market_meeting.result` | narrator | 2.942 | `I-03/steps/market_meeting/result` | bound |
| `I-03.market_purchase` | cassia | 8.025 | `I-03/steps/market_purchase/text` | bound |
| `I-03.market_purchase.result` | narrator | 5.96 | `I-03/steps/market_purchase/result` | bound |
| `I01_A_BED` | julia | 8.705 | `I-01/slice/steps/i01_choice/text`, `I-01/slice/lines/I01_A_BED` | bound |
| `I01_A_JOKE` | silvanus | 7.041 | `I-01/slice/lines/I01_A_JOKE` | bound |
| `I01_A_REACT_HELP` | julia | 6.818 | `I-01/slice/lines/I01_A_REACT_HELP` | bound |
| `I01_A_REACT_TALK` | julia | 7.792 | `I-01/slice/lines/I01_A_REACT_TALK` | bound |
| `I01_A_REACT_YARD` | julia | 3.651 | `I-01/slice/lines/I01_A_REACT_YARD` | bound |
| `I01_A_TABLE` | narrator | 8.443 | `I-01/slice/lines/I01_A_TABLE` | bound |
| `I01_B_JULIA_ABSENT` | julia | 3.724 | `I-01/slice/lines/I01_B_JULIA_ABSENT` | bound |
| `I01_B_JULIA_CUPS` | julia | 5.03 | `I-01/slice/lines/I01_B_JULIA_CUPS` | bound |
| `I01_B_JULIA_DECLINED` | julia | 6.746 | `I-01/slice/lines/I01_B_JULIA_DECLINED` | bound |
| `I01_B_JULIA_FULL` | julia | 5.071 | `I-01/slice/lines/I01_B_JULIA_FULL` | bound |
| `I01_B_JULIA_WATER` | julia | 4.4 | `I-01/slice/lines/I01_B_JULIA_WATER` | bound |
| `I01_B_SEXTUS` | silvanus | 16.579 | `I-01/slice/lines/I01_B_SEXTUS` | bound |
| `I01_B_TABLE` | narrator | 4.204 | `I-01/slice/lines/I01_B_TABLE` | bound |
| `I01_B_TOPIC_CONTACT_AELIA` | silvanus | 4.661 | `I-01/slice/lines/I01_B_TOPIC_CONTACT_AELIA` | bound |
| `I01_B_TOPIC_CONTACT_CASSIA` | julia | 4.139 | `I-01/slice/lines/I01_B_TOPIC_CONTACT_CASSIA` | bound |
| `I01_B_TOPIC_CONTACT_MARCUS` | julia | 6.501 | `I-01/slice/lines/I01_B_TOPIC_CONTACT_MARCUS` | bound |
| `I01_B_TOPIC_FIELDS` | julia | 7.597 | `I-01/slice/lines/I01_B_TOPIC_FIELDS` | bound |
| `I01_B_TOPIC_WORKSHOP` | silvanus | 10.262 | `I-01/slice/lines/I01_B_TOPIC_WORKSHOP` | bound |
| `I01_C_CASSIA` | silvanus | 4.975 | `I-01/slice/lines/I01_C_CASSIA` | bound |
| `I01_C_FAREWELL` | silvanus | 5.508 | `I-01/slice/lines/I01_C_FAREWELL` | bound |
| `I01_C_HELPED` | silvanus | 8.0 | `I-01/slice/lines/I01_C_HELPED` | bound |
| `I01_C_MARCUS` | silvanus | 4.986 | `I-01/slice/lines/I01_C_MARCUS` | bound |
