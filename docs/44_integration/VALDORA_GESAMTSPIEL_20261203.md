# Valdora-Gesamtspiel: Kampagnenstand, Besetzung, Werkzeuge – 03.12.2026

Fortschreibung von [VALDORA_CHARACTER_ACCEPTANCE_20261203.md](VALDORA_CHARACTER_ACCEPTANCE_20261203.md). Wo sich beide
widersprechen (Elternmodelle, Kampagnensperre), gilt dieses Dokument.

**Keine Freigabe, keine APK.** Nichts wurde von Hand gespielt, nichts lief im Emulator oder auf dem Fold7, keine
Pflichtprüfung lief in GitHub oder GitLab. Alles Folgende ist lokal unter Linux geprüft (Godot 4.7.2).

## Zweig und Stände

| | |
|---|---|
| Zweig | `qa/imperathen-valdora-playable-kuwojo` (PR #260, Entwurf) → `integration/valdora-zero-20261202` |
| Ausgangsstand des Auftrags | `3a82e84d` |
| `beb70307` | Julia, Silvanus, Aurelia, Decimus, Cassia als Besetzung; I-02, I-03, I-05-Rast, I-06 geöffnet |
| `53bb3a99` | Krugübergabe: kleinere Figur beugt sich aus der Hüfte entgegen |
| `1a767f77` | Krug wird am Griffpunkt der gelenkigen Hand gemessen |
| `2b56f516` | Leerlauf-Gesten (Nase, Unterarm, Nacken, Knie) |
| `7749731a` | Kopf des zivilen Jungen sitzt im Modell gerade |
| `9bb75cfa` | Kampagne I-00 bis Ende I-09; Wachmann Severus; geschlossene Detailstufen; gemessene Schrittlängen |

Kein Push auf `main`, kein Merge, kein Force-Push.

## Kapitelübersicht

„Belegt durch" nennt die Prüfung, die den Abschnitt über das echte `Main` fährt (Kommandos, Filmwahl, Speichern und
Fortsetzen sind echte Spielbefehle; Wege sind Testplatzierung, keine gelaufene Strecke).

| Kapitel | Einstieg | Ziel | Besetzung (alle mit eigenem Modell) | Ende | Speichern/Laden | Belegt durch |
|---|---|---|---|---|---|---|
| I-00 Vorspann | Neues Spiel | Ankunft in Valdora | keine Figuren im Bild | Familienhaus, Bett | – | `opening_story_test` 70, `i00_stage_test` 57 |
| I-01 Die drei Becher | Aufwachen im Familienhaus | Mutter, Wasser am Brunnen, Vater | Spieler, Julia, Silvanus | Tisch gedeckt | ja, im Durchlauf | `i01_flow_test` 289, `i01_playthrough_test` 45, `i01_water_interaction_test` 51 |
| I-02 Der falsche Korb | nach dem Frühstück | Korb prüfen und richtigstellen | Julia, Aurelia | Korb bei Aurelia | über den Gesamtdurchlauf | `i02_props_test` 96, `i02_world_props_test` 78, Gesamtdurchlauf |
| I-03 Marcus kennt eine Abkürzung | Dorfgasse | Haushaltsmünze → Einkauf bei Cassia → nach Hause | Marcus, Cassia, Julia | Paket bei Julia | über den Gesamtdurchlauf | `i03_flow_test`, `i03_slice_test` 323 |
| I-04 Der Freund meines Vaters | nach dem Markt | Reisig holen, Erlaubnis, Probe beim Schmied | Silvanus, Sextus | Lehre vereinbart | über den Gesamtdurchlauf | `i04_flow_test` 44, `i04_slice_test` 271 |
| I-05 Sieh hin, bevor du Kraft brauchst | Nacht zu Hause | Blasebalg, Amboss, Abschrecken | Julia, Silvanus, Sextus | geprüftes Scharnier in der Hand | ja | `campaign_forge_continuity_test` 147 |
| I-06 Ein Preis ist eine Zusage | Schmiede | Scharnier zu Cassia, Preis aushandeln, Lehrzusage | Cassia, Sextus | Denare 2 → 4 | über den Gesamtdurchlauf | `campaign_watch_continuity_test` |
| I-07 Der kranke Wachmann | Bericht bei Julia | Runde mit Decimus, Arznei von Aurelia, Leihausrüstung, Tag am Tor, Nachricht an Cassia | Julia, Silvanus, Aurelia, Decimus, Cassia, Severus | Ausrüstung zurück, Denare 4 → 6 | **ja, mit dem Arzneipaket in der Hand: Speichern, Menü, Fortsetzen, gleiche Etappe, gleiches Paket, gleiche Welt** | `campaign_watch_continuity_test` |
| I-08 Hufspuren im Regen | nach der Torwache | Spuren ansehen, Decimus berichten | Decimus | Bericht protokolliert | – | `campaign_watch_continuity_test` |
| I-09 Der letzte gewöhnliche Abend | zu Hause | Abend mit Julia, schlafen | Julia, Silvanus | Nacht beendet | – | `campaign_watch_continuity_test` |
| I-10 Die Nacht der Reiter | – | – | **fehlt:** Reiter, Pferde, Angreifer | **gehalten** (`Main` zeigt den gespeicherten Lebensstand statt der Szene) | – | Durchlauf endet hier: `stage=i10_choice screen=saved_life` |
| I-11 bis I-14 | – | – | hängen an I-10 | nicht erreichbar | – | – |

`campaign_watch_continuity_test` (235 von 235): ein einziger Lauf des echten `Main` vom Vorspann über 28 Etappen bis zur
letzten gewöhnlichen Nacht, gleiche Welt-ID, Alter 12, gültiger Spielstand am Ende. Mit echtem Bildschirm speichert die
Prüfung zu jeder Etappe ein Bild.

Der Durchlauf bis zum vorgesehenen Ende der Kindheit (I-14) ist damit **nicht** gegeben. Das Spiel ist nicht vollständig.

## Besetzung

Jede erwachsene Figur, die spricht oder im Bild steht, braucht ein eigenes Modell auf allen vier Detailstufen
(`adult_cast.gd`); sonst hält `Main` die Szene. Ersatzkörper gibt es nicht.

| Figur | Modell | Herkunft | Größe | Schritt Gehen / Laufen | Offene Kanten je Stufe 0–3 |
|---|---|---|---|---|---|
| Spieler (zivil) | `hero_meshy_italia_civil_0…3` | Original des Auftraggebers; getrennt vom Arena-Marcus | – | eigene Messung | – |
| Marcus (Junge) | `marcus_quality_0…3` | vorhandenes Original | – | – | – |
| Julia | `story_julia` | Meshy-Export, SHA-256 `c9b8706d…` | 1,63 m | 1,418 / 2,981 m | 176 / 174 / 172 / 172 |
| Silvanus | `story_silvanus` | Meshy-Export, SHA-256 `d5210b5c…` | 1,76 m | 1,356 / 2,843 m | 121 / 118 / 117 / 117 |
| Aurelia | `story_aurelia` | Meshy-Export, SHA-256 `1ddc262a…` | 1,58 m | 1,348 / 2,831 m | 174 / 171 / 169 / 169 |
| Decimus | `story_decimus` | Meshy-Export, SHA-256 `ffbe3ee0…` | 1,80 m | 1,530 / 3,245 m | 120 / 120 / 119 / 119 |
| Cassia | `story_cassia` | **am 03.12.2026 neu erzeugt** (erste Fassung wegen Bartschatten verworfen), SHA-256 `fa0f5010…` | 1,70 m | 1,474 / 3,080 m | 0 / 0 / 0 / 0 |
| Severus | `story_severus` | **am 03.12.2026 neu erzeugt**, SHA-256 `97f0fecb…` | 1,74 m | 1,351 / 2,812 m | 0 / 0 / 0 / 0 |
| Sextus, Vibius | `unit_legacy_blacksmith`, `unit_legacy_tunic_villager` | vorhandene Modelle | – | – | – |

**Cassia und Severus hat der Auftraggeber noch nicht gesehen.** Sie sind keine freigegebenen Originale, sondern Vorschläge;
bei Ablehnung sperrt das Entfernen der vier Dateien die betroffenen Kapitel wieder von selbst.

Die verbleibenden offenen Kanten bei Julia, Silvanus, Aurelia und Decimus sind echte Ränder der gelieferten Modelle
(Säume, Ärmelöffnungen); der Bau bricht ab, wenn eine Stufe mehr offene Kanten hat als das verschweißte Original zuzüglich
einer kleinen Toleranz. Vor der Korrektur hatten die Stufen 1–3 aller Figuren aufgerissene Flächen, weil Meshy jede
Texturinsel mit eigenem Rand liefert (59 560 bis 74 708 offene Kanten im Lieferzustand).

Ohne Modell und deshalb nicht im Bild: Aelia, Fabius, Varro, Brutus, der erwachsene Marcus, die 28 benannten
Dorfbewohner und sämtliche Stadtrollen. **Valdora ist dadurch außerhalb der Kampagnenfiguren menschenleer.**

Die Originaldateien, Rigs und Clips liegen nur im privaten Arbeitsverzeichnis und sind in `.gitignore` ausgeschlossen.

## Bewegung und Lebendigkeit

| Punkt | Stand |
|---|---|
| Kopf des Jungen | sitzt gerade; vorher war er in der Ruhepose seitlich gedreht und geneigt (`straighten_youth_head.py`, in Stand, Reden, Gehen angesehen) |
| Leerlauf | nach 3,5 s Stillstand, dann alle 4,5–8 s: Nase reiben, Unterarm kratzen, Nacken reiben, Knie anheben und kratzen. Der erste Schritt beendet die Geste in höchstens 0,25 s; Gehen ist danach gelenkgenau wie ohne Geste (`idle_fidgets_test` 28/28) |
| Umherschauen | bleibt bei den vorhandenen Kopfblicken (`head_gaze.gd`); die Gestenschicht lenkt den Blick nicht |
| Stand der Meshy-Figuren | ruhiger aufrechter Stand statt geduckter Bereitschaftshaltung |
| Schrittlänge | je Figur am Boden gemessen und für die Gehgeschwindigkeit verwendet |
| Blinzeln, Mundbewegung beim Reden | **offen.** Weder der Junge noch die Meshy-Figuren haben Lider- oder Kieferformen; ohne neue Gesichtsgeometrie nicht machbar |
| Griff am Brunnen | **Sperrkriterium rot:** `i01_well_grip_test` 62/65, Haut bis 19 mm in den echten Dreiecken der Griffe. Die 2-mm-Prüfung ist unverändert |
| Sitzen am Frühstückstisch | Clips für Julia und Silvanus sind gebaut (`sit`, `drink`, `stand_up`), im Spiel noch nicht angeschlossen |
| Sprint, Treppen, Kampfübergänge | nicht bearbeitet |
| Fernste Detailstufe der Meshy-Figuren | Gesichter bei 256 px Textur verwaschen; Umschaltabstände nicht geprüft |

## Werkzeuge

| Werkzeug | Eingabe | Ausgabe | Ziel | Prüfergebnis |
|---|---|---|---|---|
| Meshy (API, vorhandenes Guthaben) | Textbeschreibung (Cassia, Severus); vorhandene Aufgaben (Julia, Silvanus, Aurelia, Decimus) | GLB-Original, Rig mit Fingern, Clips Gehen/Laufen (im Rig enthalten), Stehen, Reden, Umsehen; Eltern zusätzlich Sitzen, Trinken, Aufstehen | `story_*` | SHA-256 je Original im Bauwerkzeug festgeschrieben; Rig darf die Oberfläche nicht verändern (Dreieckszahl ±0,5 %, Proportionen ±1 %) |
| Blender 4.3.2 | Original, Rig, Clips | vier Detailstufen je Figur (32 000 / 12 000 / 4 000 / 1 400 Dreiecke) | `prototype/assets/meshy/characters/` (nicht im Repo) | Verschweißen vor dem Ausdünnen, Prüfung offener Kanten je Stufe |
| Godot 4.7.2 | Projekt | Headless-Prüfungen; Standbilder im echten Renderer unter Xvfb | – | siehe Prüfstand |
| Google Drive | Suche nach Bewegungsdateien | gefunden: Quaternius-Geh-/Laufpaket und Motion-18-Galerie – beide sind bereits im Projekt verarbeitet (`fit_quaternius_gaits.py`, `extract_motion18.py`); der Ordner für Rokoko-Exporte ist leer | – | nichts Neues zu übernehmen; Freigaben unverändert |
| Rokoko, KinemIQ, Runway, Higgsfield, Figma, articy, ElevenLabs | – | – | – | nicht verwendet: kein Export vorhanden bzw. kein Bedarf in diesem Abschnitt |

Meshy-Guthaben: 304 zu Beginn, 86 am Ende dieses Abschnitts. Keine Käufe, keine Abos.

## Prüfstand (lokal, Linux)

**Automatisiert, grün:** `campaign_watch_continuity` 235, `i01_flow` 289, `i01_playthrough` 45, `i03_flow`, `i04_flow` 44,
`opening_story` 70, `i00_stage` 57, `i01_slice` 107, `i03_slice` 323, `i04_slice` 271, `meshy_owner_story` 207,
`village_childhood` 632, `childhood_integration` 103, `i01_family_eyeline`, `operation_prima_breakfast_acting` 29,
`figure_gallery` 59, `mission_cinematics`, `valdora_trade_routines`, `village_economy` 191, `i02_props` 96,
`i02_world_props` 78, `frontier_story` 308, `season_campaign` 199, `i01_water_interaction` 51, `idle_fidgets` 28,
`hand_pose_closure` 50, `evolution_locomotion` 49.

**Automatisiert, rot:**

| Prüfung | Stand | Einordnung |
|---|---|---|
| `i01_well_grip_test` | 62/65 | Sperrkriterium Greifen, bewusst nicht abgeschwächt |
| `companion_dialog_camera_test` | 138/140 | schlug schon vor den Gesten an (zwei Fokusprüfungen nach Menürückkehr) |
| `valdora_resident_gestures_test` | rot | verlangt Dorfbewohner ohne Modell (Flavia, Livia) als Sprecher |
| `resident_identity_test` | 1699/1710 | prüft die alte Bewohnerfamilie, deren Körper nicht mehr geladen werden; nicht gegen den Vorzustand gegengeprüft |
| `adult_cast_entry_test`, `adult_cast_inventory`, `campaign_market_visit` | rot | fehlende Bewohner- und Stadtmodelle |

`valdora_npc_gait_test` ist rot (7 Befunde): Die frei laufenden Dorfbewohner haben keinen Körper, deshalb sind keine
Sohlen zu messen; kein Befund betrifft den Wachmann. Die Sohlenschranke (`valdora_gait_contact_gate.py`, Junge und
Marcus, sieben Bremsphasen) ist nach dem Kopf-Umbau grün. Nicht gelaufen: `valdora_solid_world_test` (läuft länger als
das lokale Zeitlimit).

**Sichtprüfung unter Linux** (echter Renderer, Software-Rasterung): Junge in Stand, Reden, Gehen und den vier Gesten; alle
sechs Meshy-Figuren auf Stufe 0 und 2; neun Bilder aus I-01. Eine Bildfolge über alle Etappen entsteht aus
`campaign_watch_continuity_test -- --capture-dir=…`.

**Emulator:** nicht ausgeführt. **Fold7:** nicht ausgeführt.

## Blocker

1. **I-10 und alles danach:** Reiter, Pferde und Angreifer haben keine freigegebenen Modelle.
2. **Leeres Dorf:** 28 Bewohner und alle Stadtrollen ohne Modell; Markt, Schmiede und Taberna sind nur mit den
   Kampagnenfiguren besetzt.
3. **Greifen am Brunnen** bleibt rot.
4. **Gesichter:** kein Blinzeln, keine Mundbewegung.
5. **APK:** nicht gebaut. Die Auslieferungssperre (`tools/imperathen_delivery_quality.py`) verlangt den Nachweis
   `native_loaded_world_v1`, den es nicht gibt; zusätzlich sind die Punkte 1–4 offen.
6. **CI:** GitHub Actions startet keinen Job (Kontosperre wegen Abrechnung); GitLab ist von hier nicht erreichbar.
7. **Tiere, Wald, weitere Dörfer, römische Stadt, Wetter, Ton:** nicht begonnen.

## Nächster konkreter Schritt

Cassia und Severus ansehen und freigeben oder ablehnen. Danach: Modelle für Reiter und Pferd (I-10) und ein erster
Satz von vier bis sechs Dorfbewohnern, damit Markt und Gassen belebt sind.
