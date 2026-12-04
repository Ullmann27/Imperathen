# IMPERATHEN – Figuren- und Original-Archiv (öffentlich seit 04.12.2026)

Dieser Zweig (`figuren-archiv-20261204`) enthält den Inhalt des bisher privaten GitLab-Projekts
`Ullmann27/imperathen-figuren-privat` (Zweig `main`, Stand `d8a216d6`). Heinz hat am 04.12.2026 entschieden, ihn in
das öffentliche Projekt Imperathen zu übernehmen. Übernommen wurde nur der Dateistand, als neue Commits. Die private
Git-Historie wurde nicht übernommen.

Die zugehörigen Meshy-Gesamtsicherungen liegen in den Zweigen `meshy-sicherung-20261204/<gruppe>`. Sie tragen
dieselben Namen wie im privaten Projekt. Jede Gruppe enthält xz-Teile, ein `_MANIFEST.tsv` und ein `_TEILE.sha256`.

## Nicht übernommen

- `signing/`: Der QA-Signierschlüssel bleibt privat.
- `apk/*.apk`: Die drei lokal gebauten QA-Testkandidaten sind je 1 229 282 876 Bytes groß und bräuchten Git LFS.
  Wegen der LFS-Kontingente auf GitHub liegen sie vorerst nur im privaten Projekt. `apk/LIESMICH.md`, die
  Prüfberichte und `apk/SHA256SUMS` liegen hier.

## Geändert

- In 11 Meshy-Auftragsdateien (JSON) wurden die signierten Download-Parameter (`Expires`, `Signature`, `Key-Pair-Id`)
  aus den URLs entfernt. Sonst sind die Dateien unverändert. `UEBERNAHME_20261204.tsv` listet sie mit der Prüfsumme
  des privaten Originals und der Prüfsumme hier.
- `MANIFEST.sha256` gilt für diesen Zweig:
  - die Zeilen für `signing/` und die APK-Dateien sind entfernt;
  - die bereinigten Dateien stehen mit neuer Prüfsumme darin;
  - diese README fehlt darin.

  Prüfen: `sha256sum -c MANIFEST.sha256` im Wurzelverzeichnis eines Checkouts.

## Inhalt

- `runtime/`: alle Dateien, die das Spiel lädt, die aber im Spielzweig per `.gitignore` ausgeschlossen sind. Dazu
  gehören:
  - die Figuren `story_*`, der zivile Junge `hero_meshy_italia*` und Marcus;
  - Bewegungspakete, Ausrüstung, Requisiten und Reittiere;
  - Werkstätten (`architecture/workplaces/`), Gebäude und Vegetationstafeln;
  - alle zugehörigen `.import`-Dateien.

  Die Pfade entsprechen dem Repository.
- `originals/`: Meshy-Originale, Skelette, Clips und Bestellprotokolle mit Aufgaben-IDs. Aus ihnen bauen die Werkzeuge
  unter `tools/characters/` die Laufzeitdateien.
  - `cast2/`: Aurelia, Decimus, Cassia und Severus.
  - `clips2/<figur>/`: Zusatzclips von Aurelia, Cassia, Decimus, Julia, Marcus, Severus und Silvanus, jeweils auf
    dem eigenen Skelett.
  - `parents_rig/`: Julia und Silvanus.
  - `villagers/`: Dorfbewohner.
  - `titus/`.
  - `hero2/` und `herorig/`: der zivile Junge.
  - `marcus2/`.
  - `factory/`.
  - `motionlib/raw/`: die 470 Original-Downloads der ersten Meshy-Bewegungsbibliothek. Daraus baut
    `tools/characters/build_meshy_motion_library.py` die Pakete.
  - `face/`: Werkzeugmodell und Ausgangsdateien der Gesichtsformen. `face/youth/` ist der Kandidat für Blinzeln und
    Mund des Jungen. Er ist nicht eingebaut und wartet auf Heinz' Freigabe.
  - `intermediates_20261203/`: nur zur Nachvollziehbarkeit, nichts davon wird im Spiel verwendet.
- `evidence/`: Echtbild-Lauf I‑00 → Familienmorgen, 21 Bilder mit Bericht. Er zeigt zwei offene Fehler: der Krug
  schwebt beim Eingießen, und die Kamera steckt im Kopf von Silvanus.
- `reports/`: Bestandsaufnahmen, Gesichtsdaten und die Prüfung der Elternstufen.
- `session-tools/`: Hilfsskripte der Arbeitssitzung. Sie enthalten Pfade der damaligen Sitzung.
- `local-state/`: lokale Änderungen an versionierten Dateien. Sie lassen sich mit `git apply` auf `afa98b3f`
  anwenden und werden nur für einen exakt gleichen Bau gebraucht. Nicht committen.

## Verwenden

Der ganze Zweig ist etwa 4,5 GB groß. Nur `runtime/` (etwa 0,4 GB) holen und über einen Spiel-Checkout legen:

```bash
git clone --filter=blob:none --no-checkout --depth 1 --branch figuren-archiv-20261204 \
  https://github.com/Ullmann27/Imperathen.git ../imperathen-archiv
git -C ../imperathen-archiv sparse-checkout set runtime
git -C ../imperathen-archiv checkout
cp -a ../imperathen-archiv/runtime/. .          # im Wurzelverzeichnis des Spiel-Checkouts
godot --headless --path prototype --import       # zweimal ausführen
```

Für einzelne Originale denselben Weg mit `sparse-checkout set originals/<ordner>` nehmen. Diese Dateien bleiben im
Spielzweig ignoriert und werden dort nicht committet.

## Verbindliche Regeln

- Nicht verwenden:
  - die alten Figuren `frontier_*` (ihre Texturen liegen unter `runtime/.../characters/`), `hero_quality_*`,
    `assets/soldiers/*_near.glb` und `germanic_warriors/*`;
  - `marcus_quality` außerhalb der Arena.
- Der zivile Junge bleibt getrennt vom Arena-Marcus.
- Figuren und Bewegungen kommen nur aus Meshy.
- Die Lizenzlage der Meshy-Ausgaben für die Weitergabe ist nicht geklärt. Die Veröffentlichung beruht auf der
  Entscheidung des Projektinhabers.
