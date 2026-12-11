# IMPERATHEN – Übergabe an Astra 6.2 (Stand 04.12.2026)

Diese Datei schließt Claudes Arbeit vom 03./04.12.2026 ab und übergibt an Astra 6.2 (GitHub Copilot). Sie baut auf
[`UEBERGABE_ASTRA_20261203.md`](UEBERGABE_ASTRA_20261203.md) und
[`UEBERGABE_WEITERARBEIT_20261203.md`](UEBERGABE_WEITERARBEIT_20261203.md) auf. Was dort steht, gilt weiter, soweit
diese Datei nichts anderes sagt. Bei Widerspruch gilt diese Datei, weil sie jünger ist.

Die Datei liegt im öffentlichen Repository. Sie enthält deshalb keine Zugangsdaten, keine privaten Download-Adressen
und keine Drive-Kennungen. Die Figurendateien liegen seit dem 04.12.2026 nachmittags in eigenen Archivzweigen dieses
Repositorys (Abschnitt 0.2).

**Astras Auftrag (Heinz, 04.12.2026):** sich ganz auf **Figuren, Tiere und die offene Welt** konzentrieren und sichtbar
vorankommen.
- Die Karte erweitern und vergrößern.
- Andere Städte bauen, die unseren nicht ähnlich sind.
- Germanische Siedlungen mit Anführern, Kriegern, Waffen und Läden.
- Mehrere Dörfer, römisch und germanisch.
- Eine Weltkarte mit Gebirgen, Tälern und Seen, wie sie damals üblich waren.

Abschnitt 4 sagt, wie die gekauften Meshy-Bewegungen auf die Figuren kommen. Abschnitt 10 ist der Arbeitsplan.

### 0. Vorhandenes verwenden (Heinz, 04.12.2026, mittags)

Diese Regeln gehen allen anderen Abschnitten dieser Datei vor.

**Heinz: Astra soll alle vorhandenen Figuren und Gebäude verwenden.** Nichts doppelt bauen, nichts neu erfinden, was es
schon gibt. Wo was liegt, steht in Abschnitt 0.2.

#### 0.1 Heinz' Vorstellung der offenen Welt

Heinz' Worte, zusammengefasst; Einzelheiten in `OFFENE_WELT_UND_UEBERLEBEN_20261203.md`:

- **Wald, wie damals üblich**, mit Tieren, die selbst fressen und trinken: an Wasserstellen, auf Lichtungen, mit
  Tagesablauf, Flucht und Jagd.
- **Der Spieler muss essen und trinken**, wie die Tiere.
- **Enge Städte mit engen Gassen**, wie es damals war. Dazu hohe Wohnhäuser (Insulae), mächtige Gebäude und
  **Justizgebäude**: Die Basilika war in römischen Städten Gerichts- und Markthalle.
- Römische und germanische Orte, mehrere Dörfer, eine Weltkarte mit Gebirgen, Tälern und Seen (Abschnitt 10).

#### 0.2 Wo die Figuren und Gebäude liegen

**Öffentlich auf GitHub** (Zweig `qa/imperathen-valdora-playable-kuwojo`). Basis-Adresse:
`https://github.com/Ullmann27/Imperathen/tree/qa/imperathen-valdora-playable-kuwojo/`

| Was | Pfad |
|---|---|
| Basilika (Gerichts- und Markthalle), Insula (hohes Wohnhaus), Taberna, Basaltstraße, je 3 Detailstufen | `prototype/assets/world_expansion/architecture/` (Dokumentation: `docs/26_world_expansion/`) |
| Enges Stadthaus (`roman_narrow_domus`), Werkstatt, Kreuzung Nord, Brunnen, Stall, Pflaster, Wachstafel | `prototype/assets/roman_quarter/` |
| Valdora-Hausfamilie (t1–t3, Schmiede), Atriumhaus, Dorfbrunnen | `prototype/assets/architecture/` (Dokumentation: `docs/36_architecture/VALDORA_HOUSE_FAMILY.md`) |
| Ratsgebäude Valdora | `prototype/assets/politics/council/` |
| Kolosseum (Arena, Module, Fernstufe) | `prototype/assets/monuments/colosseum/` |
| Stadtbibliothek der Bauteile, Bäckerei, Straßenmöbel | `prototype/assets/city_detail/architecture/`, `prototype/assets/city/` |
| Römische Teststadt mit Kollision | `prototype/assets/world/roman_city_test.glb`, `roman_city_manifest.json` |
| Waffen, Ausrüstung, Requisiten (Meshy) | `prototype/assets/meshy/equipment/`, `prototype/assets/meshy/props/`, `prototype/assets/weapons/` |
| Innenräume, Läden, Stadtleben (Pläne und Befunde) | `docs/35_interiors/`, `docs/43_shops_base/`, `docs/29_living_city/` |
| Ältere Gebäudezweige, **nur als Referenz**, nicht blind mergen (PR #260, Kommentar 7410664448) | `art/roman-life-shops-interiors-20261125`, `feat/architecture-families-20261126`, `feat/colosseum-plaza-20261126` |

**Auf GitHub in eigenen Archivzweigen (seit 04.12.2026 nachmittags).** Heinz hat entschieden, den Inhalt des bisher
privaten GitLab-Projekts `imperathen-figuren-privat` in dieses öffentliche Repository zu übernehmen. Die Dateien liegen
nicht im Spielzweig, sondern in diesen Zweigen:

- Figuren-Archiv: `https://github.com/Ullmann27/Imperathen/tree/figuren-archiv-20261204/`. Lies zuerst die
  `README.md` dort, sie nennt Inhalt und Abrufbefehle.
- Meshy-Gesamtsicherung, eine Gruppe je Zweig:
  `https://github.com/Ullmann27/Imperathen/tree/meshy-sicherung-20261204/<gruppe>`

| Was | Ort |
|---|---|
| Story-Figuren (Meshy, alle Detailstufen) | `figuren-archiv-20261204`, `runtime/prototype/assets/meshy/characters/` |
| Spielerjunge (`hero_meshy_italia_civil`, `hero_meshy_italia`) und Arena-Marcus (`marcus_quality`, nur Arena) | `figuren-archiv-20261204`, `runtime/prototype/assets/characters/`. Die `frontier_*`-Texturen dort gehören zu verbotenen Altfiguren und werden nicht verwendet. |
| Bewegungspakete des Spiels (470 Clips) | `figuren-archiv-20261204`, `runtime/prototype/assets/meshy/motions/` |
| Werkstätten (Taberna, Fabrica) | `figuren-archiv-20261204`, `runtime/prototype/assets/architecture/workplaces/` |
| Meshy-Originale, Bestellnachweise | `figuren-archiv-20261204`, `originals/` |
| Kampffiguren `combat_*` (6 Figuren × 4 Stufen) | Zweig `meshy-sicherung-20261204/arbeitsstand_kampffiguren_20261204` |
| Projektneutrale Bewegungsbibliothek (587 Menschen, 127 Tiere) | Zweig `meshy-sicherung-20261204/bewegungsbibliothek_projektneutral_20261204` |
| Meshy-Gesamtsicherung, eine Gruppe je Zweig | `meshy-sicherung-20261204/<gruppe>` (Abschnitt 2.2) |

`runtime/` wird über den Checkout gelegt; die Pfade dahinter sind dieselben wie im Spiel. So holt Astra nur
`runtime/` (etwa 0,4 GB) statt des ganzen Archivs (etwa 4,5 GB):

```bash
git clone --filter=blob:none --no-checkout --depth 1 --branch figuren-archiv-20261204 \
  https://github.com/Ullmann27/Imperathen.git ../imperathen-archiv
git -C ../imperathen-archiv sparse-checkout set runtime
git -C ../imperathen-archiv checkout
cp -a ../imperathen-archiv/runtime/. .          # im Wurzelverzeichnis des Spiel-Checkouts
godot --headless --path prototype --import       # zweimal ausführen
```

Eine Meshy-Gruppe wiederherstellen:

```bash
git fetch --depth 1 origin meshy-sicherung-20261204/<gruppe>
git archive FETCH_HEAD | tar -x -C ../meshy
cd ../meshy/meshy_sicherung_20261204/<gruppe>
awk '{print $1"  "$2}' <gruppe>_TEILE.sha256 | sha256sum -c    # Spalten: SHA-256, Teil, Bytes
cat <gruppe>.tar.xz.* | xz -d | tar x
```

**Ziviler Junge: Das Archiv enthält die Vorstufe.** Die Dateien `hero_meshy_italia_civil_0..3.glb` und
`accad_youth_civil_motion.json` in `runtime/` entsprechen `PREVIOUS_CIVIL` in `tools/integration/stage_local_originals.py`.
Die festgeschriebene Fassung (`PINNED_OUTPUTS`, Hals und Brauen nachgearbeitet) erzeugt das Werkzeug selbst. Es ist
kein Ersatz und keine Neuanschaffung nötig. Nachgeprüft am 04.12.2026: Alle vier Stufen und die Bewegungsdatei treffen
die Pins; `--check` meldet `IMPERATHEN_LOCAL_ORIGINALS_PRESENT 10`.

```bash
mkdir -p ../civil && for i in 0 1 2 3; do cp ../imperathen-archiv/runtime/prototype/assets/characters/hero_meshy_italia_civil_$i.glb ../civil/; done
cp ../imperathen-archiv/runtime/prototype/assets/animations/accad_youth_civil_motion.json ../civil/
(cd ../civil && sha256sum * > SHA256SUMS)
python3 tools/integration/stage_local_originals.py --prebuilt ../civil   # erwartet: IMPERATHEN_LOCAL_ORIGINALS_STAGED prebuilt 10
python3 tools/integration/stage_local_originals.py --check               # erwartet: IMPERATHEN_LOCAL_ORIGINALS_PRESENT 10
```

Das private GitLab-Projekt bleibt unverändert als Ursprung bestehen. Nur dort liegen der QA-Signierschlüssel und die
drei QA-APKs.

#### 0.3 Zugang und Schutz

- **Kein besonderer Zugang mehr nötig.** Figuren, Bewegungen und Originale liegen auf GitHub (Abschnitt 0.2). Ein
  GitLab-Zugang ist für Astra nicht mehr erforderlich.
- **Nicht übernommen:**
  - `signing/` mit dem QA-Signierschlüssel. Signierschlüssel und Zugangsdaten kommen nie in dieses Repository.
  - Die drei QA-Test-APKs (je 1,23 GB, Git LFS) warten auf Heinz' Entscheidung (Abschnitt 12).
  - In 11 Meshy-Auftragsdateien wurden die signierten Download-Parameter entfernt
    (`UEBERNAHME_20261204.tsv` im Archivzweig).
- **Archivdateien nicht in den Spielzweig committen.** `.gitignore` sperrt die Figuren-, Bewegungs- und
  Werkstattpfade im Spielzweig weiter, weil sie groß sind und schon im Archiv liegen. Vor jedem Commit `git status`
  prüfen. Nur benannte Dateien hinzufügen, nie `git add -A`. Neue Meshy-Ergebnisse sichert Claude zuerst auf GitLab
  und Drive und legt sie dann in einen Archivzweig.
- **Astra pusht auf GitHub** in `qa/imperathen-valdora-playable-kuwojo`. Den GitLab-Spiegel dieses Zweigs zieht
  Claude nach.
- **Die Archivzweige liegen nicht im GitLab-Spiegel von Imperathen.** GitLab erlaubt im kostenlosen Tarif 10 GiB je
  Projekt (Repository + LFS). Darüber wird das Projekt schreibgeschützt. Die Archivzweige zusammen sind etwa 7 GB
  groß. Auf GitLab liegt derselbe Inhalt im privaten Projekt `imperathen-figuren-privat`:
  - `main` entspricht `figuren-archiv-20261204`;
  - die Zweige `meshy-sicherung-20261204/<gruppe>` heißen dort gleich.
- Rollen ohne Figur bleiben abwesend; keine Platzhalterfiguren und keine verbotenen Altfiguren (Abschnitt 5). Fehlende
  Figuren und Tiere kommen in eine Bedarfsliste für Meshy mit Beschreibung und geschätzten Credits.

---

## 1. Stand der Quellen

| Was | Stand am 04.12.2026 |
|---|---|
| Arbeitszweig | `qa/imperathen-valdora-playable-kuwojo`; Kopf siehe `git log -1`. Auf GitHub und auf dem GitLab-Spiegel liegt derselbe Hash. |
| PR / MR | GitHub PR **#260** (Entwurf, Basis `integration/valdora-zero-20261202`), GitLab MR **!205** |
| `main` | unverändert; kein Spielstand, nichts darauf gepusht |
| Letzter Code-Commit | „Admit the three Meshy soldiers as combat cast …“: Kampfbesetzung und neu vermessene Nahkampf-Werte. Der Kampf ist **nicht im Bild abgenommen**. |
| Meshy-Guthaben | **397** Credits (04.12.2026 mittags abgefragt) |
| Meshy-Spender-Rigs | Menschen: `01a23ad6` (story_severus), läuft am **06.12.2026 07:38 UTC** ab. Tiere: Wolf `01a23b03`, läuft am **06.12.2026 08:27 UTC** ab. Danach braucht jede neue Bibliotheksbestellung ein neues Rig (API 5 Credits). Die schon gekauften Bewegungen bleiben nutzbar, weil sie gesichert sind. |
| APK | gesperrt, bis Heinz den Kampf im Bild abnimmt. Keine Store-Veröffentlichung. |

---

## 2. Wo was liegt

### 2.1 Öffentlich (dieses Repository)

| Was | Ort |
|---|---|
| Spiel (Godot 4.7.2) | `prototype/` |
| Werkzeuge | `tools/` (Figuren: `tools/characters/`, Audio: `tools/audio/`, Story: `tools/story/`, APK: `tools/build_android_prototype.py`) |
| Übergaben, Befunde, Pläne | `docs/44_integration/` (diese Datei zuerst, dann die beiden Übergaben vom 03.12.) |
| APK-Regeln | `docs/APK_PRODUCTION_AND_DELIVERY.md`, `PROJECT_APK_PROFILE.md` (im Zweig `claude/imperathen-valdora-playable-kuwojo` bzw. `main`) |
| Bewegungskatalog im Spiel | `prototype/assets/meshy/motions/catalog.json`, `move_sets.json`, `bridges.json` (die Bewegungspakete `*.glb` selbst liegen im Archivzweig `figuren-archiv-20261204`) |
| Figurenliste im Spiel | `prototype/scripts/visuals/meshy_character_registry.gd` (`SUPPORTED`, `COMBAT_CAST`, `OWNER_STRIDES`) |

**Nicht im Spielzweig:** alle Meshy-Figuren (`story_*`, `combat_*`), alle Bewegungspakete und alle Meshy-Originale.
Ein frischer Klon des Spielzweigs hat sie nicht. Tests, die Figuren brauchen, bleiben dort rot, bis `runtime/` aus dem
Archivzweig darübergelegt ist (Abschnitt 0.2). Das ist kein Codefehler.

### 2.2 Archiv: GitHub-Zweige und GitLab-Projekt `Ullmann27/imperathen-figuren-privat`

Seit dem 04.12.2026 nachmittags liegt derselbe Inhalt auf GitHub in den Zweigen `figuren-archiv-20261204` und
`meshy-sicherung-20261204/<gruppe>` (Abschnitt 0.2). Nur im privaten GitLab-Projekt liegen der Signierschlüssel
(`signing/`) und die drei QA-APKs. Signierschlüssel und Zugangsdaten nie in dieses Repository, in öffentliche
CI-Artefakte oder in Paketregister.

| Zweig | Inhalt |
|---|---|
| `main` (auf GitHub: `figuren-archiv-20261204`) | `runtime/` mit den Laufzeitdateien unter den Pfaden `prototype/assets/…`: alle 52 `story_*`-Figurendateien, Bewegungspakete, Werkstatt-Originale. Daneben `originals/` (Meshy-Originale, Bestellnachweise, `motionlib/raw/` mit den ersten 470 Menschenbewegungen), `evidence/` und `MANIFEST.sha256`. Nur auf GitLab: `apk/*.apk` und `signing/`. Einzelheiten: Übergabe 03.12., Abschnitt 5. |
| `meshy-sicherung-20261204/<gruppe>` (auf GitHub gleich benannt) | Gesamtsicherung aller Meshy-Ergebnisse, eine Gruppe je Zweig. Format: tar → xz → Teile zu 7 MB, `<gruppe>_MANIFEST.tsv` (Datei, Bytes, SHA-256) und `<gruppe>_TEILE.sha256`. Wiederherstellen: `cat <gruppe>.tar.xz.* \| xz -d \| tar x`. Auf GitHub fehlen nur die internen Drive-Verweise `DRIVE_FOLDER` und `DRIVE_WORKER`. |

Wichtige Gruppen:

| Gruppe | Inhalt |
|---|---|
| `rig_story_*`, `rig_combat_*`, `rig_town_pool_*`, `rig_wolf_01a23b03`, `rig_roe_deer_01a23d9f`, `rig_*` | je Figur: Meshy-Original, Rig und gekaufte Clips (GLB + FBX) |
| `modelle_*` | alle übrigen Meshy-Ergebnisse (Text-zu-3D, Bild-zu-3D, Retexture, Umwandlungen, Bilder) |
| `ergaenzung_kampf_nachbestellung_20261204` | 30 Kampfclips: 10 Aktionen je Figur für Held, Legionär und Plünderer. Die Aktionen: Axthieb, Sterben rückwärts, zwei Trefferreaktionen, Niederschlag, Schild links, Schildstoß, Schildrückzug, Ausweichen, Stoß-Hieb. |
| `bibliothek_menschen_neu_20261204` | 117 neue Menschenbewegungen (GLB + FBX, mit Spenderfigur) und Bestellprotokolle |
| `bibliothek_tiere_wolf_20261204` | 124 neue Tierbewegungen auf dem Wolf-Rig (GLB + FBX) und Bestellprotokolle |
| `bewegungsbibliothek_projektneutral_20261204` | **die projektneutrale Bewegungsbibliothek** (Abschnitt 3) |
| `arbeitsstand_kampffiguren_20261204` | die 24 gepackten Kampffiguren `combat_*_0..3.glb`. Dazu `vegetation/textures/impostor_*` mit der Impostor-Änderung an `vegetation/manifest.json`, `zz_meshy_duel.gd` und der Patch aller nicht committeten Änderungen (`arbeitsstand_ungespeichert_43f1ee6d.patch`, einschließlich `city_catalog.json` und `valdora_walk_grid.json`). |
| `pruefbilder_nahkampf_20261204` | Prüfbilder und Prüfrenderer des Nahkampfs vom 04.12. Die Bilder zeigen die Fehler aus Abschnitt 7. |

### 2.3 Privat: Google Drive

Heinz' Drive, Ordner der Meshy-Sicherung mit einem Unterordner je Gruppe. Die Inhalte sind dieselben wie in 2.2, jede
Datei wurde mit ihrer Größe quittiert. Die Freigabe bleibt **„Eingeschränkt“**.

Ausnahme: Bei `pruefbilder_nahkampf_20261204` fehlt auf Drive Teil `.001`. Der Upload wurde von der
Berechtigungsprüfung der Arbeitsumgebung gestoppt und nicht wiederholt. Auf GitLab ist die Gruppe vollständig.

### 2.4 Bewusst nicht gesichert

Godot-Importnebenprodukte: herausgelöste Texturen unter `assets/architecture/workplaces/`,
`assets/world_expansion/*/`, `assets/meshy/props/`, `assets/meshy/mounts/` und `assets/world/roman_city_test_*`, dazu
alle `.import`-Dateien. Godot erzeugt sie beim Import neu. Nie committen.

---

## 3. Die Meshy-Bewegungsbibliothek (projektneutral, gekauft)

Heinz: „wir haben jetzt die Animationen gekauft und können die jetzt für alle Spiele verwenden.“ Genau dafür ist die
Bibliothek gebaut. Sie liegt in der Gruppe `bewegungsbibliothek_projektneutral_20261204`. Nach dem Entpacken liegt
darin der Ordner `meshy_bewegungsbibliothek/`. Die Anleitung `ANLEITUNG.md` liegt darin; diese Datei fasst sie nur
zusammen.

| Teil | Inhalt |
|---|---|
| `menschen/<kategorie>/NNNN_<name>.glb` | **587** Menschenbewegungen auf dem Meshy-Zweibeiner-Skelett (66 Gelenke mit Fingern) |
| `tiere/<art>/NNNN_<name>.glb` | **127** Tierbewegungen auf dem Meshy-Vierbeiner-Skelett (57 Gelenke), alle 11 Tierarten der Meshy-Bibliothek |
| `skelett/` | Spender-Skelette in Ruhepose (Mensch, Tier), Meshys kostenlose Geh- und Laufbewegung als Abgleich, Spender mit Figur (`*_PRIVAT.glb`) |
| `katalog.json`, `katalog.csv` | je Bewegung: Meshy-Nummer, Name, Kategorie, Unterkategorie, Skelett, Dauer, Bilder, Schleife, **Name im Spiel** (`im_spiel_als`, bei 470 gesetzt), Datei, SHA-256 der Datei und des Meshy-Originals, Herkunft |
| `werkzeuge/` | `strip_glb.py` (Figur verlustfrei entfernen), `build_library.py`, `order_lib.py` (bestellen, nie doppelt), `cmp_clip.py` |
| `PRUEFSUMMEN.sha256` | Prüfsummen aller Dateien |

Geprüft:
- Die Bewegungsdaten jeder Datei sind Byte für Byte gleich mit Meshys Original (714 von 714).
- Godot 4.7.2 lädt die Dateien (Stichprobe von 5 Dateien).

Nicht geprüft:
- Import in Unity oder Unreal.
- Die Lizenz für Figuren aus anderen Quellen.

Nicht enthalten:
- 90 „Am-Platz“-Fassungen, die dieselben Bewegungen ohne Vorwärtsweg sind (Test 613 gegen 30: höchstens 4,5°).
- Nr. 464, die Meshy aus dem Angebot genommen hat.

Lizenz (nicht abschließend geprüft): Nach den Nutzungsbedingungen vom 04.12.2026 sind Bibliotheksbewegungen „Service
Assets“. Für eigene Spiele mit Meshy-Figuren sind sie voraussichtlich gedeckt. Für andere Figuren, Weitergabe der
Dateien oder Verkauf an ein Studio vorher Meshy schriftlich fragen. Den Wortlaut selbst lesen:
https://www.meshy.ai/terms-of-use

---

## 4. Bewegungen auf die Figuren anwenden – Schritt für Schritt

### 4.1 Was schon im Spiel ist

- **470 Menschenbewegungen** sind zu Paketen gepackt (`prototype/assets/meshy/motions/<unterkategorie>.glb`, im
  Archivzweig) und
  im Katalog eingetragen.
- `prototype/scripts/visuals/meshy_motion_library.gd` überträgt sie zur Laufzeit auf jede Figur auf dem
  Meshy-Zweibeiner-Skelett. Dazu gleicht es je Gelenk den Drehunterschied zwischen Spender und Figur ab.
- Abgleichbewegung heute: die gekaufte Bewegung `pick_up` der jeweiligen Figur (3 Credits je Figur).

### 4.2 Was noch zu tun ist

Diese Schritte brauchen die Archivdateien. Seit dem 04.12.2026 nachmittags liegen sie auf GitHub (Abschnitt 0.2).
Astra kann den Einbau damit selbst machen und im Bild prüfen. Die Archivdateien werden nicht in den Spielzweig
committet.

1. **Die 117 neuen Menschenbewegungen in die Pakete aufnehmen.**
   - Werkzeug: `tools/characters/build_meshy_motion_library.py`. Aufruf: `blender -b -P … -- --raw DIR --keep library_keep.json [--only Unterkategorie,…]`.
   - Das Werkzeug liest `DIR/<action_id>.glb` für jeden Eintrag der Liste. Ein Paket wird je Unterkategorie **ganz**
     ersetzt. Deshalb braucht ein Lauf alle Einträge dieser Unterkategorie, alte und neue.
   - Rohdateien:
     - die ersten 470 in `originals/motionlib/raw/` (Zweig `figuren-archiv-20261204`);
     - die neuen 117 in der Gruppe `bibliothek_menschen_neu_20261204` unter `lib2/biped/files/<action_id>.glb`. Die
       Dateien `*_fbx.fbx` dort nicht verwenden.
     - Beide in **einen** Rohordner legen. Die Liste `library_keep.json` liegt in `originals/motionlib/`.
   - Die neuen Bewegungen haben im Katalog der Bibliothek noch keinen Spielnamen (`im_spiel_als` leer). Die Namen nach
     dem Schema der vorhandenen Einträge vergeben.
   - Gelenknamen benennt das Werkzeug selbst um (Tabelle `JOINTS`).
2. **Abgleich auf die kostenlose Gehbewegung umstellen (spart 3 Credits je neue Figur).**
   - Vergleich: `skelett/mensch_gratis_gehen_abgleich.glb` gegen die eigene kostenlose Gehbewegung der Figur, die jedes
     Meshy-Rigging mitliefert.
   - Berechnet, aber nicht eingebaut und nicht gemessen. In der Rechnung wichen die Zehen um 10–15° ab. Danach den
     Fußkontakt mit `meshy_sole_contact_test` prüfen.
3. **Tiere ins Spiel bringen.**
   - `meshy_motion_library.gd` kennt nur Zweibeiner. Es gibt noch keinen Träger für Vierbeiner-Bewegungen.
   - Laut Meshy passt jede Vierbeiner-Bewegung auf jedes Vierbeiner-Rig. Gemessen ist das nur am Wolf.
   - Vorhandene Tier-Rigs: Wolf, Reh (`rig_roe_deer_01a23d9f`, im Spiel als `western_doe.gd` mit Hufsetzen).
   - Vögel kann Meshy nicht riggen.
4. **Jede neue Figur.** Meshy-Rigging mit `include_fingers: true`; beim API-Weg zusätzlich
   `skeleton_template: meshyrig`, weil Web-App und API v2 sonst Mixamo nehmen. Die Web-App kostet 0 Credits, solange ein
   bezahltes Abo läuft; die API kostet 5 Credits. Danach mit `tools/characters/build_story_parent.py` in vier
   Detailstufen packen und in `meshy_character_registry.gd` eintragen. Dann gilt Abschnitt 4.1.
5. **Weg B (offline auf das Spender-Skelett binden)** ist ohne neue Credits möglich, aber **nur mit Heinz' ausdrücklicher
   Freigabe**, weil die Bindung außerhalb von Meshy geschieht.

### 4.3 Abnahme jeder Übertragung

- Tests: `meshy_motion_library_test`, `meshy_sole_contact_test`, `hand_posture_test`, `combat_actions_test`,
  `melee_visual_contact_test`.
- Danach **im Bild** prüfen: von vorn, von der Seite, von hinten, in Bewegung und mit Gegenständen, nach dem Maßstab in
  Abschnitt 8.
- Ein grüner Test ist keine Abnahme.

---

## 5. Figuren

| Gruppe | Figuren | Stand |
|---|---|---|
| Spieler zivil | `hero_meshy_italia_civil_0..3` | Original von Heinz. Per Prüfsumme festgeschrieben; Änderungen nur mit Freigabe. |
| Story (Meshy) | Julia, Silvanus, Aurelia, Decimus, Cassia, Severus, Marcus (Dorffreund), Titus, Gaius, Felix, Octavia, Terentia, Philon, Rutilus, Malchio | eingebaut. Freigegeben: Julia und Silvanus. Die übrigen warten auf Heinz. |
| Kampf (Meshy) | Held, Legionär, Plünderer, Bogenschütze, Speerträger, Offizier | gebaut und in `COMBAT_CAST` eingetragen. Im Bild **nicht abgenommen** (Abschnitt 7). |
| Stadtpool (Meshy) | 12 Figuren, u. a. Händler, Matrone, Töpfer, Hafenträger, Marktfrau, Diener, Bauer, alter Mann, alte Frau | bei Meshy gerigget und gesichert (`rig_town_pool_*`). **Nachtrag 04.12.:** 7 gebaut und Dorfbewohnern zugeordnet, 5 nicht gebaut, siehe `STADTFIGUREN_20261204.md`. Abnahme durch Heinz offen. |
| Ältere Originale | `unit_legacy_blacksmith`, `unit_legacy_tunic_villager`, `unit_roman_signifer`, `unit_germanic_axe_fighter` | erlaubt; ohne Finger, `hand_posture` rot |
| Tiere | Reh (im Spiel), Wolf (Rig + 127 Bewegungen) | siehe 4.2 Punkt 3 |

Die Freigabeliste `prototype/assets/meshy/cast_release_approvals.json` ist bis auf zwei Einträge leer.

**Verboten**, auch nicht als Ersatz:
- `frontier_*`, `hero_quality_*`, `assets/soldiers/*_near.glb`, `germanic_warriors/*` (Playmobil-artige Altfiguren);
- der Arena-Marcus `marcus_quality_*` außerhalb der Arena;
- jede selbst gebaute Figur.

Fehlt eine Figur, bleibt die Rolle abwesend. Die Besetzungssperre bleibt an.

---

## 6. Spielstand

**Valdora-Kampagne (Band 1 „Das Feuer von Valdora“).**
- Im Test spielbar vom Vorspann I‑00 bis zum Ende von I‑09 (`campaign_watch_continuity_test`).
- I‑10 bis I‑14 sind als Logik fertig. Bild, Film, Ton und Besetzung fehlen. Die Angreifer nutzen dort noch Altfiguren;
  das darf so nicht ins Spiel.
- Arbeitsplan Start, I‑01 bis I‑03: Übergabe 03.12., Abschnitt 7.

**Welt, die es schon gibt:**
- Das Grenzdorf Valdora mit Werkstätten, Brunnen, Bach und Innenräumen.
- Der Weidenhof (Rasthof) und der Westweg mit Wald, Reh und altem Steinbruch.
- Capua (Ludus, Schule, Schreibstube) und zwei Hafenviertel.
- Eine römische Teststadt (`roman_city_test.glb`) und der Aquileia-Vorspann.

**Weltplan.** `prototype/scripts/world/world_stream_plan.gd` beschreibt eine erfundene Spielregion. Sie ist
ausdrücklich keine historische Karte (`historical_geography: false`).
- 32 × 32 km in Sektoren zu 250 m.
- 9 Regionen in einem Raster von 3 × 3, darunter Höhen, Wälder, Pässe, Felder, Grenztal, Steinbruchhügel, Auen,
  Flusslande und Küste.
- 15 Orte mit 17 Wegen. **Gebaut sind nur 3 davon:** das Dorf, der Weidenhof und der Steinbruch. Alle anderen stehen
  auf `planned`: Westliche Höfe, Waldarbeiterlager, Flussbrücke, Grenzwache, Marktstadt, Siedlung am Wald, Westlicher
  und Östlicher Pass, Östliche Brüche, Südliche Furt, Flussstadt, Küstenhafen.
- Gelände: `regional_terrain.gd`, `scripts/world/land/` (`far_relief`, `land_surface`, `terrain.gdshader`).
- Karte im Spiel: `scripts/ui/regional_map.gd`.

**Germanen.**
- Die Simulation ist gebaut und getestet: `tribal_world.gd`, Szenario `prototype/assets/world/tribes/bc58_rhine.json`
  (58 v. Chr. am Rhein), Strategieatlas.
- **Siedlungsgrafik ist nicht gebaut.** Der Bauplan steht in `docs/34_tribes/STAMMESWELT.md`, Abschnitt 11:
  Wohnstallhaus, Speicher, Grubenhaus, Schmiede mit Rennofen, Halle, Palisade, Warte, Hofgruppen, LOD-Stufen.

**Offene Welt und Überleben** (Hunger, Durst, Ausdauer, Jagd): `docs/44_integration/OFFENE_WELT_UND_UEBERLEBEN_20261203.md`.

---

## 7. Fehlerchronik – was Heinz beanstandet hat, vom ersten Videoclip an

Jeder Punkt ist eine Regel für die Zukunft. Einzelbelege stehen unter `docs/44_integration/` und `docs/` (Ordner nach
Thema). Die Prüfbilder liegen im Zweig `meshy-sicherung-20261204/pruefbilder_nahkampf_20261204`.

| Beanstandung | Ursache | Regel daraus |
|---|---|---|
| Playmobil- oder Monopoly-artige Figuren in Dorf, Vorspann und Kampf | Altfiguren und selbst gebaute Figuren | nur Meshy-Figuren, Verbotsliste in Abschnitt 5 |
| Arena-Marcus als Dorffreund | Ersatzfigur statt eigener Figur | eigene Figur `story_marcus`; nie ersetzen |
| Unsichtbare statt abwesende Bewohner | Figur fehlte, Rolle lief weiter | fehlende Figur = Rolle abwesend |
| Schwebender Krug, Kamera im Kopf, Becher ohne Hand (I‑00 bis Familienmorgen) | Gegenstände ohne echten Griff, Kamera ohne Kollision | Griff mit Fingern; Kamerakollision (`camera_obstruction.gd`) |
| Gerissene Armhaut, halbe rechte Hand mit Löchern vom Schwertgriff | fehlerhafte Figurendatei | an der Quelle beheben, alle 4 Detailstufen |
| Gerissene Detailstufen 1–3, geduckte Standpose | Fehler beim Packen | Detailstufen einzeln im Bild prüfen |
| Sohlen über dem Boden am Hang, rutschende Füße (Begleiter-Drehung) | Bodenhöhe und Schrittlänge nicht abgeglichen | Sohlen-Lauf je Figur, `OWNER_STRIDES` |
| Verschmolzene Finger (Gaius), eine Fingerkette (Marius), keine Finger (Publius) | Meshy-Rig ohne volle Finger | Gelenkliste prüfen, **bevor** Clips bestellt werden |
| Reißende lange Gewänder (Umhang Severus) | Stoff folgt den Knochen nicht | Tuniken bevorzugen |
| **Nahkampf (04.12.):** Hand durch das eigene Scutum, Faust am Gegner vorbei, keine sichtbare Trefferreaktion | selbst gebaute Posen (prozedural) statt Meshy-Clips | Heinz: „Das kannst du nicht.“ Kein selbst gebautes Animieren mehr; nur Meshy-Clips; vor jeder Meldung selbst rendern |
| „Vollständig grün“ gemeldet, das Bild war falsch | Tests messen Bahnen, nicht das Bild | grüne Tests nie als Erfolg melden, wenn das Bild es nicht trägt |
| Sieben Stunden an einer Szene (Brunnen) | Dauerschleife | nach 2–3 erfolglosen Ansätzen parken, melden, weiter |
| Text-zu-Bewegung „Scutum abblocken“ und „Gladius-Stoß hinter dem Schild“ | Meshy-Moderation lehnte beide als „explicit content“ ab (403, 0 Credits) | **nicht umformulieren, um die Moderation zu umgehen**; Heinz entscheidet |

---

## 8. Qualitätsmaßstab: realistisch und lebensecht

**Heinz' Maßstab:** realistische Videodarstellung. Keine Monopoly- und keine Playmobil-artigen Figuren. Lebensechte
Details. Die Bildsprache von Spielen wie Assassin's Creed Valhalla dient nur als Mechanik- und Dichtevorbild; nichts
davon nachbauen (keine Modelle, Texturen, Layouts oder Namen).

**Prüfliste für jedes Bild und jede Bewegung.** Als Spieler und Art Director prüfen, nicht als Testläufer.
1. Maßstab, Proportionen, Hände mit Fingern, Gesicht, Kleidung passend zur Zeit (späte Republik, 58 v. Chr.).
2. Kontakt: Füße auf dem Boden, Hände am Griff, Waffe trifft sichtbar. Nichts geht durch Schild, Körper oder Wand.
3. Reaktion: Der Getroffene reagiert. Der Angesprochene schaut hin. Gegenstände haben Gewicht.
4. Übergänge ohne Sprung oder Rutschen; Kamera nie im Kopf oder in der Wand.
5. Neue Dinge passen in Maßstab, Material, Verwitterung und Detailgrad zum vorhandenen Bestand.
6. Jedes Feature bezieht sich auf die Spielkreisläufe: Hunger, Jagd, Feuer, Schatz, Erkundung.

**Von Grund auf neu prüfen, vom ersten Videoclip an.** Nach dieser Liste, in dieser Reihenfolge:
- Menü, Vorspann I‑00 (Aquileia/Lager);
- Filme VID‑A/B/C (`scripts/story/i01_film.gd`, `i03_film`, `i04_film`);
- I‑01 bis I‑09 im echten Bild;
- Dorfleben, Capua, Häfen, Westweg.

Jeden Befund mit Bild belegen und in einer Liste festhalten.

---

## 9. Story, Missionen, Dialoge, Stimmen

**Missionen.**
- Kampagnenbibel `prototype/assets/story/campaign_arc.json`: 4 Bände, **113 Haupt-** und 96 Nebenmissionen.
- Zeitachse `prototype/assets/story/mission_timeline.json`.
- Missionsdateien von Band 1 (I‑01 bis I‑14): `prototype/assets/story/missions/band1/`.

**Dialoge.** Missionszeilen, Filme, Dorfgespräche (`village_talks.gd`), Begrüßungen und Begleitgespräche. Die
Hafengespräche werden im Takt ihrer Aufführung aufgezeichnet.

**Stimmen.**
- 45 aufgenommene Zeilen als OGG mit Lippenspuren (`prototype/assets/audio/voice/lines`, `…/visemes`), 14
  Sprecherprofile.
- Unvertont ist alles ab I‑04.
- Pipeline: Übergabe 03.12., Abschnitt 4.3.

**Rokoko und articy, ehrlich:** Es gibt eine kombinierte Autorenschicht (`AUTHORING_BUNDLE_20261201.md`). Ein echter
Export aus Rokoko Studio (Skelettbewegung) oder aus articy (Generic Engine) liegt **nicht** vor. Das Dokument sagt das
selbst. Bewegungen kommen heute ausschließlich aus Meshy.

**Drehbuch.** Die Quell-Drehbücher (4 DOCX) und das Masterhandbuch liegen weder hier noch in den Archivzweigen oder der privaten Sicherung.
Szenen und Dialoge nicht erfinden; das Drehbuch bei Heinz anfordern.

---

## 10. Arbeitsplan für Astra: Figuren, Tiere, offene Welt

Reihenfolge nach Nutzen. Für Astra endet jeder Schritt mit: testen (soweit Godot läuft), im Bild prüfen (soweit
möglich), nur benannte Dateien committen und auf GitHub pushen. Sichern und Spiegeln auf GitLab übernimmt Claude
(Abschnitt 0.3).

1. **Umgebung klären (zuerst, ohne Änderungen).**
   - Heinz in einer kurzen Liste melden: Kann Astra Godot 4.7.2 headless ausführen? Blender? Lässt sich `runtime/` aus
     dem Archivzweig holen (Abschnitt 0.2)? Wie viel Plattenplatz ist frei?
   - Was ohne Godot nicht geprüft werden kann, ausdrücklich als ungeprüft melden.
   - Die vorhandenen Gebäude aus Abschnitt 0.2 sichten und für jeden neuen Ort zuerst wiederverwenden: Basilika als
     Gerichts- und Markthalle, Insulae und enge Stadthäuser für dichte Gassen, Tabernen als Läden.
2. **Bewegungen einbauen** (Abschnitt 4.2): `runtime/` und die Rohdateien aus den Archivzweigen holen, den Träger für
   Vierbeiner-Bewegungen schreiben, die 117 neuen Menschenbewegungen aufnehmen und alles im Bild prüfen.
3. **Weltkarte vergrößern und formen.**
   - Den Weltplan von 32 × 32 km mit echter Geländeform füllen: Gebirgszüge mit Pässen, Täler, Seen, Flüsse mit Furten
     und Brücken, Wälder, Küste.
   - Typisch für Oberitalien und das Rheingebiet der späten Republik: Alpenrand, Flusstäler, Moore, Eichen- und
     Buchenwälder.
   - Höhen, Wasser und Wege müssen dieselbe Höhe nutzen, wie heute in `world_stream_plan.gd` (`WATER_LEVEL`, Quelle) und
     `regional_terrain.gd`.
   - Karte im Spiel (`regional_map.gd`) mitführen.
4. **Mehrere römische Dörfer und eine Stadt, die anders ist als Valdora und Capua.**
   - Zum Beispiel ein Straßendorf an der Via, ein Gutshof (villa rustica) mit Sklavenquartieren, eine Bergbausiedlung am
     Steinbruch, eine Fluss- oder Hafenstadt mit Lagerhäusern.
   - Eigene Grundrisse, eigenes Gewerbe, eigene Bewohner aus dem Stadtpool. Keine Kopien des Valdora-Layouts.
5. **Germanische Siedlungen.**
   - Mehrere Dörfer und ein Hauptort nach `STAMMESWELT.md`, Abschnitt 11: Wohnstallhäuser, Speicher, Grubenhäuser,
     Schmiede mit Rennofen, Halle des Anführers, Palisade.
   - Personen: Anführer, Gefolgsleute, Krieger mit Waffen der Zeit (Framea/Speer, Schild, Sax, Axt; kaum Schwerter),
     Handwerker und Händler mit Läden (Tausch).
   - Alles aus den Daten von `bc58_rhine.json` speisen, damit Simulation und Bild übereinstimmen.
6. **Figuren und Tiere für diese Orte: Bedarfsliste für Meshy.**
   - Astra bestellt nicht selbst; nach Abschnitt 0 hat Astra keinen Meshy-Zugang.
   - Astra schreibt je Rolle die benötigte Figur oder das Tier mit Beschreibung und geschätzten Credits in eine Liste
     an Heinz. Vorher prüfen, ob die Rolle schon besetzt ist (Abschnitt 5).
   - Heinz' Regel vom 03.12.: sparsam. Größere Mengen nur, wenn sie wirklich gebraucht werden, und vorher sagen wofür.
   - Bei Meshy die Vorschau prüfen, bevor verfeinert wird, und die Gelenkliste, bevor Clips bestellt werden.
   - Tiere zuerst aus den 11 Arten der Bibliothek (Wolf ist da).
7. **Dorfleben dort**: Tagesläufe, Gespräche, Läden, Wege. Fehlende Figuren lassen die Rolle abwesend.

**Abnahme je Ort:**
- Begehbar.
- Gelände ohne Löcher.
- Figuren mit Fingern und Bodenkontakt.
- Jede Rolle besetzt oder abwesend.
- Bilder von drei Seiten, bei Tag und Nacht.
- Auf dem Galaxy Fold7: Leistung im Rahmen von `fold7_quality_policy.gd`.

---

## 11. Regeln (verbindlich)

- **Meshy ist Pflicht.** Figuren und Bewegungen nur aus Meshy. Nicht selbst animieren und keine eigenen Skelette oder
  Clips. Eigene Arbeit ist Einbinden, Zeitabgleich und Prüfung am Bild.
- **Erst sichern, dann einbauen.** Jedes neue Meshy-Ergebnis sofort herunterladen und sichern (GitLab und Drive,
  Prüfsumme zurücklesen). Meshy löscht API-Dateien nach 3 Tagen. Das macht Claude, weil nur Claude Zugang zu Meshy hat,
  nicht Astra.
- **Was öffentlich sein darf (Heinz, 04.12.2026).** Figuren, Rohmodelle und Prüfbilder liegen in den Archivzweigen
  (Abschnitt 0.2), nicht im Spielzweig. **Nie öffentlich:** Signierschlüssel, Zugangsdaten und signierte oder private
  Download-Adressen. APKs nur nach Heinz' Entscheidung.
- **Kein Store-Release.** Kein Merge oder Push auf `main`. Keine parallele Arbeit überschreiben. Keine Käufe und keine
  neuen Abos ohne Heinz.
- **Schranken nicht senken.** Die Besetzungssperre bleibt an. Fehlende Originale werden nicht mit abgeschalteten
  Prüfungen verdeckt. Übersicht: Übergabe 03.12., Abschnitt 8.
- **Nichts erfinden.** Keine Ordnernamen, Dateien, Ergebnisse oder Dialoge. Eine LFS-Zeigerdatei ist kein Modell.
- **Melden nach Beleg.** „Gerätegeprüft“ erst mit Gerätebeleg. Keine fertige APK behaupten, wenn nur ein Lauf gestartet
  wurde. Die APK erst, wenn alles Beauftragte eingearbeitet ist. Für ein Update der Test-App muss die Signatur passen.
- **Moderation.** Abgelehnte Meshy-Aufträge nicht umformulieren, um die Prüfung zu umgehen.
- **Trennung.** LUMO, andere Projekte und verworfene Varianten getrennt halten. Der zivile Junge bleibt getrennt vom
  Arena-Marcus.
- Nur benannte Dateien committen, nie `.import`. Astra pusht auf GitHub (Abschnitt 0.3). Claude spiegelt den
  Arbeitszweig danach auf GitLab mit gleichem Hash (`-o ci.skip`). Die Archivzweige liegen auf GitLab im privaten
  Projekt (Abschnitt 0.3).

---

## 12. Offen und Entscheidungen von Heinz

1. **Kampf im Bild abnehmen.**
   - Die 30 Meshy-Kampfclips sind gesichert, aber noch nicht im Bild geprüft und nicht eingebaut.
   - Der Prüfrenderer `prototype/tests/zz_meshy_duel.gd` spielt nur die eigenen Meshy-Clips der Figuren.
   - Die APK bleibt bis zur Abnahme gesperrt.
2. **Text-zu-Bewegung für Scutum-Block und Stoß hinter dem Schild:** Meshy lehnt beide ab. Heinz entscheidet, ob andere
   Meshy-Bibliotheksclips genügen oder ob Meshy angefragt wird.
3. **Weg B** (offline auf das Spender-Skelett binden): Freigabe ja oder nein.
4. **Lizenz** der Bibliotheksbewegungen für Nicht-Meshy-Figuren oder Weitergabe: bei Meshy schriftlich klären.
5. **Freigabe der Figuren** Cassia, Severus, Titus, Gaius, Felix, Octavia, Marcus und der neuen Kampf- und Story-Figuren.
6. **Gesicht des zivilen Jungen** (Blinzeln und Mund) freigeben. Das ändert seine festgeschriebene Datei.
7. **Drehbuch** für I‑10 bis I‑14.
8. **Gesamtcheck:** 78 lokale Fehlschläge sind noch nicht nach Ursache abgearbeitet. `adult_cast_entry_test` hat 11
   Fehlschläge, vor und nach dem letzten Commit dieselben; Ursache ist die fehlende Besetzung.
9. **Erzeugte Kataloge nicht committet:** `city_catalog.json` (verweist auf Figuren außerhalb des Spielzweigs),
   `vegetation/manifest.json` (Impostor-Werte, Texturen nur im Archiv) und `valdora_walk_grid.json`. Sie liegen als
   Patch in `arbeitsstand_kampffiguren_20261204`. Vor dem Übernehmen prüfen, ob ein frischer Klon damit lädt.
10. **Die drei QA-Test-APKs auf GitHub:**
    - Sie liegen nur im privaten GitLab-Projekt. Jede ist 1,23 GB groß und bräuchte auf GitHub Git LFS.
    - Das kostenlose LFS-Kontingent sind 10 GiB Speicher und 10 GiB Download im Monat. Bei einem öffentlichen
      Repository kann jeder Download das Kontingent verbrauchen.
    - Ob das Konto über dem Kontingent etwas kostet, ist von hier aus nicht prüfbar.
    - Heinz entscheidet: LFS, GitHub-Release-Anhänge (kein LFS-Kontingent) oder privat lassen.
11. **Archivzweige im GitLab-Spiegel von Imperathen:** nur möglich, wenn das GitLab-Projekt mehr als 10 GiB haben darf
    (Kauf von Speicher). Bis dahin liegt der Inhalt auf GitLab im privaten Projekt.
