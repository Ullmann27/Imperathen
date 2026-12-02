# IMPERATHEN · Figurenstandard und Abnahme vor der APK

Gilt für jede sichtbare Spielfigur, Soldaten, Kinder, Familien, NPCs, Gegner und
Begegnungen, einschließlich Cutscenes, Menüs mit 3D-Figur, Nahaufnahmen,
Level-of-detail-Wechseln, bei fehlenden Dateien und auf Android.

## Minimales Sichtniveau: der bestätigte Meshy-Kettenhemdsoldat

Die von Heinz bestätigte Nahansicht ist die Untergrenze der Ausarbeitung,
keine Norm für alle Körper und kein Nachweis einer Spielfreigabe. Referenz:
Meshy-Generierung, in Blender gerendert, tatsächlicher LOD0
`08c2a0c4da2d5e07442290f29a2153057cf45edc61fc462faf63085ac8ad8543`.
Diese Referenz darf verbessert, aber nicht durch eine sichtbar einfachere
Gestaltung ersetzt werden. Bestätigte Assets werden nicht durch ungeprüfte
Wiederholungsimporte ersetzt. Julia und Silvanus bleiben die zwei bestätigten
neuen Meshy-Identitäten; ausgeschlossene alte Körper sind auch als Fallback
verboten.

- **Anatomie und Silhouette:** natürliche Kopf-, Rumpf-, Schulter-, Hand- und
  Fußproportionen, erkennbare Ellbogen, Knie und Gelenkachsen. Haltung und
  Beweglichkeit passen zur Person. Kinder sind altersgerecht gebaut und keine
  verkleinerten Erwachsenenkörper. Keine übergroßen Köpfe, gleichförmigen
  Zylinderhände oder blockhaften Gelenke.
- **Gesicht und Haare:** unterscheidbare Gesichtsformen, Nasen, Kiefer, Augen,
  Haut und Haaransätze mit lesbarem Profil. Keine Klongesichter unter anderer
  Farbe; Haare und gegebenenfalls Bärte haben erkennbare Kontur und glaubwürdige
  Lichtreaktion. Augen und Mund dürfen beim Reden, Blickwechsel, Lachen und
  anderen tatsächlich eingesetzten Ausdrücken nicht auseinanderdriften.
- **Körpervielfalt:** Figuren einzeln gestalten. Silhouetten, Größen, Körperbau,
  Alter, Haltung, Haare und Gesicht variieren bei Männern, Frauen und Kindern.
  Kein Standardkopf oder Standardkörper durch mehrere Hauptrollen hindurch.
- **Kleidung und Material:** Stoff, Leder und Metall unterscheiden sich sichtbar.
  Falten, Nähte, Verschleiß und Haut bleiben in der Nahaufnahme nachvollziehbar.
  Kleidung sitzt am Körper, verformt sich bei Posen plausibel und springt nicht
  durch Körperteile. Kein glänzendes Plastik oder Brettspiel-/Spielzeug-Look.
- **Distanz und Kontext:** Nahaufnahme vorn/dreiviertel/Profil, Ganzkörper im
  Spiellicht, Bewegungsbelege und Distanzstufen auf dem exakten Kandidaten
  prüfen. LOD darf technische Details reduzieren, aber Form, Identität und
  gleichförmige Übergänge nicht verlieren. Einzelne neutrale Renderbilder
  genügen nicht.
- **Ablehnung:** Bereits ausgeschlossene Formen, generische Ersatzmodelle,
  abgestufte Duplikate von Figuren und ungeprüfte Varianten dürfen nicht
  instanziiert werden. Asset-Prüfsummen und Rollen müssen mit der
  Kandidatenliste und der dokumentierten Sichtabnahme übereinstimmen.
  Bildqualität nicht auf einen automatisch berechneten Score reduzieren.

## Verbindliche Prüffälle (Engine, echte Assets)

Die Messwerte sind konservative Starttoleranzen für Tests, keine automatische
Zusage visueller Qualität. Engere fallbezogene Werte bleiben möglich. Nicht
anwendbare Aktionen müssen im tatsächlich autorisierten Profil begründet
sein; eine vorhandene Spielaktion darf deshalb nicht aus der Matrix fallen.

| Prüfung | Mindestnachweis |
| --- | --- |
| Gehen / Joggen / Laufen / Sprint | Jede tatsächlich verwendete Gangart, Antritt, Stopp, Richtungs- und Gangwechsel aus dem echten Controller. Pro Tempo 60 Hz auswerten. Kein sichtbares Gleiten: Standfuß höchstens 3,5 cm pro Bodenkontakt, keine relevante Durchdringung, Bewegung aus Clip und Spielgeschwindigkeit vergleichen. |
| Fiktive Kampfanimation | Jede tatsächlich erreichbare Aktion sowie Block, Ausweichen, Trefferreaktion und Übergang zurück in Kontrolle. Geprüfte Gegner, reale Bewegungsclips und physische Bewegungsgrenzen; kein fehlendes Rig, kein Teleportieren, kein Abbruch ohne Übergabe. |
| Gegenstände greifen | Hand-, Finger- und Daumen-Dreiecke während Annäherung, Halten und Loslassen einschließlich aller Zwischenräume gegen die wirkliche Objektgeometrie messen. Keine Überschneidung, keine Finger/Daumen im Becherinnenraum. Mindestens drei unterschiedliche äußere Fingerzonen und passende Handfläche, kein dekorativer Kontaktpunkt am Rand. Abstand für bündigen Kontakt höchstens 8 mm, mindestens zwölf aufeinanderfolgende geprüfte Haltebilder bei 60 Hz. Bei kleinteiliger Pinzette angepasste ausdrücklich autorisierte Kontaktzonen. |
| Feste Gegenstände | Alle festen Hindernisse aus der tatsächlichen Welt erfassen: Wände, geschlossene Türen, Möbel, Brunnen, Geländegrenzen sowie weitere feste Körper. Laufend, im Sprint und über Übergänge anstoßen; keine vollständige Querung oder ungelöste Überschneidung. Einen vorgesehenen offenen Durchgang separat nachweisen. |
| Häuser | Jedes Haus aus dem Weltinventar einzeln. Tür öffnen, Schwelle betreten, nutzbaren Innenraum, Rückweg und erneuten Eintritt prüfen. Keine Platzhalter-Fassade ohne Abnahme. Story-Schranken im erwarteten Spielstand prüfen, nicht still ausschließen. |
| Familien | Jede für Familieninteraktion vorgesehene Person mit exakter Rolle und Modell. Ansprechen, Antwort und Rückgabe der Kontrolle in den tatsächlich betroffenen Missionszuständen, ohne Freigabe mit Ersatzfiguren. |
| Cast / Darstellung | 1:1 Inventar der sichtbaren Instanzen und Auswertung aller LODs, fester reproduzierbarer Quellenbezug, zulässige Prüfsumme, Sichtabnahme des gleichen Standes. Alte Modelle, Duplikat-Identitäten, fehlende oder ungebundene Nachweise führen zu Fehlschlag. |

GitHub und GitLab müssen denselben Kandidaten mit genau denselben verpflichtenden
Regeln prüfen. Eine isolierte Werkstattprobe, ein fehlgeschlagener Test, ein
unbekannter, übersprungener oder nicht ausgeführter Fall und ein früherer
Kandidat sind keine Grundlage, eine APK als vollständig freigegeben zu melden.

Die gemeinsame Python-Sperre verlangt zusätzlich einen vollständigen, an
Git-Commit und Motion-Quellfingerabdruck gebundenen nativen Nachweis
(`artifacts/quality/world-release-quality.json`). Die Renderreferenz ist kein
Freigabeeintrag. Pfad `prototype/assets/meshy/cast_release_approvals.json`
enthält zunächst keine produktiv abgenommenen Figuren; nur tatsächliche
Szenen-/LOD-Abnahmen dürfen nachgetragen werden. Die Vollwelt-Datenerhebung
muss noch die vorhandenen, punktuellen nativen Tests auf alle Fälle ausweiten.
Bis dahin ist der Export auf diesem Prüfzweig absichtlich blockiert und weder
ein manuell gesetztes Häkchen noch ein Prototyp greift an der Sperre vorbei.
