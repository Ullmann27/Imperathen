# Storygestik und unterschiedliche Werkreaktionen

## Übergabe und Bewegungsquellen vom 2. Dezember

Das Drive-Original `IMPERATHEN_Codex_Uebergabe.zip` ist 9.504.877 Byte groß. SHA-256 `89bfc1801100dbd9583b4999700c0bf9a66330930e3cc3845ddbf1c672778136`. Die Prüfsummen beider Archive stimmen. Blender öffnet die Quelle mit 18 benannten Aktionen. Godot 4.7.2 importiert das GLB mit 65 Knochen. Bei der Abtastung bewegen sich je nach Entwurf 17 bis 41 Knochen.

| Eingangsdatei | SHA-256 |
| --- | --- |
| `IMPERATHEN_Motion_18.glb` | `4ebeb193f4ef97ccaef88e3f3765a656e4a0e2eda6f14ecc7f19e8ef43e145f0` |
| `IMPERATHEN_Motion_Source.blend` | `66975126af5bba6e38a1ba6827fabbfade6150a89b1a7abf292b54aa8cc93dea` |

Die Grundbewegungen stammen aus der [Universal Animation Library von Quaternius](https://quaternius.com/packs/universalanimationlibrary.html). Die mitgelieferte [CC0-Lizenz](../19_motion_combat/quaternius_ual/License.txt) stimmt bytegenau mit der Lizenz im Projekt überein. Das Skript `tools/characters/extract_motion18.py` reproduziert die 131.245 Byte der sieben ausgewählten Rotationsprofile. Es prüft die Quellprüfsumme. Körpergröße, Basisgang, Position und Bodenkontakt kommen vom Zielrig und seiner Steuerung.

Der CSV-Katalog nennt 74 unterschiedliche Rokoko-Suchpräfixe aus Welle 3 und 4. Die Storydatei beschreibt weitere zwölf Abläufe. Der Eintrag zur Familienübergabe und die Gruppe `INNEN` geben die Prüfsituationen für den echten Hauskrug und die Sitzmöbel vor. Die verwendeten Kontaktbewegungen werden im Spiel auf Hände, Gefäß und Sitzhöhe abgestimmt. Das Paket enthält für diese Übergänge keinen fertigen GLB-Clip. Im vorliegenden Auftrag wurde keine Rokoko-FBX-Datei importiert.

## Aktueller Darstellerstand

Heinz hat alle generischen Erwachsenen als Darsteller abgelehnt. Sextus und Vibius haben eigene, ihrer Identität zugeordnete Originalmodelle. Beide sind über „Figuren“ erreichbar. Die übrigen Orts- und Dialogrollen sind in der Entwicklungsfassung zurückgestellt, solange ihre Modelle fehlen. Die normalen Missionseinstiege prüfen die Besetzung vor dem Lesen oder Ersetzen eines vorhandenen Spielstands.

Caesars echte Meshy-Quelldatei ließ sich aus der privaten Drive-Sicherung wiederherstellen und mit der vom Eigentümer zugeordneten Quellprüfsumme verifizieren. Sie umfasst 97.248.940 Byte und 2.245.620 Dreiecke mit drei eingebetteten Bildern. Die lokale Blender-Nahansicht zeigt die ausgearbeitete Kinnlinie im Original. In der älteren 30.000-Dreieck-Fassung brechen Kinnkontur und Haaransatz sichtbar auf. Beide Modelle haben null Skins und null Animationsclips. Die Quelldatei steht für die Charakterentwicklung bereit. Die Spielkamera zeigt während der beiden historischen Stimmen Lager oder Feldzeichen. Das Menü kann die Originalstimmen separat abspielen. Diese Ansicht schreibt keinen Spielstand. Die untexturierte Alternativfassung ist ebenfalls statisch.

Die folgenden Valdora-Messungen stammen aus der vorausgegangenen Funktionsprüfung. Sie dokumentieren die erhaltene Missions-, Bewegungs- und Kontaktlogik. Eine neue Sichtprüfung der Familienszenen erfordert eigene, geeignete Darsteller für Julia und Silvanus. Die archivierten Kandidaten beider Eltern enthalten vier Detailstufen und zeigen im Gesicht und an der Kleidung die beanstandete Ausführung. Sie bleiben gesperrt.

## Vorherige Funktionsprüfung im Elternhaus

Bei der Antwortauswahl schaute Julia durch die Wand am Spieler vorbei. Der alte Regisseur gab die Familienaufstellung bei Einstellungswechseln frei. Die Familie hält ihre Position jetzt über die Schnitte. Julia dreht sich im stillen Eröffnungsbild in 0,9 Sekunden vom Tisch zum tatsächlichen Sohn. Beim ersten Wort betrug die Blickabweichung 0,27° am Bett und 0,14° auf der anderen Tischseite. Bis dahin hatte sie sich um 56,3° bzw. 19,7° gedreht. Die Kamera blickt quer über den Tisch, damit Silvanus die Drehung nicht verdeckt.

Die Familienkrug-Übergabe in I‑01 hält Silvanus an, bis seine Hand am Krug ist. Im Buchungstakt betrug der Abstand Haut–Keramik 2,50 mm beim Jungen und 0 mm beim Vater. Der Durchlauf über Brunnen, Tisch und Vater bis VID‑C bestand 45/45, der ausführliche Ablauf 289/289 Prüfungen. Die frühere Übergabe an Cassia in I‑03 und das Hinsetzen auf dem dreibeinigen Hocker behalten ihre eigenen Anker und Regeln. Die Sitzprüfung des Jungen maß im unteren Prozent der ausgewerteten Körper-/Stoffpunkte 6,5 mm Eindringen in die Sitzfläche.

## Valdora im selben Wetter

Nerva und Octavia arbeiten bei Regen weiter, wenn ihre originalen überdachten Orte vorhanden sind und die gewöhnliche Bewohnerentscheidung „Arbeit“ auswählt. Ihre vorhandenen Routen führen zur Fabrica oder Taberna. Am Ort wenden sie sich dem tatsächlichen Amboss- bzw. Tresenanker zu und spielen die bestehende Arbeitsbewegung. Die offen stehende Flavia legt weiter eine Regenpause ein. Lucius versieht weiter Wachdienst. Der native Test prüft die tatsächliche Dachkollision und bewegte Handknochen. Simulationsuhr, Inventarregeln, Ortswechsel, Routenautorität und Spielstandsformat bleiben unverändert.

Die vorhandenen einfach gemessenen Korridore vom Arbeitsplatz zur Marktseite sind mit 57,80 m bei Nerva und 39,85 m bei Octavia unterschiedlich lang. Die Regenprobe misst Arbeitsbewegung und Standort, nicht eine neue Routenvermessung. Der sichtbare Alltagsgruß richtet den Blick auf die tatsächlich anwesende Spielerfigur und endet bei Sichtverlust oder Abbruch. Die native Probe verwendet dafür die echte Flavia und eine physisch eingefügte Testwand. Abstandswunsch und produktive Dialoge bleiben getrennte Zustände.

Der separate ältere `npc_behavior_world_test` hat auf demselben lokalen Assetstand fünf unveränderte Fehler in Anhalte-, Arbeitsankunfts- und Ausweichdistanzen. Die fünf identischen Meldungen wurden auf der Kontrollfassung `b3eff718` ohne Storyänderungen reproduziert. Die gezielte neue native Wetter-/Grußprobe besteht unabhängig davon.

Gaius geht für die Töpferei zwischen 09:00 und 10:00 zur nördlichen Quergasse. Sabina arbeitet dann am Tuchstand und nimmt erst von 14:00 bis 15:00 ihren Weg zu Tullias Arbeitsstand am Ostweg. Der native Routenversuch mit unverändertem älteren Speicherstand misst morgens Gaius bei 12,27 m, Sabina am eigenen Stand und nach dem Zeitwechsel Gaius bis auf 1,4 cm zurück am Töpferhof sowie Sabina bei 11,71 m auf dem Ostweg. Die alten Erkundungs-/Arbeitswege, die Vorräte und die Datei bleiben unverändert.

## Caesar und Brutus auf ihren eigenen Profilen

Die eigene Gangstudie für Caesar ist in den Bewegungsdaten erhalten. Ihr früherer Galerieeinsatz auf einem Offiziersmodell wurde entfernt.

Brutus erhält für die bestehende ID `hist:brutus` die Profile `Brutus_RestrainedWalk` und `Brutus_Guilt`. Der native Test liest Gang und Reaktion auf einem technischen Prüfskelett und verwirft die Zuordnung an fremde Figuren. Das dokumentierte Brutus-Atelier enthält eine statische Studie ohne Armatur. In der Kampagne sind I‑01 bis I‑14 ausführbar. „Brutus’ Frage“ gehört zum späteren Eintrag III‑18 in Rom, 44 v. Chr. Für einen sichtbaren Auftritt fehlen das skinnierte Brutus-Modell und die ausführbare Szene.


## Zwei zusätzliche Einwohner

Zwei vorhandene, zuvor namenlose Haushaltsrollen sind nun tatsächlich im Dorf zu sehen. Terentia ist Gaius’ Frau und arbeitet am Töpferhof. Sie nimmt von 10:00 bis 11:00 den Hofweg nach Norden. Licinia ist Minas Mutter und Weberin am südlichen Haus. Sie nimmt von 15:00 bis 16:00 ihren Weg auf die Südstraße. Das sind neue, offen ausgewiesene Spielfiktionsnamen für bereits beschriebene Haushaltsrollen, keine Umschreibung vorhandener Figuren. Beide nutzen die vorhandene zivile Modellfamilie und unterschiedliche stabile Identitäten. Die neuen Wege sind 7,50 m bzw. 16,00 m lang. Im nativen Versuch geht Terentia morgens 7,50 m und kehrt bis 15:30 genau an den Hof zurück. Licinia arbeitet morgens am Haus und geht am Nachmittag innerhalb des Messfensters 8,92 m.

Die Ambientliste wächst von 26 auf 28 Körper. Zusammen mit den 15 unveränderten Dorf-/Erzählfiguren sind es jetzt 43 Körper im Dorf und mit dem separat geführten Gefährten 44 Entscheidungsdaten. Bestehende Namen, Einträge, Plätze und Beziehungen wurden nicht umnummeriert. Beim Lesen eines älteren vollständigen 42er-Datensatzes wird dieser erst gegen seinen exakten damaligen Vertrag geprüft. Der Loader ergänzt ausschließlich die zwei neuen Mitglieder. Es werden weder Erinnerungen rückdatiert noch lückenhafte oder teilweise ergänzte Speicherstände akzeptiert. Eine verifizierte ältere Datei wurde dabei nicht neu geschrieben.

## Vorausschauendes Bremsen am Werkplatz

Im eingefrorenen APK-Quellstand `b3eff718` bremsten Octavia und Nerva erst zu spät für den Wechsel von Arbeitsankunft zu Ruhe. Der vollständige Originaltest maß nach dem ersten Schritt in die unveränderte 14-cm-Ankunftshülle 3,60 cm Nachlauf bei Octavia und 6,20 cm bei Nerva. Dadurch blockierte die kanonische Android-Kette in Pflichtschritt 14. Es wurde kein Test-APK erzeugt.

Im Story-Zweig beginnt das Bremsfenster nur auf der finalen direkten Annäherung an die zwei physischen Arbeitsstationen früher. Die Steuerung reduziert das Tempo bereits unterwegs, ohne einen bewegten Körper am Ziel hart anzuhalten. Der vollständige Originaltest besteht jetzt mit 2.498 von 2.498 Prüfungen, bei gleicher Strecke von 78,83 m und gleichem Spitzentempo von 1,474 m/s. Der native Nahbereichstest bleibt bei 10 und 60 Hz unter der unveränderten 1-cm-Grenze. Er beobachtet echte skinnierte Sohlen, nicht nur den Kapselursprung. Bei 60 Hz misst er 0,55 cm Nachlauf bei Octavia und 0,57 cm bei Nerva. Marcellus behält in der separaten Probe beim freiwilligen Halt außerhalb des Zielbereichs exakt 4,0001 cm Nachlauf. Die fünf älteren Befunde der generischen Bevölkerungsprobe sind weiterhin dieselben. Die neuen Alt-/Neusave- sowie Gaius-/Sabina-Routenprüfungen bleiben grün. Dieser Befund ist eine Quellkorrektur, keine Freigabe eines neu gebauten APK.
