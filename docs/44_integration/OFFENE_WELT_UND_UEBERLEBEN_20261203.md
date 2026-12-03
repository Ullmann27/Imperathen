# IMPERATHEN – Offene Welt außerhalb von Valdora: Landschaft, Wald, Tiere, Jagd, Hunger, Durst, Ausdauer

Stand 03.12.2026. Auftrag von Heinz an Astra, aufgeschrieben von Claude. Dieses Dokument erklärt, **was Heinz außerhalb
des Dorfs will**, was davon im Code schon existiert und wie es gebaut und abgenommen werden kann. Es gehört zur
Übergabe [`UEBERGABE_ASTRA_20261203.md`](UEBERGABE_ASTRA_20261203.md) und ändert deren Regeln nicht.

**Kennzeichnung in diesem Dokument**

| Zeichen | Bedeutung |
|---|---|
| **[Heinz]** | Wunsch oder Vorgabe von Heinz (wörtlich zitiert oder aus seinen Vorgaben im Repository) |
| **[vorhanden]** | im Code oder in Daten nachgesehen, mit Datei:Zeile; nicht automatisch fertig oder abgenommen |
| **[Vorschlag]** | Claudes Vorschlag; Zahlen und Abläufe sind Startwerte, die Heinz bestätigt oder ändert |
| **[Lücke]** | fehlt, und es gibt noch keinen freigegebenen Weg dafür |

Nichts in diesem Dokument ist implementiert, außer was als **[vorhanden]** markiert ist.

---

## 1. Was Heinz will

**[Heinz] am 03.12.2026, wörtlich:** „… und Open World und dass er eben außerhalb des Dorfs weiterarbeiten soll, die
Gegend aufregend machen soll, auch schon mit im Wald und die Tiere. Man muss auch jagen gehen, wenn man Hunger hat,
Durst, was trinken gehen, wenn man durstig ist, man verliert Leben, wenn man nichts trinkt oder isst, bei Trinken
schneller als wie bei Essen, Ausdauer, beim Laufen muss trainiert werden. Also erklären doch mal alles, was wir wollen.“

Daraus folgen sieben Bausteine:

1. **Landschaft außerhalb des Dorfs**, die man erkunden will – nicht leere Fläche, sondern Orte, Wege, Wasser,
   Aussichten, Ereignisse.
2. **Wald** als eigener, dichter, lebendiger Raum.
3. **Tiere**, die sich wie Tiere verhalten: fressen, ziehen, wittern, fliehen, jagen.
4. **Jagd** als echte Handlung: Spuren, Anschleichen, Schuss, Nachsuche, Bergen, Verwerten.
5. **Hunger**: Wer nicht isst, wird schwächer und verliert schließlich Leben.
6. **Durst**: wie Hunger, aber **schneller**; Wasser muss man finden und trinken gehen.
7. **Ausdauer**: Laufen kostet Kraft; wer viel läuft, kann mit der Zeit länger und schneller laufen (Training).

**[Heinz] frühere Vorgaben, die dazu passen** (im Repository):

- Open World über Europa erweiterbar, Maßstab für räumliche Glaubwürdigkeit GTA VI, Landschaft wie Assassin’s Creed
  Valhalla; persistente Karten-, Höhen- und Regionendaten; „keine Behauptung einer fertigen Riesenkarte“
  (`docs/00_governance/GAME_DIRECTION_2026-11-26_E.md`, Punkt 15).
- Die Welt entwickelt sich ohne den Spieler weiter; Strategiekarte, Open World und Missionen nutzen **einen**
  autoritativen Weltzustand (`docs/00_governance/DECISION_LOG.md`, D‑021).
- Spielstruktur wie übliche Open-World-Spiele: Läden, Missionsabholung, Basis (D‑058).
- Spätere freie Gründung „an geeigneten und erlaubten Stellen mit Wasser, Versorgung, Nahrung, Jagd und Handel“
  (`docs/44_integration/CAMPAIGN_DIRECTION_WATER_AND_LIFE_20261127.md:37`).
- Fähigkeiten wachsen durch Handlungen (`GAME_DIRECTION_2026-11-26_E.md`, Punkt 13).
- Aufgabenliste dieser Sitzung (Heinz’ Wunsch vom 02.12.): „Große Welt: Senat/Senatoren, Feldherren, Feldlager,
  Bogenstand und Trainer, Wald, Tiere, Nebenquests“.
- Spielbeginn 58 v. Chr., Valdora (fiktiv) bei Aquileia, zwölfjähriges Bauernkind ohne Geld, Waffen, Rüstung, Rang
  (`GAME_DIRECTION_2026-11-26_E.md`, Punkt 8).

**Was Heinz nicht will** (gilt auch hier): keine alten Baukastenfiguren, auch nicht als Jäger, Reisende oder in der
Ferne; keine Ersatzfiguren; kein KI-Video als Spielbeleg; keine Prüfschranke lockern; Hände und Weltkontakt sind
Sperrkriterien (Hand am Bogen, am Wasserschlauch, am erlegten Tier).

---

## 2. So soll es sich anfühlen – ein Nachmittag außerhalb von Valdora [Vorschlag]

Diese Szene beschreibt das Ziel als Erlebnis. Sie ist kein Drehbuch und ändert keine Mission.

> Der Junge verlässt Valdora am frühen Nachmittag über den Feldweg. Hinter dem letzten Zaun wird es still: Grillen,
> Wind im Gras, in der Ferne Hundegebell. Am Waldrand liegt Losung, daneben Trittsiegel im weichen Boden – ein Reh,
> nicht alt. Die Sonne steht hoch, der Junge ist seit dem Morgen unterwegs; am Bildrand erscheint die Wasserleiste,
> halb leer, und er sagt halblaut: „Ich hab Durst.“ Er folgt dem Rauschen bergab zum Bach, kniet sich hin, schöpft mit
> der Hand und trinkt; den Trinkschlauch füllt er gleich mit. Bachaufwärts, an der Furt, stehen zwei Rehe. Er geht in
> die Hocke, schleicht gegen den Wind über das Moos – nicht über das trockene Laub –, spannt den Jagdbogen, den ihm
> Titus nach der Lektion am Bogenstand gegeben hat. Der Pfeil streift nur. Die Rehe springen ab, eines zieht eine
> dünne Blutspur. Er folgt ihr, verliert sie am Hang, findet sie wieder. Er rennt den Hang hinauf, nach wenigen
> Sekunden geht ihm die Luft aus, er bleibt stehen, stützt die Hände auf die Knie und verschnauft. Oben, auf dem
> Aussichtsfelsen, sieht er Valdora im Tal, den Rauch der Schmiede und die Straße nach Aquileia. Es dämmert. Aus dem
> Wald kommt ein Heulen. Er kehrt um, mit leerem Magen, aber mit dem Wissen, wo die Rehe trinken. Wochen später
> läuft er denselben Hang ohne Pause hinauf.

Daran wird jedes Teilsystem gemessen: Will der Spieler weitergehen? Versteht er ohne Text, was sein Körper braucht?
Fühlt sich der Erfolg verdient an?

---

## 3. Was schon da ist

Bestandsaufnahme am 03.12.2026 auf `11dab91d` (Pfade unter `prototype/scripts/`, wenn nicht anders angegeben). Ein
Prüfer hat den Code gelesen; Claude hat die tragenden Stellen (Geschwindigkeiten, Laufen ohne Ausdauerkosten,
Weltuhr, Anzeige, Speicherschlüssel, Quelle, Bach, Waldrand, Bogen, Fußweg, Vorräte der Gefährten) selbst am Code
nachgesehen. Vor jedem Umbau die genannte Stelle erneut bestätigen.

**Kurz:** Man kann Valdora heute verlassen und über ein 32 km breites, prozedurales Gelände gehen. Außerhalb des Dorfs
sind nur der Weidenhof (mit kleiner Quelle) und der alte Steinbruch gebaut. Es gibt keine Tiere, keinen Hunger und
keinen Durst des Spielers, Laufen kostet keine Ausdauer, und im Kindheitskapitel läuft die Weltuhr nicht mit der
Echtzeit mit.

### 3.1 Welt und Gelände **[vorhanden]**

| Was | Stand | Fundstelle |
|---|---|---|
| Größe | 32 × 32 km Planungsfläche, Sektoren zu 250 m (128 × 128); 3 × 3 Regionen mit Namen wie „Nördliche Wälder“, „Flusslande“ – nur Bezeichnungen | `world/world_stream_plan.gd:5-9`, `:21-30`, `:67-72`, `:111-117` |
| Höhen | Formel, kein Höhenbild: flach bis 125 m um das Dorf, Übergang bis 500 m, Bereich −35 bis 320 m | `world_stream_plan.gd:124-139` |
| Nachladen | Sektoren als 12 × 12-Gitter (~20,8 m), je Bild höchstens 2 Netze und 2 Kollisionen, höchstens 145 Sektoren; Kollision nur nah; ferne Höhenzüge ohne Kollision | `world/regional_terrain.gd:9-19`, `:168-183`, `:210-216`, `:290-303`; `world/land/far_relief.gd:7` |
| Grenzen | Spieler auf ±15 999 m begrenzt; alte Randwände im Dorfmodus aus; Palisade mit Toren um das Dorf | `world/game_world.gd:259-262`, `:998-1018`, `:1649-1650` |
| Begehbare Wege | nur Osttor → alter Steinbruch (1500, −750), etwa 1,8 km, mit Abzweig zum Weidenhof (241, 119); 15 weitere Orte nur „geplant“; vier Dorfwege enden nach 330–420 m | `world/regional_footpath.gd:6-10`, `:80-84`, `:137-178`; `world_stream_plan.gd:38-64`; `world/village/valdora_land.gd:9-21` |
| Stadt | kein Fußweg; die Theke am Weidenhof öffnet die Stadt als eigene Szene (±700 m) | `world/regional_waystation.gd:29-30`; `main.gd:860-864`; `world/city_exploration_state.gd:6` |

### 3.2 Wasser **[vorhanden]**

| Was | Stand | Fundstelle |
|---|---|---|
| Dorfbach | bei x ≈ −28, etwa 7,5 m breit, offen bis z = 65, dann Niedermoorrinne bis z = 112; Wasserfläche −0,16 m, Bett 0,62 m tief; eigene Kollision und Brücke | `world/village/valdora_land.gd:23-34`, `:89-112`; `world/village/brook.gd:1-31`; `game_world.gd:892-907` |
| Quelle am Weidenhof | Mitte (208,3; 166,7), 30 × 23 m, Wasserspiegel 4,1 m, flach genug zum Waten | `world_stream_plan.gd:31-35`, `:135-139`; `regional_waystation.gd:348-380` |
| Dorfbrunnen | bei (−7; 6); Bewohner holen dort Wasser; Krug-Choreografie von I‑01 | `world/regional_village.gd:75-79`; `world/village/village_smart_objects.gd:9-21`; `world/village/i01_props.gd` |
| Flüsse, Seen | keine Geometrie; „river_bridge“, „southern_ford“, „Flussstadt“ nur geplante Punkte | `world_stream_plan.gd` |

### 3.3 Wald und Pflanzen **[vorhanden]**

| Was | Stand | Fundstelle |
|---|---|---|
| Bewuchsfläche | x −300 bis 220, z −230 bis 190 um das Dorf | `vegetation/vegetation_ecology.gd:42` |
| Wald | Eichen-Hainbuchen-Wald westlich des Bachs, x −300 bis etwa −52 (unregelmäßiger Rand), z −215 bis 175; Unterholz; Hügel | `vegetation_ecology.gd:149-151`, `:469-506`, `:507-527`, `:541-548` |
| Darstellung | 32-m-Zellen, MultiMesh; Belege 2 326 bzw. 2 372 Bäume, 786 Kartenblöcke | `vegetation/vegetation_field.gd:69`; `docs/44_integration/evidence/evolution_recovery_20261201/first-42/vegetation_safe.log:3` |
| Kollision | 3,2 m hohe Kästen nur für Kronenbäume; Sträucher ohne; 38 ältere Dorfbäume mit Kästen; Weiden am Weidenhof mit Stammzylindern | `vegetation_field.gd:111-126`; `vegetation_ecology.gd:324-327`, `:527`; `game_world.gd:910-927`; `regional_waystation.gd:139-186` |
| Weiter draußen | ab etwa 300 m keine Bäume mehr: die nachgeladenen Sektoren haben nur Boden, Weg und Steinbruch | `world/regional_terrain.gd:202-248` |

### 3.4 Zeit und Wetter **[vorhanden]**

| Was | Stand | Fundstelle |
|---|---|---|
| Weltuhr | bewegt sich nur durch gebuchte Anlässe (Schlaf, Nacht, Reise, Warten, Handel 30 min, Sprung, Jahreszeit); **im Kindheitskapitel addiert Echtzeit nichts** | `domain/world_clock.gd:14-27`, `:45`, `:131-138`, `:185-220`; `domain/world_model.gd:538-549` |
| Älterer Dorfmodus | ein Wirtschaftstag = 120 s Echtzeit = ein Kalendertag | `domain/village_economy.gd:7-14` |
| 24 Spielminuten je reale Minute | nur Vorschlag in einem Dokument, **nicht umgesetzt** | `docs/44_integration/CAMPAIGN_DIRECTION_WATER_AND_LIFE_20261127.md:19` |
| Tag und Nacht | Licht folgt der Uhr in 5-Minuten-Schritten | `game_world.gd:2472-2494` |
| Wetter | fest je 6-Stunden-Block: klar, bedeckt, Regen, Nebel, Sturm, nach Jahreszeit, 30-min-Übergänge; Nieselregen-Shader | `domain/local_weather.gd:6-13`, `:30-49`; `world/village/village_scenery.gd:71`, `:133` |
| Jahreszeiten | Schneegrenze, Bewuchs, Dorffarben aus dem Kalender | `world/land/land_surface.gd:10-11`; `vegetation_field.gd:26-32`; `game_world.gd:2497-2508` |

### 3.5 Körperwerte und Bewegung des Spielers **[vorhanden]**

| Was | Stand | Fundstelle |
|---|---|---|
| Anzeige | „LEBENSKRAFT“ und Ausdauer; erscheint nur bei Lebenskraft < 100, Ausdauer < 99 oder Gefahr | `ui/roman_hud/vitals.gd:1-62`; `ui/game_ui.gd:751`, `:759`, `:826-829`; `ui/roman_hud/hud_director.gd:96` |
| Lebenskraft | `player.health` 0–100; Schaden, bei 0 bleibt der Spieler stehen; Heilung bei Aurelia (+25 für 1 Getreide) oder Essen in der Stadt; **keine Erholung mit der Zeit** | `domain/world_model.gd:113`, `:1169-1170`; `game_world.gd:300-308`, `:1513-1517`; `story/village_life.gd:286-298`; `city_trade.gd:143-164` |
| Ausdauer | nur im Kampf: `village.unarmed.stamina`, Techniken 7–23, Deckung 10, Ausweichen 16, Erholung 12/s; Überfall mit eigener `raid.stamina` | `domain/combat_actions.gd:14-15`, `:30-59`, `:119-124`, `:174-175`, `:218-219`; `village_life.gd:69`, `:248-270` |
| **Laufen** | **kostet keine Ausdauer** (die Bewegung des Spielers berührt sie nicht) | `game_world.gd:1569-1650` |
| Geschwindigkeiten | Gehen 1,45 m/s, Laufen Kind 3,8, Erwachsener 4,6 (Umschalten mit Umschalttaste oder Tempoknopf); Ausweichen 3,4; **kein Sprint** im Spiel (5,4 nur im Prüfaufbau `character_core.gd`) | `game_world.gd:75-80`, `:641-642`, `:1609-1615`, `:1640-1643`; `character_core/character_core.gd:14-20` |
| Hunger, Durst des Spielers | **nicht vorhanden** | – |
| Hunger der Bewohner | 0–3; je Wirtschaftstag 1 Getreide: Hunger −1 und Gesundheit +5 (Reserve) bzw. +1 (eingeteilt); ohne Getreide Hunger +1; arbeitsfähig nur bei Gesundheit > 30 und Hunger < 2 | `domain/village_economy.gd:55`, `:329-352`, `:470-478`, `:564`; `world_model.gd:1922-1928` |
| Gefährten auf Reisen | essen Rationen, trinken Wasser, sobald der Spieler mehr als 70 m von Valdora entfernt ist; Mangel senkt die Moral; Reisevorräte | `domain/travel_party.gd:350-385`; `domain/travel_provisions.gd:1-55` |
| Training | Lektionen bei Titus: Übungspfahl (0; −7), Bogenstand (6; −4,5); Können wächst mit den Ringen; gute Ergebnisse geben die nächste Waffe (Übungsbogen → Jagdbogen → Kriegsbogen); Übungsfeld (Klettern) und Fluss (Schwimmen) nicht gebaut; Lektionen der Gefährten heben deren „endurance“ = Tragkraft (Namensgleichheit beachten) | `domain/move_unlocks.gd:18-19`, `:26-30`, `:174-185`, `:266`, `:284-288`; `travel_party.gd:300-301`, `:337-348` |

### 3.6 Tiere, Jagd, Essen **[vorhanden]**

| Was | Stand | Fundstelle |
|---|---|---|
| Tiere | **keine** Tierskripte, kein Tierverhalten, keine Herden. Das Pferdeskelett wird nur genutzt als Karrenpferd am Weidenhof, als Reiter in der Talschlacht und für eine Reitprobe in der Stadtszene (Schritt 1,2, Galopp 3,4 m/s); kaufbare Pferde (Fara, Silex, Iuba), Stall gesperrt bis zum Stadtzugang | `regional_waystation.gd:15`, `:123-129`; `visuals/valley_rider.gd:5`; `world/city_riding_trial.gd:1-3`; `world/mount_controller.gd:14-20`; `city_trade_catalog.gd:28-36`, `:46-48` |
| Jäger | Varro heißt „Späher und Jäger“, aber es gibt keinen Jagd-Arbeitsplatz (nur Feld, Holzlager, Steinbruch, Handel, Wachposten) | `village_economy.gd:28`, `:42-48`; `village_life.gd:31` |
| Bogen | Waffendaten: Spannen 0,7 s, Halten bis 4,0 s für 3 Ausdauer/s, 24 Pfeile, Pfeil 50 m/s; Fernkampfcode vorhanden. Im Dorf wird der Bogenstand aber über eine Zielschwank-Regel gewertet, nicht über fliegende Pfeile; der Spieler kann in der Welt **noch nicht schießen** (Prüfer: mittlere Sicherheit, vor dem Bau bestätigen) | `assets/combat/weapons.json` (Eintrag `bow`); `domain/melee/melee_ranged.gd`; `domain/melee/melee_core.gd:867` ff.; `game_world.gd:89-94`, `:1108-1151` |
| Essen und Trinken | Stadtläden: Brot, Oliven, Käse, Feigen, Eintopf, „Trinkwasser“ (+22 Ausdauer), Tonbecher; „Verbrauchen“ nur im Stadtmarkt; Cassias „Proviant kaufen“ gibt 2 Getreide in den Dorfvorrat; Krug „Gefüllter Familienkrug“ in der Kindheit; **keine Koch- oder Trinkhandlung des Spielers**, Herde nur Requisiten | `city_trade_catalog.gd:10-16`, `:39-48`; `city_support_panel.gd:293`; `village_life.gd:40-41`, `:275-285`; `story/village_childhood.gd:57` |

### 3.7 Speichern, Karte **[vorhanden]**

| Was | Stand | Fundstelle |
|---|---|---|
| Spielstand | `user://imperathen_campaign.json` über `.tmp` mit `.bak`, Schema 6; **streng geprüft**: `player` darf nur `position`, `health`, `age`, `role` (und `start_funds`) enthalten → neue Körperwerte brauchen eine Schema-Erhöhung und einen Migrationsschritt | `main.gd:41`; `world_model.gd:41`, `:710-773`, `:1287`, `:1340`, `:1572` ff. |
| Kampf-Ausdauer im Spielstand | schon gespeichert in `village.unarmed` (feste Felder) | `combat_actions.gd:53` |
| Karte | Regionalkarte 90 m bis 32 km, Geländebild aus Höhen und Biomen; Gold = begehbar, grau gestrichelt = geplant; Ziele nur auf dem Fußweg, kein Teleport | `ui/regional_map.gd:2-4`, `:12`, `:89-102`, `:205-220`, `:255-266` |
| Kompass, Dorfkarte | Kompassband; Dorfnavigation; keine Minikarte | `ui/roman_hud/compass_ribbon.gd:1-6`; `ui/village_navigation.gd:1-2` |

### 3.8 Bereits gekaufte Bewegungen für Überlebenshandlungen **[vorhanden]**

In der Bewegungsbibliothek (`assets/meshy/motions/catalog.json`, 470 Clips, laufen auf jeder Meshy-Figur und über die
Brücke auch auf dem Jungen) liegen schon: `Stand and Drink` (342), `Sit and Drink` (343), `Catching Breath` (31),
`Sneaky Walk` (559), `Crouchlookaroundbow` (258), `Archery Shot` (224–227), `Walk Forward with Bow Aimed` (228),
`Male Bend Over Pick Up` (276), `Female Stand Pick Fruit Basket` (278), `Female Crouch Pick Fruit Basket Stand` (277),
`Kneel on One Knee and Stand` (365), `Swim Forward` (569), `Lean Forward Sprint` (509), `Climb Stairs` (441),
`Spear Walk` (560), Wurfbewegungen (239, 398, 421), `Carry Heavy Object Walk` (551), `Carry Water Bucket Walk` (552).
**Dafür ist kein neues Meshy-Guthaben nötig.** Nicht in der Bibliothek, aber in Meshys Liste: Vierbeiner (Abschnitt 6.1).
Ob ein Clip am Jungen gut aussieht, ist je Clip im Bild zu prüfen.

---

## 4. Landschaft außerhalb des Dorfs

### 4.1 Ziel [Heinz]

„Die Gegend aufregend machen“: Wer Valdora verlässt, soll ständig etwas sehen, hören oder entscheiden können –
ohne Markierungsflut und ohne leere Strecken.

### 4.2 Grundsätze [Vorschlag]

1. **Dichte statt Größe.** Lieber 2 × 2 km, die voll sind, als 32 × 32 km leer. Die Planungsfläche bleibt; ausgebaut
   wird Ring um Ring um Valdora. Richtwert: alle 150 bis 300 m Fußweg etwas Sehenswertes, eine Entdeckung oder eine
   Entscheidung.
2. **Sichtachsen führen.** Von jedem Ort sieht man den nächsten: Rauchsäule, einzelner großer Baum, Turm, Felsnase,
   Glitzern des Bachs. Der Spieler soll Richtungen aus dem Bild wählen, nicht aus der Karte.
3. **Natürliche Grenzen.** Kein unsichtbarer Wall ohne Grund: Fluss, Steilhang, Sumpf, dichter Dornwald. Wo eine
   Grenze unvermeidbar ist, steht etwas im Bild, das sie erklärt.
4. **Wege folgen dem Gelände** (Höhenlinien, Furten, Pässe), Trampelpfade entstehen, wo Menschen und Tiere wirklich
   gehen (Wildwechsel zum Wasser).
5. **Ein Weltzustand.** Jeder Ort, jedes Tier, jede Spur existiert im gespeicherten Weltzustand, auch wenn niemand
   hinsieht (D‑021). Nichts wird beim Umdrehen neu erzeugt, um eine Fläche aufzufüllen (Grundsatz aus
   `OPEN_WORLD_REFERENCE_AND_MAP_20261127.md`, „don’t clone random people to refill a road“ – gilt für Tiere genauso).
6. **Zeit und Wetter verändern den Ort.** Morgennebel am Bach, Mittagshitze auf dem Feld, Dämmerung am Waldrand
   (Wild tritt aus), Nacht im Wald (gefährlich), Regen (Spuren deutlicher, Bäche lauter).
7. **Historisch plausibel**, aber Valdora bleibt fiktiv: Landschaft am Rand der Ebene nördlich von Aquileia, 58 v. Chr.;
   keine Bauten späterer Epochen.

### 4.3 Orte, die Astra bauen kann [Vorschlag]

| Ort | Was dort passiert | Verbindung |
|---|---|---|
| **Bach mit Furt** | Trinken, Trinkschlauch füllen, Wild trinkt in der Dämmerung, Spuren im Uferschlamm, Kinder spielen | den vorhandenen Dorfbach (3.2) über das Niedermoor hinaus als Bachlauf ins Gelände führen; Lektion „Schwimmen im Fluss“ (Ort fehlt) |
| **Quelle am Weidenhof** | vorhanden (3.2): Trinken, Rast, Händler | erster Ort mit Wasser am bestehenden Fußweg |
| **Quelle im Wald** mit kleinem Quellheiligtum | sicheres, klares Wasser; ruhiger Ort; Opfergaben | Orientierungspunkt, später Nebenquest |
| **Waldrand mit Feldern** | Hasen und Rehe am Abend, Spuren, Fraßschäden an der Saat | Nebenquest „Spuren am Waldrand“ (Varro, `docs/17_village_life/PLAYER_VISION.md:59`) |
| **Lichtung** | Rehe äsen, im Herbst Brunft, Sonnenflecken | Jagdgebiet |
| **Hochwald** | dunkel, still, alte Bäume, Totholz, Pilze | Gefühl von Tiefe, Wolfsgebiet nachts |
| **Aussichtsfelsen** | Blick auf Valdora, die Ebene, die Straße nach Aquileia | Orientierung, Belohnung für den Aufstieg (Ausdauer) |
| **Köhlerplatz / Holzfäller** | Rauch, Arbeit, Gespräch | Wirtschaft (Waldbestand ist endlich, `PLAYER_VISION.md:101`, `:163`) |
| **Hirtenunterstand** | Hirte mit Hund, Gespräch, Warnung vor Wölfen | Information, Nebenquest |
| **Verlassene Hütte** | Feuerstelle, Spuren | späterer Bezug zu den Reitern von I‑10 (keine Vorwegnahme der Story) |
| **Steinbruch, Weidenhof** | bestehende Orte | als Ziele der ersten Wege |
| **Wolfsbau / Höhle** | Gefahr, Mut | nur bei Nacht oder in Begleitung |

Welche Orte zuerst gebaut werden, entscheidet Astra nach dem Bestand in Abschnitt 3; Vorschlag für den ersten Ring:
Bach mit Furt, Waldrand, Lichtung, Aussichtsfelsen. Ausgangspunkt ist der vorhandene Wald westlich des Bachs; heute
enden Bäume nach etwa 300 m, und der einzige begehbare Weg führt nach Osten zum Steinbruch (3.1, 3.3). Der Wald muss
also über die Bewuchsfläche hinaus in die nachgeladenen Sektoren wachsen – mit Kollision dort, wo der Spieler geht.

### 4.4 Ereignisse, die die Gegend lebendig machen [Vorschlag]

Nur aus echtem Weltzustand, mit Folgen, nicht als Zufallsrequisite:

- Wild zieht abends zum Wasser und morgens zurück in den Wald (Tageslauf der Tierbestände).
- Ein Fuchs hat nachts Hühner im Dorf gerissen; am Morgen Spuren, Ärger beim Nachbarn.
- Wolfsgeheul in der Nacht; im Winter kommen Wölfe näher ans Dorf.
- Gewitter: Bach schwillt an, Furt unpassierbar, Unterstand gesucht.
- Händlerkarren, Reisende, Hirten auf den Wegen (aus gespeicherten Identitäten, wie im Abschnitt „Ambient road
  simulation“ von `OPEN_WORLD_REFERENCE_AND_MAP_20261127.md` vorgesehen).
- Holzfäller fällt einen Baum (sichtbarer Abbau des Waldbestands).

### 4.5 Astras Stärke: räumliche Prüfung [Vorschlag]

Jeder neue Ort wird räumlich geprüft, nicht nach Augenmaß: Höhe jedes Objekts auf dem echten Gelände, keine
Durchdringung mit Bäumen, Felsen oder Gebäuden, begehbarer Weg vom Dorf (Navigationsnetz), Kamera nie im Gelände,
in Bäumen oder in Köpfen, Sichtachse zum nächsten Ziel per Strahltest, Wasseroberfläche und Ufer ohne Lücke. Jede Prüfung als Test, der
im echten `Main` läuft.

---

## 5. Wald

**[Heinz]** „auch schon mit im Wald“.

**Ziel [Vorschlag]:** Der Wald ist ein eigener Raum, kein Baumstreifen. Merkmale:

1. **Schichten:** Kronendach, junge Bäume, Unterholz (Haselnuss, Brombeere, Farn), Bodenschicht (Laub, Moos, Totholz,
   Pilze). Dichte wechselt: lichter Laubwald, dichtes Dickicht, Lichtungen.
2. **Licht und Ton:** gedämpftes Licht, Lichtflecken, Nebel in Senken; eigene Klangkulisse (Vögel tags, Käuzchen
   nachts, knackende Äste, Wind in den Kronen). **[vorhanden]** In `assets/audio/sfx` liegen selbst erzeugte Geräusche
   (`tools/audio/synth_sfx.py`, Manifest `sfx_manifest.json`): Bogen spannen und lösen, Pfeilflug und -einschlag,
   Armbrust, Schritte auf Erde, Gras, Kies, Stein und Holz, Treffer, Hiebe. Es fehlen Naturklänge (Wald, Wasser,
   Wind, Vögel) und Tierlaute: selbst erzeugen oder aus freien Quellen (CC0) mit Herkunft im Manifest.
3. **Untergrund zählt:** Laub raschelt (Tiere hören es), Moos ist leise, Weg ist schnell, Dickicht ist langsam.
4. **Ressourcen:** Holz (Wirtschaft), Beeren, Pilze, Kräuter (Aurelias Heilkunde, `PLAYER_VISION.md:61`), Nüsse.
5. **Orientierung:** Bachläufe und Hänge als Leitlinien; wer sich verirrt, findet über Wasser oder Höhe zurück.
6. **Gefahr wächst mit Tiefe und Dunkelheit:** Wölfe, Stürze, Verirren.
7. **Leistung auf dem Fold7:** dichte Vegetation ist teuer. Bestehende Tafeln/Impostoren und Detailstufen nutzen,
   Dichte am Gerät messen (Bildrate protokollieren), nicht schätzen.

---

## 6. Tiere

**[Heinz]** „die Tiere“.

### 6.1 Welche Tiere – und was Meshy dafür hat

Meshys Bewegungsliste (805 Einträge, gesichert als `originals/hero2/anim_library.json` in der privaten Sicherung,
Feld `rig_type`) enthält **127 Vierbeiner-Bewegungen** **[vorhanden, nur als Liste – noch nichts bestellt]**. Laut
Meshy-Dokumentation (gelesen 03.12.2026, noch nicht selbst ausprobiert) riggt Meshy Vierbeiner mit
`"animation_type":"quadruped"` zum gleichen Preis wie Menschen, und jeder Vierbeiner-Clip passt auf jedes
Vierbeiner-Skelett (Details: Übergabe 3.4 C8).

| Tier | Meshy-Clips (Aktions-IDs) | Passt nach Valdora 58 v. Chr. | Rolle [Vorschlag] |
|---|---|---|---|
| Hirsch / Reh | `Deer` 4 (1091–1094: Idle01, Idle02, Run, Walk) | ja | Hauptjagdwild, scheu, Rudel |
| Kitz / junges Reh | `Fawn` 9 (1109–1117: u. a. Sniff with Head Down, Jump, Walk01/02) | ja | Rudel; auch als Bewegungsquelle für Rehe (äsen, springen) |
| Hase | `Rabbit` 10 (1220–1229: Jump, Run, Alert Idle, Alert Look Around, Lie Down, Sniff, Death) | ja | erstes Jagdwild des Kindes, Schlinge |
| Fuchs | `Fox` 6 (1146–1151: Idle, Stretch, Run, Sit, Walk, Sniff) | ja | Dämmerung/Nacht, Hühnerdieb |
| Wolf | `Wolf` 16 (1249–1264: Alert, Death, Howl, Run, Jump, Walk …) | ja | Gefahr nachts, Rudel |
| Pferd | `Horse` 26 (1152–1179: Gangarten, Schwimmen, Wenden) | ja | Reisen, später Reiten; das vorhandene Pferd (Karrenpferd, Reiter, Reitprobe, 3.6) zuerst prüfen, Meshy nur für Fehlendes |
| Rind | `Cow` 7 (1062–1068) | ja | Weide, Dorfleben |
| Hund | `Dog` 10 (1095–1108: u. a. Eat, Run, Wag Tail) | ja | Hirtenhund, Hof |
| Katze | `Cat` 7 (1055–1061) | fraglich (historisch nicht geprüft) | nicht vor Prüfung |
| Leopard, Meeresschildkröte | 29, 3 | nein | nicht verwenden |
| **Wildschwein, Bär, Luchs, Dachs, Schaf, Ziege, Vögel, Fische** | **keine Clips** | ja | **[Lücke]** – nicht mit Clips anderer Tiere „hinbiegen“, ohne dass Heinz das Bild abgenommen hat |

### 6.2 Verhalten [Vorschlag]

Jedes Tier hat einen **Bestand im Weltzustand** (Art, Anzahl, Revier, Alter, Gesundheit), einen **Tageslauf** und
**Sinne**:

| Sinn | Regel |
|---|---|
| Sehen | Bewegung fällt mehr auf als Stillstand; Hocke halbiert die Sichtweite des Tiers auf den Spieler |
| Hören | Sprint, Laub, Äste, Rufen erhöhen die Hörweite; Moos, Gehen, Hocke senken sie |
| Wittern | Wind trägt den Geruch; wer mit dem Wind anschleicht, wird früher bemerkt (Windrichtung aus dem Wetter) |

| Tier | Gruppe | Aktiv | Fluchtdistanz (Start) | Besonderes |
|---|---|---|---|---|
| Reh | 2–6 | Dämmerung, Nacht | 40 m Sicht, 60 m Geräusch | sichert, schreckt, flieht in Sprüngen; zieht zum Wasser |
| Hase | einzeln | Dämmerung | 15 m | duckt sich, flieht im Haken |
| Fuchs | einzeln | Nacht | 25 m | meidet Menschen, schleicht ins Dorf |
| Wolf | 3–6 | Nacht | – | meidet tags Menschen; nähert sich nachts, bei Verletzung oder getragener Beute; heult |

Zustände je Tier: ruhen, äsen/fressen, ziehen, sichern, fliehen, (Wolf: anschleichen, angreifen, abdrehen), verletzt,
tot. Jeder Zustand mit passendem Meshy-Clip; Übergänge ohne Sprung.

**Bestände leben:** Jagd senkt den Bestand, Nachwuchs im Frühjahr hebt ihn, Winter senkt ihn. Wird ein Revier
leergejagt, bleibt es eine Zeit leer – das ist Absicht.

### 6.3 Technische Abnahme für Tiere [Vorschlag]

- Füße auf dem echten Gelände: Sohlenmessung an echten Dreiecken wie bei Menschen (Werkzeug `scan_meshy_soles.py`
  muss für Vierbeiner erweitert werden – vier Füße, andere Gelenknamen).
- Keine Durchdringung mit Bäumen, Felsen, Wasseroberfläche (außer schwimmen).
- Laufgeschwindigkeit passt zur Schrittlänge des Clips (kein Gleiten) – derselbe Maßstab wie beim Fußrutschen von
  Marcus (`companion_turn_motion_test`).
- Höchstzahl sichtbar animierter Tiere je Bild am Fold7 messen; Fernbestände nur als Zahl im Weltzustand.

---

## 7. Jagd

**[Heinz]** „Man muss auch jagen gehen, wenn man Hunger hat.“

### 7.1 Ablauf [Vorschlag]

1. **Spuren finden:** Trittsiegel, Losung, Fraßspuren, Wildwechsel. Frische (Stunden) ist sichtbar. Spuren entstehen,
   wo Tiere des Weltzustands tatsächlich gegangen sind.
2. **Anschleichen:** Hocke, langsamer Gang, Untergrund wählen, Wind beachten. Clips: `Sneaky Walk` (559) und
   `Crouchlookaroundbow` (258) liegen bereits in der Bewegungsbibliothek.
3. **Schuss:** Jagdbogen. Haltezeit begrenzt (heute in den Lektionen: Bogen 6,0 → 4,5 → 3,2 s,
   `VALDORA_BEWEGUNG_AUSBILDUNG_20261203.md`); Treffer entscheidet das Weltmodell, nicht die Animation. Trefferzonen:
   Hals/Herz-Lunge (sofort), Bauch/Lauf (verwundet). Clips: `Archery Shot` 224–227, `Walk Forward with Bow Aimed` 228
   in der Bibliothek. Heute kann der Spieler in der Welt noch nicht schießen (3.6): Der Schuss mit fliegendem Pfeil
   wird aus den vorhandenen Bogendaten und dem Fernkampfcode gebaut, nicht neu erfunden.
4. **Nachsuche:** Ein verwundetes Tier flieht und hinterlässt eine Blutspur. Nachsuchen ist Pflicht (Titus lehrt
   das; wer verwundetes Wild liegen lässt, verliert Ansehen). Kein langes Leiden im Bild.
5. **Bergen:** Hase in der Hand an den Läufen, Reh über der Schulter oder gezogen (Bibliotheksclip
   `carry_heavy_object_walk` für den Oberkörper prüfen). Hände am Tier ≤ 2 cm – Sperrkriterium wie überall.
6. **Verwerten:** zu Hause oder am Feuer: Fleisch, Fell, Sehnen. Zerlegen wird **nicht** gezeigt (Abblende,
   Ergebnis im Inventar). Kein Blutbad, keine Zerstückelung.
7. **Kochen:** Feuer machen, braten. Rohes Fleisch macht satt, aber mit Risiko (siehe 8.4).
8. **Verkaufen oder tauschen:** Fell und Fleisch bei Cassia oder Händlern – über den einen gemeinsamen Vorrat der
   Wirtschaft (`data.resources`, `docs/17_village_life/ECONOMY.md`), keine zweite Geldbörse.

### 7.2 Weitere Jagdwege [Vorschlag]

- **Schlinge / Falle** für Hasen: aufstellen, später kontrollieren; ideal für das Kind.
- **Speer** (Bibliothek: `Spear Walk`, Wurfclips 239, 398, 421) – erst als Jugendlicher/Erwachsener.
- **Schleuder** – historisch passend für Hirtenkinder; braucht Modell und Wurfclip.
- **Fischen** – keine Meshy-Clips für Angeln; später.

### 7.3 Kind und Erwachsener [Vorschlag, Entscheidung von Heinz]

Der Spieler ist anfangs zwölf. Vorschlag: Als Kind Hasen (Schlinge, Bogen) und Beeren/Pilze; Rehe nur in Begleitung
(Silvanus, Titus) als geführte Jagd; Wölfe sind Gefahr, vor der man flieht oder Hilfe holt – **kein Kampf des Kindes
gegen Wölfe im Bild**, und das Kind wird nie verletzt gezeigt. Großwild und Verteidigung gegen Wölfe ab der Jugend.

---

## 8. Hunger, Durst, Leben

**[Heinz]** „Durst, was trinken gehen, wenn man durstig ist, man verliert Leben, wenn man nichts trinkt oder isst,
bei Trinken schneller als wie bei Essen.“

### 8.1 Die drei Werte

| Wert | Bereich | Sinkt durch | Steigt durch |
|---|---|---|---|
| **Durst** (Wasserleiste) | 100 = gut getrunken … 0 = verdurstend | Zeit, Laufen, Hitze | Trinken |
| **Hunger** (Nahrungsleiste) | 100 = satt … 0 = verhungernd | Zeit, Laufen, Kälte | Essen |
| **Lebenskraft** (vorhanden als Anzeige „LEBENSKRAFT“) | 100 … 0 | Verletzung, Durst 0, Hunger 0 | Ruhe, Schlaf, Essen, Heilung – nur wenn Hunger und Durst nicht leer sind |

### 8.2 Startwerte [Vorschlag – alle in einer Balance-Datei, von Heinz abzunehmen]

**Zeitbasis – erst klären:** Heute addiert Echtzeit im Kindheitskapitel nichts zur Weltuhr; sie springt nur bei
Schlaf, Reise, Warten, Handel (3.4). Zwei Wege:
(a) die Hypothese aus `CAMPAIGN_DIRECTION_WATER_AND_LIFE_20261127.md` für die freie Welt umsetzen, **24 Spielminuten je
reale Minute** (1 Spieltag = 1 reale Stunde), oder
(b) Hunger und Durst an **echte Spielsekunden außerhalb von Filmen und Gesprächen** koppeln und Zeitsprünge der Uhr
(Schlaf, Reise, Warten) zusätzlich mit ihrer Spielzeit anrechnen.
Vorschlag: (b) zuerst – es berührt die Kalenderlogik der Kindheit nicht. Die Spalte „Echtzeit“ unten gilt für beide
Wege; die Spalte „Spielzeit“ gilt für Zeitsprünge und für (a).

| Regel | Spielzeit | Echtzeit bei 24× |
|---|---|---|
| Durst 100 → 0 bei ruhiger Tätigkeit | 10 Spielstunden | 25 min |
| Hunger 100 → 0 bei ruhiger Tätigkeit | 30 Spielstunden | 75 min |
| Lebenskraft 100 → 0 bei **Durst 0** | 3 Spielstunden | 7,5 min |
| Lebenskraft 100 → 0 bei **Hunger 0** | 12 Spielstunden | 30 min |
| beides 0 | Verluste addieren sich | – |

Damit gilt Heinz’ Regel zweimal: Die Wasserleiste leert sich **dreimal so schnell** wie die Nahrungsleiste, und
leerer Durst kostet **viermal so schnell** Leben wie leerer Hunger.

Verbrauchsfaktoren: Laufen ×2 (Durst) bzw. ×1,5 (Hunger), Sprint ×3 / ×2, Mittagshitze ×1,5 (Durst), Kälte/Nacht ×1,3
(Hunger), Schlaf ×0,3 / ×0,5.

| Handlung | Wirkung |
|---|---|
| Schluck am Bach, an der Quelle, am Brunnen (2–3 s) | Durst +35 |
| Trinkschlauch (3 Schlucke, am Wasser füllen) | je Schluck +30 |
| Becher Wasser zu Hause / Krug | +40 |
| Brot, Brei | Hunger +25 |
| gebratenes Wild | Hunger +45 |
| rohes Fleisch | Hunger +15, Risiko „Bauchweh“ (Ausdauer halbiert für 2 Spielstunden) |
| Beeren, Nüsse, Pilze (essbare) | +5 je Handvoll; giftige Pilze Risiko |
| Mahlzeit bei der Familie | Hunger +60, Durst +30 |

### 8.3 Was der Spieler merkt [Vorschlag]

- Unter 50 %: Leiste erscheint (sonst ausgeblendet – wie die bestehende Anzeige, die Werte nur zeigt, wenn sie zählen).
- Unter 25 %: Der Junge sagt es („Ich hab Durst.“ / „Mir knurrt der Magen.“ – neue Zeilen über die lokale
  Stimmenkette), Bild leicht entsättigt, höchste Ausdauer sinkt, Lebenskraft heilt nicht mehr.
- Unter 10 %: langsamer Gang, schwankende Kamera dezent (abschaltbar).
- Bei 0: Lebenskraft sinkt nach 8.2. Hinweis, wo das nächste bekannte Wasser liegt (nur wenn der Spieler es kennt).

### 8.4 Bei Lebenskraft 0 [Entscheidung von Heinz, Vorschlag]

- **Kind:** kein Tod durch Hunger oder Durst. Der Junge bricht zusammen, wird gefunden und nach Hause gebracht,
  erwacht später (Zeit vergeht, Familie besorgt, Getragenes kann fehlen). Folge statt Spielende.
- **Erwachsener:** nach der bestehenden Vorgabe in `CAMPAIGN_DIRECTION_WATER_AND_LIFE_20261127.md`: keine automatische
  Wiederbelebung bei tatsächlich tödlichem Zustand; ein verwundeter Erwachsener kann in geeigneter Unterkunft erwachen.
  Ob Verdursten tödlich ist oder zur Ohnmacht führt, entscheidet Heinz.

### 8.5 Wann die Werte laufen [Vorschlag]

- In Filmen, Gesprächen und den geführten Missionsteilen I‑01 bis I‑03 **angehalten** – sie dürfen die ersten drei
  Missionen nicht stören.
- Eingeführt wird das System, wenn das Dorf frei begehbar ist (nach I‑03): Julia gibt dem Jungen den ersten
  Trinkschlauch und sagt, wo der Bach ist. I‑01 („Die drei Becher“: Wasser holen, Frühstück) hat Trinken und Essen
  schon als Handlung eingeführt – darauf aufbauen, nicht wiederholen.

---

## 9. Ausdauer und Training

**[Heinz]** „Ausdauer, beim Laufen muss trainiert werden.“

### 9.1 Regeln [Vorschlag]

Heute gibt es Gehen (1,45 m/s) und Laufen (Kind 3,8, Erwachsener 4,6 m/s), beides ohne Ausdauerkosten, und keinen
Sprint (3.5). Vorschlag:

| Gangart | Ausdauer | Startwert Kind |
|---|---|---|
| Gehen, Schleichen | kostet nichts, Ausdauer erholt sich langsam | – |
| Laufen (vorhandene Gangart, Dauerlauf) | kostet wenig | 60 s am Stück |
| Sprint (neue dritte Gangart, etwa ein Viertel schneller als Laufen; Clip `Lean Forward Sprint` 509 vorhanden) | kostet viel | 10 s am Stück |
| Klettern, Schwimmen, Tragen schwerer Last | kostet zusätzlich | – |
| Stehen, Sitzen | erholt schnell | voll in 15 s |

- **Erschöpft (0):** Sprint und Laufen gesperrt, bis 30 % erholt; der Junge bleibt stehen und verschnauft – Clip
  `Catching Breath` (31) liegt bereits in der Bewegungsbibliothek. Atmen hörbar.
- **Hunger oder Durst unter 25 %** senken die höchste Ausdauer um ein Drittel und halbieren die Erholung.
- **Bergauf** kostet ×1,5, **bergab** ×0,8.

### 9.2 Training [Vorschlag]

- Ausdauer hat eine **Stufe** (1–20). Sie steigt nur durch **tatsächlich gelaufene Strecke unter Belastung** im
  echten Spiel: Strecke zählt voll, während die Ausdauer unter 50 % liegt („an der Grenze“), bergauf und mit Last
  zählt sie 1,5-fach. Richtwert: Stufe 2 nach 1 km unter Belastung, danach jede Stufe etwas mehr.
- Jede Stufe hebt Dauerlauf, Sprintdauer und Erholung. Stufe 20 (Erwachsener): etwa 6 min Dauerlauf, 40 s Sprint.
  Das Kind erreicht höchstens Stufe 10; die Stufen darüber öffnen sich mit dem Alter.
- Wer lange nicht trainiert, verliert langsam wieder (optional, Entscheidung von Heinz).
- **Training im Spiel**, nicht im Menü: Botengänge laufen, Wettlauf mit Marcus zum Bach (Nebenaufgabe),
  Lauftraining bei Titus auf dem Übungsfeld (Ort heute nicht gebaut), Aufstieg zum Aussichtsfelsen.
- Fortschritt sichtbar: Der Junge läuft denselben Hang, an dem er anfangs stehen bleiben musste, später ohne Pause –
  das ist die Belohnung. Eine kleine Meldung „Ausdauer gestiegen“ genügt.
- Der Wert wird gespeichert und geladen; eine Prüfung belegt, dass er nur durch echte Bewegung im `Main` steigt.

---

## 10. Weitere Überlebenshandlungen [Vorschlag]

- **Feuer machen** (Feuerstein, trockenes Holz; Regen erschwert) – zum Braten, Wärmen, gegen Wölfe.
- **Schlafen** draußen (Unterstand, Feuer) oder zu Hause; Schlaf stellt Lebenskraft her, kostet Zeit.
- **Sammeln:** Beeren, Nüsse, Pilze, Kräuter (Clips `Female Stand Pick Fruit Basket` 278, `Male Bend Over Pick Up` 276,
  `Female Crouch Pick Fruit Basket Stand` 277 in der Bibliothek).
- **Wetter:** Regen füllt Pfützen (nicht trinkbar ohne Risiko), Kälte erhöht Hunger, Hitze Durst.
- **Wasser tragen:** Trinkschlauch, Krug (I‑01-Objekt), Eimer.

---

## 11. Was dafür gebaut werden muss – Bauplan [Vorschlag]

### 11.1 Grundsätze

- **Ein Zustand:** Hunger, Durst, Lebenskraft, Ausdauer und Ausdauerstufe gehören in den gespeicherten Spielerzustand
  des einen Weltmodells, nicht in die Oberfläche. Die Anzeige liest nur. Der Spielstand prüft die Schlüssel von
  `player` streng (3.7): neue Werte brauchen eine Schema-Erhöhung mit Migrationsschritt, alte Spielstände müssen
  weiter laden.
- **Eine Ausdauer:** Bewegung und Kampf nutzen denselben Wert. Heute liegt die Kampf-Ausdauer in `village.unarmed`
  und der Überfall hat eine eigene; vor dem Bau festlegen, wo der eine Wert wohnt, und die anderen daraus lesen.
  Die „endurance“ der Gefährten ist Tragkraft, nicht Ausdauer – Begriffe nicht vermischen.
- **Eine Uhr:** Alle Raten laufen über die bestehende Weltuhr; Filme und Gespräche halten sie an.
- **Eine Balance-Datei** für alle Zahlen aus 8.2 und 9.
- **Tiere im Weltzustand:** Bestand je Gebiet; Nähe materialisiert sichtbare Tiere, Entfernung macht sie wieder zur
  Zahl – ohne Verdoppeln oder Verschwinden (D‑021).
- **Bestehendes erweitern, nicht ersetzen:** Lebenskraft- und Ausdaueranzeige, Kampf-Ausdauer, Lektionen und
  Freischaltungen, Wirtschaft, Weltuhr, Wetter, Gelände, Vegetation (Datei:Zeile in Abschnitt 3).

### 11.2 Reihenfolge

| Stufe | Inhalt | Fertig, wenn |
|---|---|---|
| **A – Körperwerte** | Hunger, Durst, Lebenskraftverlust, Trinken am Brunnen, Essen; Anzeige; Speichern/Laden | Test belegt Raten, „Durst schneller als Hunger“, Verlust nur bei 0, Pause in Filmen, Speicher-Rundlauf; Trinkclip mit Hand am Gefäß ≤ 2 cm |
| **B – Ausdauer und Training** | Sprint/Lauf-Kosten, Erschöpfung, Verschnaufen, Stufen | Test im echten `Main`: Stufe steigt nur durch gelaufene Strecke unter Belastung; Fold7-Gefühl von Heinz abgenommen |
| **C – erster Ring Landschaft** | Bach mit Furt, Waldrand, Lichtung, Aussichtsfelsen; Wege vom Dorf | begehbar ohne unsichtbare Wände, Kamera nie im Gelände oder Kopf, Bildrate am Fold7 gemessen, Echtbilder von Heinz durchgesehen |
| **D – erstes Tier (Probe)** | ein Vierbeiner von Meshy (Vorschlag: Reh oder Hase) bis ins Spiel | Skelett und 2–4 Clips im Spiel, Füße auf dem Gelände, kein Gleiten, flieht nach Regel 6.2 |
| **E – Jagd** | Spuren, Anschleichen, Bogen gegen Tier, Nachsuche, Bergen, Verwerten, Kochen | Treffer vom Weltmodell, Hände am Bogen und am Tier ≤ 2 cm, Bestand sinkt im Weltzustand |
| **F – mehr Tiere und Ereignisse** | Rehe, Hasen, Füchse, Wölfe; Tageslauf, Nacht, Wetter | Bestände leben über Tage, nichts wird beim Umdrehen neu erzeugt |
| **G – zweiter Ring** | Quelle, Hochwald, Köhler, Hirte, Hütte | wie C |

### 11.3 Meshy-Guthaben für Tiere (Schätzung nach den Bestellnachweisen) [Vorschlag]

Je Tier: Vorschau 20 + Verfeinerung 10 + Skelett 5 + 3 je Clip (bis 10 Clips je Auftrag).

| Tier | Clips | Guthaben |
|---|---|---|
| Reh (Deer + passende Fawn-Clips) | 8 | 59 |
| Hase | 8 | 59 |
| Fuchs | 6 | 53 |
| Wolf | 10 | 65 |
| **Summe vier Arten** | | **≈ 236** (Kontostand 272; zusätzliche Vorschauen, wenn eine misslingt – bei Bewohnern war jede dritte brauchbar) |

Nach Heinz’ Regel: sparen; mit **einem** Probetier anfangen (Vorschau prüfen, dann Skelett, dann 2 Clips: ≈ 41),
Heinz vorher sagen, wofür und wie viel. Die Spielerhandlungen (Trinken, Verschnaufen, Schleichen, Bogen, Aufheben,
Knien, Schwimmen, Sprint) brauchen **kein** neues Guthaben – die Clips sind bereits gekauft und in der Bibliothek.
Laut Meshy-Dokumentation endet API v1 am 15.03.2027 – Bestellwege vorher prüfen.

### 11.4 Modelle und Geräusche

- Jagdbogen, Sehne, Pfeile, Köcher: Auftrag liegt vor (`PRIORITY_ASSET_PROMPTS.md` Abschnitt 07); ein Bogen ist von
  der starren Ausrüstungsfreigabe noch nicht zertifiziert (ebenda).
- Trinkschlauch, Fleisch, Fell, Feuerstelle, Schlinge, Beeren, Pilze: neue Gegenstände, mit Tontextur bzw. Material,
  Griffpunkt und Kollision.
- Geräusche: Bach, Wald tags/nachts, Tiere (Rufe, Flucht), Trinken, Schritte auf Laub und Moos. Bogen, Pfeil und
  Schritte auf Erde, Gras, Kies, Stein, Holz sind schon da (Abschnitt 5). Nur eigene Synthese oder freie Quellen
  (CC0) mit Herkunft im Manifest.

---

## 12. Abnahme [Vorschlag]

Für jedes Teilsystem gilt die Unterscheidung implementiert / getestet / integriert / auf dem Fold7 bestätigt.

1. **Automatische Tests im echten `Main`:** Raten und Grenzen aus 8.2/9; „Durst schneller als Hunger“; kein
   Lebensverlust über 0; Pause in Filmen; Speicher-Rundlauf aller Werte; Tierbestand bleibt über Tage konsistent;
   Treffer nur durch das Weltmodell; Ausdauerstufe nur durch echte Bewegung.
2. **Räumliche Prüfungen:** Füße von Mensch und Tier auf echten Dreiecken, keine Durchdringung, Hände ≤ 2 cm am
   Gefäß, am Bogen, am Tier; Kamera ≥ 0,35 m von Köpfen; Wege ohne unsichtbare Wände.
3. **Echtbilder** von Bach, Waldrand, Lichtung, Aussicht, Trinken, Schleichen, Schuss, Bergen – von Heinz durchgesehen.
4. **Laientest am Fold7:** Eine Person ohne Vorwissen verlässt das Dorf, merkt den Durst, findet ohne Hilfe Wasser und
   trinkt; sie sieht ein Tier und versteht, dass sie sich anschleichen muss. Bildrate und Wärme protokolliert.

---

## 13. Offene Entscheidungen für Heinz

| Frage | Vorschlag |
|---|---|
| Startwerte für Hunger, Durst, Lebenskraftverlust, Ausdauer (8.2, 9) | wie vorgeschlagen, nach erstem Spielen am Fold7 nachstellen |
| Zeitbasis für Hunger und Durst (8.2) | zuerst an echte Spielsekunden koppeln, Zeitsprünge anrechnen; die 24×-Uhr der freien Welt später gesondert entscheiden |
| Folge von Lebenskraft 0 beim Kind / beim Erwachsenen | Kind: Ohnmacht und Heimkehr; Erwachsener: nach Heinz’ Entscheidung |
| Was darf das Kind jagen | Hasen, Schlinge, Sammeln; Rehe nur in Begleitung; kein Kampf gegen Wölfe |
| Training verfällt ohne Übung | nein (einfacher), später zuschaltbar |
| Reihenfolge zu I‑01 bis I‑03 | I‑01 bis I‑03 bleiben zuerst; Stufe A und B dürfen parallel entstehen, wenn sie die Missionen nicht berühren |
| Meshy-Guthaben für das erste Probetier (≈ 41) | ja, mit Ansage |
| Tiere ohne Meshy-Clips (Wildschwein, Bär, Schaf, Vögel, Fische) | vorerst weglassen; Lösung nur mit Freigabe |
