# IMPERATHEN – Übergabe und Weiterarbeitungs-Prompt (Stand 03.12.2026)

Diese Datei ist als Ganzes ein Arbeitsauftrag an die nächste KI, gleich in welchem Programm (Claude Code, ein
anderer KI-Assistent in der Kommandozeile oder im Editor). Sie ist so geschrieben, dass ohne Vorwissen aus dem
bisherigen Chat fortgesetzt werden kann. Sie enthält keine Zugangsdaten, keine privaten Download-Adressen und keine
privaten Dateien.

> **Nachtrag 03.12.2026 abends:** Die Arbeit ist an Astra übergeben. Die jüngere Datei
> [`UEBERGABE_ASTRA_20261203.md`](UEBERGABE_ASTRA_20261203.md) enthält den Start-Prompt für Astra, die geänderte
> Meshy-Regel, die Figuren mit Herkunft, Geschichte, Stimmen, Animationssystem, alle Schranken, die vollständige
> private Sicherung, die drei Test-APKs und die Arbeitsreihenfolge. Wo sich beide Dateien widersprechen, gilt sie.

---

## 0. So beginnst du (kopierbare Einstiege)

**Variante A – Claude Code (Web, Desktop oder Kommandozeile), Repository ist angebunden:**

```text
Du arbeitest ausschließlich am Spiel IMPERATHEN (Repository Ullmann27/Imperathen, nicht LUMO, nicht device-ai).
Auftraggeber ist Heinz. Antworte auf Deutsch, Ergebnis zuerst, ohne Floskeln, ohne erfundene Tatsachen.
Lies zuerst vollständig: AGENTS.md und docs/44_integration/UEBERGABE_WEITERARBEIT_20261203.md auf dem Zweig
qa/imperathen-valdora-playable-kuwojo, dazu vom Zweig main (dort liegt der APK-Standard):
git show origin/main:PROJECT_APK_PROFILE.md und git show origin/main:docs/APK_PRODUCTION_AND_DELIVERY.md.
Arbeite auf dem Zweig qa/imperathen-valdora-playable-kuwojo weiter (PR #260 auf GitHub, MR !205 auf GitLab).
Jeder Commit geht mit demselben Hash auf GitHub und GitLab. Kein Push auf main, kein Merge, kein Force-Push,
keine Käufe, kein Store-Upload, keine Zugangsdaten im Chat oder im Repository.
Unterscheide in jeder Meldung: implementiert / getestet / integriert / auf dem Gerät bestätigt.
Richte die Arbeitsumgebung nach Abschnitt 2 der Übergabedatei ein und setze bei Abschnitt 9 „Nächste Schritte“ fort.
```

**Variante B – anderes KI-Codierprogramm (Kommandozeile oder Editor, auf dem eigenen Rechner oder in einer Cloud):**

```text
Du übernimmst ein laufendes Spielprojekt: IMPERATHEN, Godot 4.7.2, Android-Ziel Samsung Fold7.
Auftraggeber ist Heinz. Antworte auf Deutsch, Ergebnis zuerst, ohne Floskeln, ohne erfundene Tatsachen.
Quellen: git clone https://github.com/Ullmann27/Imperathen.git (öffentlich), Zweig
qa/imperathen-valdora-playable-kuwojo. Derselbe Zweig liegt auf https://gitlab.com/Ullmann27/Imperathen.git;
richte ihn als zweiten Remote "gitlab" ein. Jeder Commit geht mit demselben Hash auf beide Remotes
(git push origin <zweig>; git push -o ci.skip gitlab <zweig>).
Die Figuren des Spiels liegen nicht im öffentlichen Repository, sondern im privaten GitLab-Projekt
Ullmann27/imperathen-figuren-privat. Den Zugang dazu richtet Heinz selbst in deinem Programm ein (Anmeldung oder
Zugriffsschlüssel in den Einstellungen bzw. im Git-Anmeldespeicher). Bitte ihn nie, einen Schlüssel in den Chat
zu schreiben, und schreibe nie einen Schlüssel, eine private Datei oder eine private Adresse in das Repository.
Lies zuerst vollständig: AGENTS.md und docs/44_integration/UEBERGABE_WEITERARBEIT_20261203.md auf diesem Zweig,
dazu vom Zweig main (dort liegt der APK-Standard): git show origin/main:PROJECT_APK_PROFILE.md und
git show origin/main:docs/APK_PRODUCTION_AND_DELIVERY.md. Diese Übergabedatei ist dein Arbeitsauftrag: Regeln in
Abschnitt 1, Einrichtung in Abschnitt 2, Prüfen in Abschnitt 5, APK in Abschnitt 6, nächste Schritte in Abschnitt 9.
Kein Push auf main, kein Merge, kein Force-Push, keine Käufe, kein Store-Upload, keine neuen Konten oder Abos.
Unterscheide in jeder Meldung: implementiert / getestet / integriert / auf dem Gerät bestätigt.
Wenn dir ein Werkzeug fehlt (Godot 4.7.2, Blender 4.3.2, Android-Toolchain), installiere es nach Abschnitt 2 und 6;
wenn dir ein Zugang fehlt, nenne genau, welcher, und arbeite an allem weiter, was ohne ihn geht.
```

---

## 1. Verbindliche Regeln des Auftraggebers

Wörtlich bzw. sinngemäß aus den Aufträgen; sie gelten weiter, bis Heinz sie ändert.

**Arbeitsweise**
- Antworten auf Deutsch, Ergebnis zuerst, verständlich, ohne Floskeln. Nichts erfinden (Tatsachen, Quellen,
  Funktionen, Arbeitsergebnisse). Belegtes, Angaben, Schlussfolgerungen und Offenes trennen.
- Immer unterscheiden: implementiert / getestet / integriert / auf dem Zielgerät bestätigt. Nicht ausgeführte
  Prüfungen ausdrücklich melden. „Ein Blender-Render allein ist keine Abnahme.“ Ein grüner Bau belegt keine
  funktionierende Bedienung.
- Keine Dauerschleifen: nach zwei bis drei gescheiterten Ansätzen an einem Detail parken, benennen, weiterarbeiten.
  Breite vor Tiefe. Nutzungslimit und Guthaben schonen; Unteragenten nur gezielt.
- Selbstständig bis zum Ergebnis arbeiten; nur nachfragen, wenn eine fehlende Angabe das Ergebnis wesentlich ändert
  oder eine Freigabe fehlt.

**Figuren (Sperrregeln)**
- „Keine alten Playmobil- oder Monopoly-artigen Figuren, auch nicht im Hintergrund, in der Ferne, im Vorspann oder
  als Fallback.“ Keine Testkörper, keine generischen Ersatzmodelle, keine kopierten Gesichter. „Fehlende Originale
  als Blocker ausweisen, niemals still ersetzen.“ „Erzeuge keine Ersatzperson.“ „AdultCast nicht aushebeln.“
- Die zivile Spielfigur ist das Original des Auftraggebers `hero_meshy_italia_civil_0…3`. Sie ist **nicht** der
  Arena-Marcus; beide bleiben getrennt. „Nie die Arena-Figur umbenennen oder als Ersatz verwenden.“ Der zivile Junge
  wird ohne ausdrückliche Entscheidung von Heinz nicht verändert (seine Datei ist in zwei Schranken per Prüfsumme
  festgeschrieben).
- Hände, Finger, Handgelenke und Handdrehung müssen bei jeder Figur zur Haltung passen (bei Tieren die Pfoten).
  „Hände und Weltkontakt sind Sperrkriterien.“ Greifen bleibt hartes Abnahmekriterium; der 2‑mm‑Test an echten
  Dreiecken bleibt erhalten.

**Spiel**
- „Bearbeite das ganze Spiel, nicht nur den Charakter.“ Vollständig heißt: vom Vorspann bis zum vorgesehenen Ende
  durchspielbar. Kein Store-Release.
- Abnahmekriterien für die APK: alle Figuren erstellt, Dorfbewohner sind Menschen, Läden passen, Kaufen nach
  Verdienen, Fortschritt möglich, Geschichte hat einen Abschluss, Grafik auf höchstem Niveau, flüssig, Gehen
  funktioniert, Reden mit NPCs funktioniert, NPCs führen ein Eigenleben und reden miteinander, der Spieler kann
  einsteigen. Streng prüfen, aber ohne Endlosschleifen.

**Plattformen, Daten, Kosten**
- GitHub und GitLab ohne Unterschiede: jeder Commit mit demselben Hash auf beide (`git push origin <zweig>` und
  `git push -o ci.skip gitlab <zweig>`). Keine Zweige liegen lassen.
- „Kein Push auf Main, kein Store-Upload, keine Käufe.“ Keine neuen Abos, keine neuen Konten, keine ungeplanten
  kostenpflichtigen Läufe. Meshy-Guthaben (geändert am 03.12.2026 abends): zuerst sparen; wer Guthaben braucht, sagt
  es Heinz; größere Mengen darf man nehmen, aber nur, wenn man sie wirklich braucht (Wortlaut in
  `UEBERGABE_ASTRA_20261203.md`, Abschnitt 2). Bei Zeitüberschreitung erst die bestehende Aufgaben-ID prüfen, nichts
  doppelt bestellen.
- Beide Projekte `Ullmann27/Imperathen` (GitHub und GitLab, samt Paketregister) sind **öffentlich**. Dorthin niemals:
  private Figuren (`hero_meshy_italia*`, `story_*`, `marcus_quality*`, `unit_legacy_*`), Meshy-Rohdaten,
  Bewegungspakete (`assets/meshy/motions/*.glb`), Bilder privater Modelle, Drive-Adressen, signierte Adressen,
  Schlüssel. Drive-Freigaben bleiben auf „Eingeschränkt“.
- Keine privaten Rohmodelle oder Nutzerbilder zu Runway/Higgsfield hochladen ohne Freigabe; kein KI-Video als
  Godot- oder Gerätebeleg ausgeben.
- Niemals den Auftraggeber bitten, einen Schlüssel in den Chat zu schreiben.

**APK**
- Regel von Heinz: APK erst, wenn alles eingearbeitet ist; keine Zwischenstände. Am 03.12.2026 hat Heinz
  ausdrücklich mit Vorrang einen Bau mit dem vollständigen entwickelten Stand angeordnet (siehe Abschnitt 6).
- „Keine Voll-APK als freigegeben melden, solange ein Pflichtpunkt offen ist.“ Keine Prüfschranke abschwächen,
  überspringen oder abschalten, um grün zu werden.

**Git-Hygiene in diesem Arbeitsstand**
- Nur benannte Dateien stagen. Nie mit stagen: beiläufig geänderte `.import`-Dateien,
  `prototype/assets/world/city_catalog.json`, `prototype/assets/world/waystation/valdora_walk_grid.json`,
  die lokal gebackenen Werkstattdateien unter `prototype/assets/architecture/workplaces/`, die lokal erzeugten
  Vegetationstafeln `prototype/assets/vegetation/textures/impostor_*` samt geändertem
  `prototype/assets/vegetation/manifest.json` und private Figuren.
- Neue Skripte bekommen ihre `.uid`-Datei (entsteht durch `godot --headless --path prototype --import`).
- Neue Laufzeitskripte zuerst stagen, dann `node tools/architecture/build_index.mjs`, dann mit `--check` in einer
  sauberen Kopie prüfen (der Index arbeitet auf gestagten Dateien).
- `git stash` taugt hier nicht für Vorher/Nachher-Vergleiche (bricht das Laden über die `.import`-Dateien).
- PR #260: keine Tests überspringen oder stilllegen, keine leeren Commits, nicht selbst genehmigen oder mergen.
  Zu CI-Fehlern gibt es einen fortgeschriebenen Kommentar (ID 7383222865); ihn ergänzen statt neue zu schreiben.

---

## 2. Quellen, Zweige, Konten und Programme

| Was | Wo / wie | Stand |
|---|---|---|
| GitHub | `Ullmann27/Imperathen` (öffentlich), Konto `Ullmann27` | Zweig `qa/imperathen-valdora-playable-kuwojo`, PR **#260** (Entwurf) → `integration/valdora-zero-20261202` |
| GitLab | `gitlab.com/Ullmann27/Imperathen`, Projekt 89577832 (öffentlich), Konto `Ullmann27` | gleicher Zweig, MR **!205**; CI-Minuten dort erschöpft (`ci_quota_exceeded`), deshalb Push mit `-o ci.skip` |
| Private Figuren und Testkandidat | privates GitLab-Projekt `Ullmann27/imperathen-figuren-privat` (nur mit Anmeldung), Zweig `main` | `runtime/` (919 Laufzeitdateien mit Pfaden unter `prototype/assets/…`), `originals/` (Meshy-Originale, Rigs, Clips, Bestellnachweise), `reports/`, `signing/` (QA-Schlüssel des Testkandidaten), `apk/` (Testkandidat, über Git LFS), `MANIFEST.sha256` |
| Meshy | Meshy-Konto des Auftraggebers, über die API `api.meshy.ai` | Guthaben am 03.12.2026 abends: **272** (268 dauerhaft, 4 monatlich). Sparsam ausgeben, Bedarf Heinz melden (Regel oben) |
| Google Drive | Drive-Konnektor des Auftraggebers | nur gelesen (Suche nach Bewegungs- und Figurendateien); Freigaben unverändert „Eingeschränkt“ |
| Godot | 4.7.2 stable (Linux, headless und mit Xvfb) | Prüfungen, Import, Export |
| Blender | 4.3.2 | Bau der Detailstufen, Hände, Gesichter |
| Android | JDK Temurin 17, SDK API 35, Build-Tools 35.0.1, Godot-Templates 4.7.2 | per `tools/ci/bootstrap_local_android.py` installiert (gepinnte Prüfsummen) |
| Weitere Dienste | Runway (neun 3D-Aufträge vom 01.12., Dateien nie heruntergeladen), Higgsfield (zwei Gegenstände vom 01.12.), KinemIQ/Quaternius CC0 (Gesten über `cc0_gestures.gd`), Rokoko (kein Export), articy (kein echter Export), Figma (UX-Plan), ElevenLabs, Miro, SketchUp, DocuSign, Gmail, Kalender (nicht verwendet) | Einzelheiten in `UEBERGABE_ASTRA_20261203.md`, Abschnitt 3.3; keine privaten Daten dorthin geladen |

**Zweige:** Gearbeitet wird auf `qa/imperathen-valdora-playable-kuwojo` (Basis des PR:
`integration/valdora-zero-20261202`). `main` enthält nur Dokumentation und den APK-Standard (`AGENTS.md`,
`PROJECT_APK_PROFILE.md`, `docs/APK_PRODUCTION_AND_DELIVERY.md`) und ist kein Spielstand; das Projektprofil dort
(Stand 30.11.2026) nennt noch den älteren Produktzweig `integration/github-gitlab-quality-local-apk-20261130`.
Der Zweig `claude/imperathen-valdora-playable-kuwojo` ist deckungsgleich mit `main` und enthält keine Arbeit.
Auf `main` wurde nichts gepusht.

**Zugänge in der bisherigen Arbeitsumgebung (Claude Code im Web, Cloud-Container):** GitHub über die verbundene
Claude-GitHub-App (nur `gh api`, REST); GitLab über ein in der Umgebung hinterlegtes Netzwerk-Geheimnis für
`gitlab.com` (Git über HTTPS lesend und schreibend; die GitLab-REST-API antwortet damit nicht); Meshy über einen
in der Umgebung hinterlegten Schlüssel, den der Proxy einsetzt. In einer anderen Umgebung müssen diese Zugänge dort
neu hinterlegt werden – durch Heinz in den Einstellungen, nie im Chat.

**Die Arbeitsumgebung war flüchtig.** Alles Dauerhafte liegt in den drei Repositories oben. Wer neu beginnt:
1. Repository klonen, Zweig `qa/imperathen-valdora-playable-kuwojo` auschecken.
2. Private Figuren aus `imperathen-figuren-privat` holen und den Inhalt von `runtime/` über das Repository legen
   (die Pfade beginnen mit `prototype/assets/…`); mit `MANIFEST.sha256` prüfen.
3. Werkstätten vorbereiten: `python3 -B tools/integration/prepare_local_workplaces.py --godot <godot> --cache <ordner> --report <datei>`.
4. Nur für einen APK-Bau: Vegetationstafeln erzeugen, `bash tools/integration/prepare_vegetation_assets.sh`
   (braucht `blender` im Pfad; schreibt 30 Bilder und ändert `prototype/assets/vegetation/manifest.json` –
   erzeugter Bauinhalt, nicht committen).
5. `godot --headless --path prototype --import` (zweimal, bis keine `ERROR:`-Zeile mehr kommt).
6. Prüfungen wie in Abschnitt 5.

**Was die bisherige Sitzung sonst benutzt hat (vollständig):** Git, `gh api` (GitHub REST: PR #260 lesen, den
Kommentar 7383222865 fortschreiben, Läufe und Protokolle lesen), ein Abonnement auf die Ereignisse von PR #260,
Godot 4.7.2 (headless, mit Xvfb und Software-Renderer für Echtbilder), Blender 4.3.2 (Figurenbau, Vegetationstafeln),
Python 3 und Node (Projektwerkzeuge), die Meshy-API (Figuren, Rigs, Bewegungsclips; Bestellnachweise mit Aufgaben-IDs
in `originals/` der privaten Sicherung), den Drive-Konnektor (nur Lesen), JDK/Android-SDK/Godot-Templates (APK),
`apksigner`, `aapt`, `zipalign` (APK-Prüfung), Git LFS (Ablage der APK). Keine geplanten Aufgaben, keine weiteren
Sitzungen, keine Käufe, keine neuen Konten; Unteragenten nur vereinzelt für Suchen.

---

## 3. Was in diesem Auftrag entstanden ist (alle Commits ab `3a82e84d`, alle auf beiden Plattformen)

Ausführliche Belege stehen in den Dokumenten unter `docs/44_integration/` (Abschnitt 8). Kurzfassung:

**Kampagne und Besetzung**
- Kampagne Band 1 läuft im Test von I‑00 (Vorspann) bis Ende I‑09. Julia, Silvanus, Aurelia, Decimus, Cassia und
  Severus sind eigene Meshy-Figuren in vier Detailstufen; dazu Gaius, Felix, Octavia (Bewohner), Titus (Ausbilder)
  und der Dorffreund Marcus als eigene realistische Figur (`story_marcus`). Sextus und Vibius nutzen vorhandene
  Modelle.
- Die Besetzungssperre (`adult_cast.gd`, `main.gd`) hält jede Szene, deren erwachsene Figur kein eigenes Modell hat.
- Krugübergabe, Leerlaufgesten, gerader Kopf des zivilen Jungen, geschlossene Detailstufen, gemessene Schrittlängen.

**Bewegung, Hände, Gesichter**
- Bewegungsbibliothek aus Meshy-Clips für alle Figuren, Ausbildungsfreischaltung, Sohlenkontakt an echten Dreiecken.
- Hände: Handgelenk-, Finger- und Unterarmdrehgrenzen an allen Meshy-Figuren, auch zur Laufzeit in Bibliotheksclips
  (`hand_care.gd`); Korb am Henkel in der Hakenhand (`handle_hook.gd`); rechte Hand des zivilen Jungen als
  gespiegelte linke; Armhaut geschlossen.
- Gesichter der elf Meshy-Figuren: Lider, Kiefer, Mundwinkel, Brauen als Formen; Blinzeln und Mundbewegung beim Reden.

**Offene Welt ab Spielbeginn**
- Bewohner ohne eigene Figur sind abwesend statt unsichtbar (keine unsichtbaren Hindernisse, keine Namensschilder
  über leerem Boden): 11 von 43 Bewohnern haben eine Figur, 32 fehlen.
- Proviant bei Cassia: 2 Rationen für 1 Denar, mit Begründung, wenn gesperrt (verdienen über Botengänge).
- Begrüßungen nach Tätigkeit; Anheuern zeigt den Sperrgrund.
- Dorfgespräche, in die der Spieler einsteigen kann (`village_talks.gd`, „E · Mitreden“).
- **Neu am 03.12. abends:** namentliche Bewohner führen ihre Absicht „sucht Gesellschaft“ körperlich aus
  (`resident_rounds.gd`): Besuch beim nächsten Nachbarn, Rückkehr zum Posten; gemessen Aurelia 54,9 m,
  Sextus 28,4 m, Decimus 20,0 m in 5 Spielminuten, Gesprächspaar Aurelia–Decimus entsteht.
- **Nachtrag später Abend (Commit `4b8929e0`):** Severus geht seinen Rundgang entlang des Rings (vorher 0,0 m, weil
  sein Posten genau 7,0 m vom Platz liegt); der Dorffreund Marcus wird nie mehr durch den Arena-Marcus ersetzt, das
  Kapitel wartet auf seine eigene Figur; `.gitignore` schützt `marcus_quality_*`, `unit_legacy_*` und die
  Bewegungspakete auch vor `git add -A`.

**Bau- und Prüfweg**
- I‑01‑Renderlauf: Werkstatt-Vorbereitung, Besetzungs-Vorprüfung (`i01_cast_preflight_test`), sauberer Abbruch mit
  Bildschirm und Sperrgrund statt Skriptfehler.
- 73 fehlende Weltbilder zu ihren Importdateien nachgetragen: erster Import 146 → 0 Fehlerzeilen, 73 Farbtexturen
  VRAM-komprimiert (103,4 MB → 46,0 MB).
- Android-Version im Preset: `0.8.2-valdora-20261203.1`, Build `2026120301`.

---

## 4. Architektur in Kürze (wo man ansetzt)

- `prototype/scripts/main.gd`: Spielablauf, Vorspann, `_partial_village`, Besetzungssperre (`_start_cast_problem`),
  Dialoge. `prototype/scripts/world/game_world.gd`: Welt, Spieler, `population` (Bewohner mit Routen) und
  `village_life_world` (namentliche Figuren an Posten).
- `prototype/scripts/domain/world_model.gd`: einzige Stelle für Zustandsänderungen (`execute(command, args)`),
  strenge Validierung. `scripts/story/village_life.gd` (Dorfbefehle, Posten, `RANGE` 3,2 m),
  `scripts/story/village_childhood.gd` (Kindheitskampagne), Missionen unter `assets/story/missions/band1/`.
- `scripts/domain/npc_behavior.gd`: Verhaltensmodell (Absichten, Partnerwahl, Stimmung).
  `scripts/world/village/village_talks.gd`: Gespräche zum Einmischen. `scripts/world/village/resident_rounds.gd`:
  Besuche der namentlichen Figuren. `scripts/world/village/village_population.gd`: Routen der Bewohner.
- `scripts/visuals/`: `village_person.gd` (Figur), `adult_cast.gd`, `meshy_character_registry.gd`,
  `facial_motion.gd`, `hand_care.gd`, `handle_hook.gd`, `resident_activity.gd`.
- Werkzeuge: `tools/characters/` (Bau der Figuren, Hände, Gesichter), `tools/check_prototype.py` (Prüfliste nach
  Namen), `tools/architecture/build_index.mjs`, `tools/integration/prepare_local_workplaces.py`,
  `tools/build_android_prototype.py` (APK-Export mit Schranken), `tools/ci/` (Toolchain, Cloud-Adapter).
- `ARCHITEKTUR_INDEX.md`: vollständige Liste der 312 Laufzeitskripte.

---

## 5. Prüfen

Ein Test: `godot --headless --path prototype --fixed-fps 60 -s res://tests/<name>.gd` mit frischem Profil
(`XDG_DATA_HOME`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME` je Lauf neu) und
`IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1`.
Echtbild: `xvfb-run -a -s '-screen 0 1280x720x24' godot --path prototype --audio-driver Dummy --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/<skript>.gd`
(Software-Rendering, langsam; jedes Mal frisches Profil).

**Nachtrag später Abend:** `i01_flow` steht seit der neuen Griffprüfung beim Eingießen auf **295/3** (rot, Krug
gießt allein; siehe `UEBERGABE_ASTRA_20261203.md` 7.1); bei der Krugübergabe steckt die Kamera im Kopf von Silvanus
(7.2). Grün nach Commit `4b8929e0`: marcus_character 64/0, evolution_locomotion 49/0, resident_rounds 20/0,
village_life 167/0, npc_behavior 88. Rot: `companion_turn_motion` (Dorffreund Marcus rutscht beim Drehen 0,95–1,09 m,
bestand schon vorher), `valdora_npc_gait` (7 bekannte Befunde, Bewohner ohne Figur).

**Grün am 03.12.2026 (lokal, Linux, mit privaten Figuren):** village_childhood 632/0, i01_flow 289/0 (vor der
Griffprüfung),
i01_cast_preflight 28/0, i03_flow 106/0, i04_flow 44/0, campaign_watch_continuity 235/0, npc_behavior 88,
npc_behavior_world 60, npc_behavior_ui 20/0, npc_physical_conversation 14/0, village_talks 52/0,
live_npc_voice 19/0, village_nameplates 16/0, village_collision 191/0, party_ui 79/0, party_transactions 77/0,
party_conversations 92, story_reactions 62/0, village_economy 191/0, village_life 167/0, mission_bridge_data 227/0,
adult_path 228/0, village_person 218/0, resident_activity, village_provisions 24/0, village_absent_cast 240/0,
resident_rounds 14/0, face_shapes 297/0.

**Rot oder geparkt:** `village_experience_test` (Skriptfehler `controls`, bestand schon vorher),
`resident_basket_grip` 17/4, `hand_posture` 727/8, `i01_well_grip` 65/3 (Griff am Brunnen, Sperrkriterium),
`opening_flow_test`, `campaign_market_visit` und `adult_cast_inventory` (gewollte Sperren, solange Figuren fehlen),
vier Python-Tests auf privaten `unit_legacy_*`-Dateien, `melee_tracks` (`MELEE_TRACKS_INPUT_BLOCKED count=4`:
keine zugelassenen Kampffiguren).

**GitHub-Läufe:** im öffentlichen Lauf fehlen die privaten Figuren; daran scheitern `headless-regressions`,
`render` (jetzt früh an der Vorprüfung), `story-contract`, `sole-contact`, „Actual parent render“. `physics-contacts`
ist grün. Stand und Begründung stehen im PR-Kommentar 7383222865.

---

## 6. APK

**Nachtrag später Abend:** Es gibt inzwischen drei Testkandidaten (`d8361241`, `afa98b3f`, `4b8929e0`); der neueste
enthält alle Neuerungen. Tabelle mit Größen und SHA-256: `UEBERGABE_ASTRA_20261203.md`, Abschnitt 6. Die Angaben
unten beschreiben den ersten Kandidaten; Bauweg und Status gelten für alle drei.

**Ergebnis vom 03.12.2026:** Es gibt einen **lokal gebauten Testkandidaten** mit dem gesamten entwickelten Stand.
Er ist statisch geprüft, aber **nicht** über das abgesicherte Baurezept gebaut, **nicht freigegeben** und **nicht auf
einem Gerät bestätigt**.

| Angabe | Wert |
|---|---|
| Datei | `IMPERATHEN-Valdora-TEST-d8361241.apk` |
| Größe | 1 229 282 876 Bytes |
| SHA-256 | `a3e9f3c23f823a9fc66998fddc09e87a1038de3825e7adbe3c43de715ed49d5b` |
| Paket / Anzeigename | `at.heinz.imperathen.qa` / „IMPERATHEN QA“ |
| Version / Versionscode | `0.8.2-valdora-20261203.1` / `2026120301` |
| Architektur, Android | arm64-v8a, mindestens API 24, Ziel-API 36 |
| Signatur | isolierter QA-Schlüssel (Alias `imperathen-qa`), Zertifikat SHA-256 `52216f27b6b0ad5c061d24c40e462941a48c61c7099394346323a8ec441b7be5`; kein Produktionsschlüssel |
| Quellstand | Commit `d8361241` dieses Zweigs + private Figuren (`runtime/` der privaten Sicherung) + lokal erzeugte Bauinhalte (Werkstätten, Vegetationstafeln); Quell-Fingerabdruck des Baus `ec7e0bb63d382459fb6bc459b39581811dd599beb4ef93fb689bf3b3e0802d4a` |
| Bauanbieter | Cloud-Container der Arbeitssitzung (Linux), Godot 4.7.2, Renderer „compatibility“, Skript `tools/ci/local_dev_candidate.py` |
| Ablage | privates GitLab-Projekt `Ullmann27/imperathen-figuren-privat`, Zweig `main`, Ordner `apk/` (Git LFS, Commit `1f9ed4b`), mit Prüfbericht, `SHA256SUMS` und `LIESMICH.md`. Am 03.12.2026 aus einem frischen Klon vollständig zurückgelesen: 1 229 282 876 Bytes, SHA-256 und Bytevergleich identisch. Nicht im öffentlichen Repository oder Paketregister, weil die Datei private Figuren enthält |

**Im Paket nachgewiesen (Blick in das Archiv):** alle elf eigenen Figuren (`story_julia`, `story_silvanus`,
`story_cassia`, `story_severus`, `story_aurelia`, `story_decimus`, `story_gaius`, `story_felix`, `story_octavia`,
`story_marcus`, `story_titus`), der zivile Junge `hero_meshy_italia_civil` und getrennt davon der Arena-Marcus
`marcus_quality`, die Werkstätten Taberna und Fabrica, die Vegetationstafeln, die nachgetragenen Weltbilder, die
Skripte der Dorfgespräche und Besuche; keine Testskripte. 4977 Einträge, Archivprüfung ohne Fehler.

**Geprüft:** `tools/validate_android_apk.py` 60 von 60 Punkten bestanden; `apksigner verify` gültig; `zipalign`
in Ordnung; Paketname, Version und Architektur mit `aapt` gelesen.

**Nicht geprüft / nicht bestanden:** Installation, Start, Bedienung, Bildrate und Speicherbedarf auf einem Gerät
(kein Gerät, kein Emulator). Die Schranken des regulären Bauwegs `tools/build_android_prototype.py --test-snapshot`
wurden **nicht** durchlaufen: Schnappschuss-Nachweis (`require_test_snapshot`), Weltqualitäts-Nachweis
(`verify_world_quality`) und `melee_tracks` (`MELEE_TRACKS_INPUT_BLOCKED count=4`). Der öffentliche Lauf auf GitHub
kann den Bau nicht ausführen, weil ihm die privaten Figuren fehlen; die GitLab-CI hat keine Minuten mehr.

**Was „alles drin“ hier heißt:** alles, was bis Commit `d8361241` entwickelt und committet wurde, samt allen
vorhandenen Figuren, Bewegungen, Händen, Gesichtern, Dorfgesprächen und Besuchen. Nicht drin ist, was noch nicht
existiert: 32 Bewohner ohne Figur (sie sind abwesend), Händler und Stadtbewohner (Stadtmarkt gesperrt), I‑10 bis
I‑14 mit Schluss, zugelassene Kampffiguren. Die Kampagne läuft im Test von I‑00 bis Ende I‑09.

**So wird der Kandidat neu gebaut:**

```bash
# 1. Toolchain (JDK 17, SDK API 35, Build-Tools 35.0.1, Godot-Templates 4.7.2; gepinnte Prüfsummen)
python3 -B tools/ci/bootstrap_local_android.py --provider local --tool-root <tools> \
  --download-cache <cache> --receipt <tools>/toolchain.json --components jdk sdk templates
# 2. Private Figuren über den Checkout legen (Inhalt von runtime/ der privaten Sicherung), MANIFEST prüfen
# 3. Werkstätten und Vegetationstafeln erzeugen (Blender 4.3.2 im Pfad)
python3 -B tools/integration/prepare_local_workplaces.py --godot <godot> --cache <cache> --report <bericht.json>
bash tools/integration/prepare_vegetation_assets.sh
# 4. Zweimal importieren, bis keine ERROR:-Zeile mehr kommt und nichts Neues entsteht
<godot> --headless --path prototype --import; <godot> --headless --path prototype --import
# 5. Exportieren, signieren, prüfen (Kennwort des QA-Schlüssels über die Umgebungsvariable)
GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=<kennwort> python3 -B tools/ci/local_dev_candidate.py \
  <repository> <ausgabe.apk> <arbeitsordner> <tools> <godot> <qa-schlüssel.jks>
```

Der QA-Schlüssel dieses Kandidaten liegt in der privaten Sicherung unter `signing/`; wer einen Nachfolger baut, der
über diesen installiert werden soll, nimmt denselben Schlüssel. Verlauf des Baus am 03.12.: erster Versuch 58/60
(Vegetationstafeln fehlten → Schritt 3), zweiter Versuch Abbruch „export source changed“ (neue Bilder ohne
Importdateien → Schritt 4), dritter Versuch 60/60 (Import 407 s, Export 48 s).

**Installation:** Ist auf dem Gerät schon eine App `at.heinz.imperathen.qa` mit anderem Schlüssel installiert, muss
sie vorher deinstalliert werden (ihre Spielstände gehen dabei verloren). Das Produktionspaket ist nicht berührt.

**Regulärer Weg zur freigegebenen APK** (unverändert, siehe `docs/APK_PRODUCTION_AND_DELIVERY.md` und
`PROJECT_APK_PROFILE.md` auf `main`): gepinntes Rezept über `tools/ci/cloud_workflow.py`, alle Schranken grün, Bytes und
SHA-256 vor jedem Downloadlink zurücklesen, Abnahme auf dem Fold7.

---

## 7. Offene Entscheidungen von Heinz

1. **Cassia und Severus** (neu erzeugt) und die weiteren neuen Figuren ansehen und freigeben oder ablehnen.
2. **Ziviler Junge:** Blinzeln und Mund sind technisch vorbereitet; die Änderung seiner Datei braucht die
   ausdrückliche Freigabe (zwei festgeschriebene Prüfsummen).
3. **Griff am Brunnen:** Finger von Hand neu einteilen oder die Hand bei Meshy neu riggen lassen (kostet Guthaben).
4. **Private Figuren im öffentlichen Prüflauf:** soll der GitHub-Lauf sie über ein von Heinz in den
   GitHub-Einstellungen hinterlegtes Geheimnis aus dem privaten GitLab-Projekt holen dürfen? Ohne das bleiben die
   figurenabhängigen Läufe rot.
5. **Meshy-Guthaben** (272): seit dem 03.12. abends keine Einzelfreigabe mehr nötig – sparsam ausgeben, Bedarf
   melden, größere Mengen nur bei echtem Bedarf (siehe Abschnitt 1).

---

## 8. Dokumente mit den Einzelbelegen (`docs/44_integration/`)

- `APK_ABNAHME_MATRIX_20261203.md` – Kriterien, Voraussetzungen, Nullstand-Reparaturen, CI-Auswertung, offene Welt.
- `VALDORA_GESAMTSPIEL_20261203.md` – Kapitelübersicht, Besetzung mit Herkunft, Werkzeuge, Blocker.
- `VALDORA_CHARACTER_ACCEPTANCE_20261203.md` – Griff am Brunnen, Armhaut, feste Welt, Pflichtprüfungen.
- `VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md` – Hände, neue Bewohner, Dorfgespräche, Gesichter, Korb.
- `VALDORA_BEWEGUNG_AUSBILDUNG_20261203.md` – Bewegungsquelle Meshy, Bodenkontakt, Ausbildung, Titus.
- `GITLAB_TRANSFER_20261203.md` – Gleichstand GitHub/GitLab, private Sicherung.
- `docs/engineering/CLOUD_ANDROID_PRODUCTION.md` (dieser Zweig); `docs/APK_PRODUCTION_AND_DELIVERY.md` und
  `PROJECT_APK_PROFILE.md` (Zweig `main`).

---

## 9. Nächste Schritte (in dieser Reihenfolge)

1. **Fehlende Figuren (größter Block, braucht Guthaben und Freigabe):** die 32 Bewohner ohne Figur, Händler und
   Stadtbewohner (Kampagnenmarkt ist dadurch gesperrt), Wache/I‑10 (Reiter, Pferde, Angreifer), zugelassene
   Kampffiguren (`adult_scale_reference`, `legionary`, `raider`, `axe_fighter`) – sie sperren `melee_tracks` und
   damit den regulären APK-Bauweg. Neue Fingerrigs für Sextus und Vibius. Tiere mit Pfoten.
2. **I‑10 bis I‑14 mit Schluss** spielbar machen (Geschichte braucht einen Abschluss).
3. **Eigenleben weiter:** Rundgang des Wächters Severus läuft seit `4b8929e0`; Julia und Silvanus bleiben
   im Haus; Spieltag über die Uhr (in I‑01 steht die Stunde auf 9,0) – Wohnhaus morgens, Arbeit, Markt, Abend.
   Wer unterwegs ist, wird derzeit erst am Posten wieder angesprochen.
4. **Sperrkriterien Hände:** Brunnen-Griff (65/3), Korbgriff 2 mm (17/4), `hand_posture` (727/8).
5. **Rote Abläufe:** `village_experience_test`, `opening_flow_test`, Marktbesuch; Echtbild-Folge I‑01 bis I‑09.
6. **Läden:** Ausrüstungsmarkt ist ab 18 Jahren, Stadtmarkt hängt an der Stadtbesetzung – als Junge gibt es bisher
   nur Cassias Proviant. Kaufen nach Verdienen ausbauen.
7. **Große Welt:** Senat, Feldherren, Feldlager, Bogenstand, Wald, Tiere, Nebenquests; Zeitachse und Epochen.
8. **Regulärer Bauweg:** Zugriff des Prüflaufs auf die privaten Figuren (Entscheidung 7.4), alle Schranken grün,
   dann der gepinnte Rezeptbau; Bildrate und Abnahme auf dem Fold7.

Erst wenn 1–8 erfüllt und auf dem Gerät bestätigt sind, darf von einem vollständigen, freigegebenen Spiel
gesprochen werden.
