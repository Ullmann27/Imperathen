# Fabrica R4: vorbereiteter nativer Zusatzjob

Stand 30.11.2026. Diese Wiederherstellungsänderung ist **nicht ausgeführt**. Die
lokale Ausführungsumgebung fiel vor Speicherung, Kompilierung und Ausführung des
Adapters aus. Die hier zusätzlich enthaltenen acht Python-Testmethoden sind
vorbereitet und müssen noch tatsächlich ausgeführt werden. Es gibt keinen neuen
nativen, APK-, Geräte-, Sicht- oder Releaseerfolg.

## Anlass und begrenzter Ablauf

Der bestehende lokale native Import wurde nach konkreter Speicherbereinigung
erneut durch SIGKILL beendet. Identische weitere Versuche wurden gestoppt. Der
zusätzliche manuelle Job verwendet den bereits vorhandenen GitLab-Runner und
dessen bestehende Infrastruktur. Er ersetzt weder ein Pflichtgate noch das
vollständige Produktionsrezept.

Der Adapter lädt eine private Instanz von canonical_source.py und bindet
ausschließlich darin den festen GitHub-Ref
refs/heads/integration/aeterna-resume-r4-20261130. Der ältere kanonische Ref und
die bereits laufende 033c143c-Prüfung bleiben unverändert. Es gibt keinen
Ref-Override über Umgebungsvariablen. checkout_fresh und source_receipt prüfen
den echten frischen GitHub-Commit, Tree, versionierte Bytes und Controller-
Werkzeuggleichheit. Der tatsächliche GitLab-Steuercommit bleibt gesondert
protokolliert. Identische Trees ersetzen keine identischen Commits.

Der vorhandene Materialisierer prüft alle elf Originale: die historische exakt
gepinnte Taberna, Fabrica R4 und die neun wiederverwendbaren R4-Teile. Die originale
Godot-Installation wird ausschließlich mit der bestehenden Engine-Komponente
gestartet und erneut bytegeprüft. Der unvollständige Android-Toolchainstatus wird
nicht in einen vollständigen umbenannt; SDK, JDK, Templates und Signierung werden
für diese native Teilprüfung nicht gebraucht.

Eine frische kleine Fixture übernimmt die unveränderten Produktionsskripte,
Originalressourcen und beide nativen Tests. Der vorhandene Baker wird unverändert
ausgeführt. Danach müssen sowohl fabrica_r4_runtime_test.gd als auch
authored_workplace_bellows_test.gd tatsächlich bestehen. Exitcode null genügt
nicht: Der bestehende Fehlerausdruck aus check_prototype.py, Erfolgsmarker und
die tatsächlichen JSON-Ergebnisse sind verpflichtend. Alle originalen Logs
bleiben erhalten. Input- und Enginebytes sowie der GitHub-Ref werden danach
erneut geprüft.

## Noch erforderliche Integration

Die Ausgangsbasis bb86f919f034fb6677640c509e6153ed22661456 enthält die gesicherten
R4-Originalteile und die geprüfte Blender-Korrektur. Die R4-Materialisierer- und
Runtimeänderungen sowie der neue Live-Blasebalgtest müssen erst vollständig
wiederhergestellt und gemeinsam auf dem festen Produktref veröffentlicht werden.
Ein Start vorher bricht bei den fehlenden Voraussetzungen ab; es gibt keinen
stillen R3-Ersatz und kein optionales Auslassen des zweiten Tests.

Die isolierte Recovery-Branch ist nur eine überprüfbare Quellsicherung. Der Job
wird erst nach gemeinsamer Quellprüfung ausdrücklich auf einem erlaubten
GitLab-Integrationszweig gestartet. Die bestehenden Rootjobs, ihre Abhängigkeiten,
Signatur- und strengen Bewegungsprüfungen bleiben unverändert. Keine neue APK,
kein Download, keine Rechte-/Tarifänderung und kein Merge nach main entstehen
durch diese Änderung.
