# Wachzug – Epochenregression, 28.11.2026

Fehlernachweis: Actions-Lauf 46165478663, Job 141041963535. Der Import meldete 19 Familien, 49 GLBs, 265138964 Bytes. CharacterCore Phase 1 (178), Phase 2 (63), Meshy CharacterCore (1821) und drei wiederholte Ausrüstungsläufe (je 63) bestanden. Einziger ausgewiesener Fehler: CITY_WATCH_RESULT, 60 Checks, "Historically gated original mail soldier, not the later armour".

Die ursprüngliche Kindheits-Fixture beginnt 58 v. Chr. Die alte Erwachsenen-Fixture startet hingegen 100 n. Chr. (WorldClock LEGACY_ORIGIN_YEAR) und altert um 2195 Tage. Die Produktionswahl nutzt den bestehenden EraRegistry-Eintrag, der Segmentata erst ab 9 n. Chr. zulässt. Der neu eingeführte Test erwartete irrtümlich bei beiden Besuchen das Kettenhemd. Korrektur: explizite unabhängige Erwartung je Fixture, Prüfung der tatsächlichen Jahre und der Epochengrenze, Ausgabe von Jahr/Soll/Ist sowie zwingende Importprüfung im Wiederherstellungsworkflow. Die Laufzeitwahl, CharacterCore und physische Bewegungsprüfungen bleiben unverändert. Kein Asset wird entfernt und keine Qualitätsgrenze abgesenkt.

Die erneute vollständige CI und APK-Prüfung sind erforderlich, bevor eine neue APK als erfolgreich gebaut gilt.
