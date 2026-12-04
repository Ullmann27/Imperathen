# IMPERATHEN – lokale QA-Testkandidaten (nicht freigegeben)

Alle Dateien: Paket `at.heinz.imperathen.qa`, Anzeigename „IMPERATHEN QA“, arm64-v8a, mindestens Android 7.0 (API 24),
Ziel-API 36, signiert mit dem isolierten QA-Schlüssel `signing/imperathen-qa-20261203.jks`
(Zertifikat SHA-256 `52216f27b6b0ad5c061d24c40e462941a48c61c7099394346323a8ec441b7be5`). Abgelegt über Git LFS; in der
GitLab-Oberfläche die Datei öffnen und „Herunterladen“ wählen.

| Datei | Version / Code | Quellstand | Bytes | SHA-256 |
|---|---|---|---|---|
| `IMPERATHEN-Valdora-TEST-4b8929e0.apk` (**neuester, alle Neuerungen**) | `0.8.2-valdora-20261203.3` / `2026120303` | `4b8929e0` | 1 229 282 876 | `bf41c7ae10b5f1ab04c9e66830b31b65a729585ca70aad4a37e7476e00be941f` |
| `IMPERATHEN-Valdora-TEST-afa98b3f.apk` | `0.8.2-valdora-20261203.2` / `2026120302` | `afa98b3f` | 1 229 282 876 | `ce4e41abe760b828668d889e0ce14f26a602d130ff24304667c64fc421164a9c` |
| `IMPERATHEN-Valdora-TEST-d8361241.apk` | `0.8.2-valdora-20261203.1` / `2026120301` | `d8361241` | 1 229 282 876 | `a3e9f3c23f823a9fc66998fddc09e87a1038de3825e7adbe3c43de715ed49d5b` |

Spielinhalt beider Kandidaten ist gleich: Zwischen `d8361241` und `afa98b3f` kamen nur Dokumente, ein Bauskript, eine
neue Prüfung (Tests sind nicht in der APK) und die Versionsnummer hinzu. Gleiche 4977 Einträge; 421 Einträge
unterscheiden sich nur, weil Godot beim frischen Import die Binärdateien unter `.godot/imported/` neu schreibt.

Quellstand jeweils: öffentliches Repository Imperathen, Zweig `qa/imperathen-valdora-playable-kuwojo`, dazu `runtime/`
dieser Sicherung (private Figuren und lokal erzeugte Bauinhalte). Bauort: Cloud-Container der Arbeitssitzung, Godot 4.7.2,
`tools/ci/local_dev_candidate.py`. Prüfung: `tools/validate_android_apk.py` 60/60, `apksigner verify` gültig, `zipalign`
in Ordnung.

**Status:** lokal gebaute Testkandidaten. Nicht über das abgesicherte Baurezept gebaut (offen: Schnappschuss-Nachweis,
Weltqualitäts-Nachweis, `melee_tracks`), nicht freigegeben, auf keinem Gerät gestartet. Kein Store-Stand.

Ist auf dem Gerät eine App `at.heinz.imperathen.qa` mit anderem Schlüssel installiert, diese zuerst deinstallieren
(Spielstände dieser Test-App gehen dabei verloren). Der neuere Kandidat lässt sich über den älteren installieren
(gleicher Schlüssel, höherer Versionscode).

## Nachtrag 03.12.2026 abends: dritter Kandidat `4b8929e0`

Enthält gegenüber `afa98b3f`: Rundgang des Wächters Severus, Dorffreund Marcus nie durch den Arena-Marcus ersetzt (Kapitel wartet auf seine eigene Figur). Nachgewiesen: die kompilierten Skripte `resident_rounds.gdc`, `main.gdc` und `village_person.gdc` unterscheiden sich von denen in `afa98b3f`. Bau: Import 341 s, Export 42 s, Quell-Fingerabdruck `7d248ce60eab61fa78f6c3265620de2e3afecd8a8997a86794bdbd4b8d6bdb66`, `tools/validate_android_apk.py` 60 von 60, `apksigner` gültig (Zertifikat wie oben), `aapt`: Paket `at.heinz.imperathen.qa`, Versionscode 2026120303. 4977 Einträge. Status unverändert: nicht freigegeben, auf keinem Gerät gestartet.
