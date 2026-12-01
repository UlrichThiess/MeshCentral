# Fernwartung | ZOOMsoft GmbH – macOS

Dieser separate native macOS-Client verwendet den temporären `connect`-Modus des
MeshAgent. Beim Öffnen der App beginnt die Verbindung zum MeshCentral-Server aus
der Paketvorlage. Die Verbindung bleibt während der App-Laufzeit bestehen und
wird nach Netzunterbrechungen vom Agenten erneut aufgebaut.

Fenster schließen, „Fernwartung beenden“ oder ⌘Q beendet die Sitzung. Minimieren
oder ein Wechsel zu einer anderen App lässt sie weiterlaufen. Ein eigener
Sitzungswächter stoppt den Agenten und seine Prozessgruppe auch dann, wenn der
App-Prozess abstürzt oder sofort beendet wird.

Die App startet vor der Serververbindung zusätzlich den Bildschirmprozess
des Agenten (`-kvmagent`) in der angemeldeten GUI-Sitzung. Er gehört zur App-Sitzung
und wird mit ihr beendet. Ein bereits erreichbarer Bildschirmprozess desselben
Benutzers wird mitbenutzt und beim Schließen der App nicht beendet. Ein verwaister
Socket wird vor dem Start entfernt; fremde Dateien werden nicht überschrieben.

Die Statusanzeige liest Agentenausgaben sofort und erkennt die bestätigte
Verbindung auch ohne die optionale Debugmeldung „Authentication Complete…“.

Version **1.5** überlässt die erste Nachfrage für Bildschirmaufnahme und Bedienung
dem macOS-Dialog. Die App öffnet daneben kein Einstellungsfenster. Nur der Klick
auf **Systemeinstellungen öffnen** im Hinweis führt zu den Einstellungen.
Dateiübertragung erhält einen eigenen Hinweis mit derselben Schaltfläche und
**Abbrechen**. Beim Wunsch, eine aktive Freigabe auszuschalten, erklärt ein
Hinweis den erforderlichen manuellen Entzug in macOS.

Weder App-Start noch Statusaktualisierung öffnen die Systemeinstellungen. Der
eingebettete Agent stellt beim Verbindungsstart keine eigenen Freigabeanfragen
mehr. „App im Finder zeigen“ hilft, die laufende App zum Festplattenvollzugriff
hinzuzufügen.

Der in Version 1.3 korrigierte Name **Fernwartung | ZOOMsoft GmbH** und die drei
Schalter bleiben erhalten. Die Bundle-ID bleibt ebenfalls erhalten, damit
Geräteidentität und Freigaben weiter zugeordnet werden können.

Das Sitzungsprotokoll bleibt entfernt. Eine vorhandene `sitzung.log` aus Version
1.1 wird weiterhin beim nächsten Sitzungsstart gelöscht.

Der Kunde erhält eine DMG mit:

- **Fernwartung | ZOOMsoft GmbH.app**
- einer Verknüpfung zu **Programme**
- einem deutschen Hintergrund: **Ziehen Sie die App in „Programme“.**

Nach dem Kopieren startet der Kunde die App aus „Programme“. Für den Betrieb
werden keine PKGs, Startdienste, Anmeldeobjekte oder Deinstallationsprogramme
eingerichtet. Die App arbeitet mit den Rechten des angemeldeten Benutzers.

## Erstellen

Im bereits geklonten Fork den Branch aktualisieren:

```bash
git switch zoomsoft/macos-fernwartung
git pull --ff-only
```

Aus dem Repository-Stamm auf dem Mac ausführen:

```bash
bash tools/zoomsoft-macos-assistant/Erstellen.command \
  --ausgabe "$HOME/Downloads/ZOOMsoft-Fernwartung-Ergebnis-1.5"
```

Bei einem weiteren Build einen neuen Ausgabeordner angeben. Standardvorlage ist
die bereits vorhandene Datei `~/Downloads/MeshAgent-Fernwartung-signed.pkg`.
Sie wird ausschließlich zum Auslesen des Universal-Agenten und der Verbindung
zu deinem Server und deiner Gerätegruppe verwendet.

Alternativ können Agent und Konfiguration direkt angegeben werden:

```bash
bash tools/zoomsoft-macos-assistant/Erstellen.command \
  --agent "/Pfad/zum/meshagent" \
  --konfiguration "/Pfad/zur/meshagent.msh" \
  --ausgabe "$HOME/Downloads/ZOOMsoft-Fernwartung-Ergebnis-2"
```

Benötigt werden macOS mit angemeldeter Finder-Sitzung, Xcode-Werkzeuge, Python 3,
dein vorhandenes **Developer ID Application**-Zertifikat und das funktionierende
Notarisierungsprofil **meshcentral-notary**. Beim Einrichten der DMG-Ansicht kann
macOS die Erlaubnis zum Steuern des Finders abfragen.

Das Skript kompiliert App und Sitzungswächter für Intel und Apple Silicon, übernimmt
das Logo aus dem benachbarten Verzeichnis `zoomsoft-macos`, signiert alle
ausführbaren Dateien und notarisiert App und DMG. Auch die kopierte App enthält
ein angeheftetes Notarisierungsticket für den Offline-Start.

Ergebnis:

```text
~/Downloads/ZOOMsoft-Fernwartung-Ergebnis-1.5/Fernwartung-ZOOMsoft-GmbH.dmg
```

Zusätzlich entstehen eine SHA-256-Prüfsumme und ein Erstellungsbericht. Die
macOS-Mindestversion je Architektur wird aus dem verwendeten Agenten übernommen;
bei der bisherigen Vorlage sind dies Intel macOS 15 und Apple Silicon macOS 26.

Ein Abgleich über `Server-aktualisieren.command` ist für diesen Client nicht
erforderlich: Er startet als temporärer Agent mit deaktiviertem Austausch seiner
ausführbaren Datei. Das JavaScript-Modul für Fernsteuerung kommt weiterhin von
deinem MeshCentral-Server.

## Freigaben und Daten

| Schalter | Geöffnete Seite unter Datenschutz & Sicherheit | Statusanzeige |
| --- | --- | --- |
| Bildschirmaufnahme | Bildschirmaufnahme | Öffentliche macOS-Statusabfrage |
| Bedienung | Bedienungshilfen | Öffentliche macOS-Statusabfrage |
| Dateiübertragung | Festplattenvollzugriff | Geprüfter Lese-/Schreibzugriff auf vorhandene Standardordner: Schreibtisch, Dokumente, Downloads |

Beim ersten Einschalten von Bildschirmaufnahme oder Bedienung wird ausschließlich
die macOS-Freigabenachfrage angefordert. Die App öffnet keine Einstellungsseite
zusätzlich zum Systemdialog. Dort entscheidet der Benutzer zwischen dem Öffnen
der Systemeinstellungen und der Ablehnung. Falls macOS nach einer früheren
Ablehnung keinen Hinweis mehr zeigt, öffnet ein erneutes Einschalten einen
eigenen Hinweis mit einem ausdrücklich zu bestätigenden Einstellungszugang.

Für Dateiübertragung wird sofort ein eigener Hinweis gezeigt. **Abbrechen**
öffnet keine Einstellungen und beginnt keine neue Ordnerprüfung. Erst
**Systemeinstellungen öffnen** führt zum Festplattenvollzugriff und erlaubt die
anschließende Zugriffsprüfung in dieser App-Sitzung.

Öffentliche App-APIs stellen kein direktes Ein-/Ausschalten dieser macOS-Freigaben
bereit. `tccutil reset` könnte die gespeicherte Entscheidung entfernen, entspricht
aber keinem normalen Ausschalten des Systemschalters und wird von dieser App
nicht aufgerufen. Beim Ausschalten einer aktiven Freigabe erklärt ein eigener
Hinweis den manuellen Entzug. **Abbrechen** lässt alles unverändert; erst
**Systemeinstellungen öffnen** öffnet die betreffende Seite. Solange die Freigabe
in macOS aktiv ist, zeigt der Schalter weiterhin „Ein“. Nach der Rückkehr zur App
werden die Anzeigen aktualisiert. macOS kann einen Neustart der App verlangen,
bevor eine Änderung für den laufenden Prozess gilt.

**Die App fehlt beim Festplattenvollzugriff:** In den Systemeinstellungen unter
„Datenschutz & Sicherheit > Festplattenvollzugriff“ auf **+** klicken und die
App **Fernwartung | ZOOMsoft GmbH.app** aus „Programme“ hinzufügen. Alternativ die
App aus Finder in die Liste ziehen. **App im Finder zeigen** markiert genau die
laufende App; es öffnet keine Systemeinstellungen. Die App fügt sich nicht selbst
zur Freigabeliste hinzu und erteilt sich keine Rechte.

Für Festplattenvollzugriff stellt Apple keine allgemeine, zuverlässige öffentliche
Statusabfrage bereit. Deshalb prüft der Client die für normale Dateiübertragung
relevanten Standardordner. Die Prüfung beginnt erst, nachdem der Benutzer den
Dateiübertragungsschalter in der aktuellen App-Sitzung eingeschaltet hat; vorher
steht dort „Prüfen“. Eine in Version 1.3 gespeicherte Anforderung löst bei einem
neuen App-Start keine automatische Ordnerprüfung mehr aus. Die App öffnet die
Ordner kurz, ohne Inhalte aufzulisten, Dateien zu lesen
oder etwas zu verändern. Falls kein verlässliches Ergebnis möglich ist, bleibt
„Prüfen“ sichtbar. macOS kann bei der ersten Prüfung einzelne Ordnerfreigaben
abfragen, wenn kein Festplattenvollzugriff besteht.

„Ein“ bei Dateiübertragung bestätigt den Zugriff auf diese Standardordner, nicht
auf sämtliche Dateien des Macs. Netzwerkvolumes, Wechselmedien und weitere
geschützte Daten können zusätzliche Freigaben oder Rechte erfordern. Ohne
Festplattenvollzugriff bleiben Übertragungen in anderweitig zugänglichen Ordnern
möglich. Die eigentliche Dateiübertragung erfolgt weiterhin über den Dateien-Tab
von MeshCentral; die App installiert keinen zusätzlichen Übertragungsdienst.

Die Freigaben müssen die jeweiligen Benutzer selbst bestätigen. Apple-eigene
Dialoge folgen der Systemsprache; die eigene Oberfläche ist Deutsch.

**Aktualisieren von 1.2:** Die alte App zuerst beenden und
`Ferwartung | ZOOMsoft GmbH.app` aus „Programme“ entfernen. Danach die neue
`Fernwartung | ZOOMsoft GmbH.app` aus der DMG nach „Programme“ ziehen. Durch den
geänderten Dateinamen würde Finder die alte App sonst nicht ersetzen. Das
persönliche Datenverzeichnis und die Freigaben nicht löschen.

Verbindungseinstellungen und Agentdaten liegen getrennt von der signierten App
unter `~/Library/Application Support/de.zoomsoft.fernwartung.assistant/`. Sie
enthalten die eigene Geräteidentität dieses Clients und ermöglichen erneute
Verbindungen. Bei geschlossener App läuft dort kein Dienst. Zum vollständigen
Entfernen können die App und dieses persönliche Datenverzeichnis gelöscht werden.

Der temporäre Client hat eine eigene Bundle-ID und eine eigene Geräteidentität.
Ein bisher dauerhaft installierter Agent ist eine separate Verbindung; für den
Abschalttest muss dieser unabhängig beendet sein.

## Quellen und Prüfstand

| Datei | Aufgabe |
| --- | --- |
| `Assistant.m` | Native Oberfläche, Freigaben und App-Lebenszyklus |
| `Dateizugriff.h` | Konservative Zugriffsprüfung für die Standardordner |
| `agent_freigaben.py` | Abgrenzung der Agent-Startabfrage und Verlagerung der Freigabeanfragen in die UI |
| `Verbindungsstatus.h` | Erkennung der Verbindungs- und Fehlermeldungen |
| `Sitzungswaechter.c` | Bildschirmprozess, Agent, Elternüberwachung und Aufräumen der Sitzung |
| `DMGHintergrund.m` | Deutscher DMG-Hintergrund mit Logo und Pfeil |
| `erstellen.py` | Konfiguration, Universal-Build, Signatur, DMG-Ansicht und Notarisierung |
| `test_assistant.py` | Prozess- und Konfigurationstests ohne Netzwerk oder Installation |
| `test_oberflaeche.m` | Native Schalter-, Status- und Systemeinstellungsprüfungen mit Testdaten |
| `test_agent_freigaben_macos.py` | Ausführbarer Test der Agent-Anpassung mit harmlosen Universal-Mach-O-Fixtures |
| `Pruefen.command` | Universal-Kompilierung, Tests und Fenster-/DMG-Vorschau ohne Signatur |

Die Prozessprüfungen starten echte isolierte Testprogramme. Sie prüfen das Ende
von Agent und Kindprozess bei geschlossenem Steuerkanal, abgebrochenem Elternprozess,
beendetem Wächter und unerwartetem Agent-Ende. Auch ein Agent, der das reguläre
Stoppsignal ignoriert, wird beendet. Eine zweite Instanz übernimmt keine aktive
Sitzung; fremde Prozesse bleiben aktiv. Update- und Dienstparameter aus der
Vorlage werden nicht in die portable Konfiguration übernommen.

Zusätzlich prüfen sie den Start des Bildschirmprozesses vor der Serververbindung,
Abbruch und Fehler während seines Starts, sein unerwartetes Ende, die Mitbenutzung
eines vorhandenen Listeners und den Umgang mit verwaisten oder ersetzten Sockets.
Die Statusprüfungen verwenden den produktiven Parser mit Verbindungs-, Retry- und
Fehlerausgaben; kurze Statusausgaben müssen während einer laufenden Sitzung
ankommen, ohne ein Sitzungsprotokoll aufzuzeichnen.

Auf Linux und macOS ausführbar, ohne Installation und ohne Serververbindung:

```bash
python3 tools/zoomsoft-macos-assistant/test_assistant.py
```

In Umgebungen, die lokale Unix-Sockets verbieten, werden die darauf angewiesenen
Tests mit Begründung übersprungen. Alle Test-Sockets verwenden ein eigenes
temporäres Verzeichnis; der echte Bildschirmkanal des Benutzers bleibt unberührt.

Die GitHub-Actions-Prüfung `ZOOMsoft macOS client` kompiliert Oberfläche,
Sitzungswächter und DMG-Hintergrund für Intel und Apple Silicon. Sie prüft die
Schalter und Statuswechsel mit Testdaten, die Routen zu den Systemeinstellungen
und die Prozesslebensdauer. Fenster und DMG-Hintergrund werden als PNG gerendert.
Es werden keine echten Freigaben angefordert, keine privaten TCC-Datenbanken
ausgelesen und keine Verbindung zu einem Server aufgebaut.

Auf dem Mac lokal ausführbar:

```bash
bash tools/zoomsoft-macos-assistant/Pruefen.command
```

**Für Version 1.5 auf deinem Mac erforderlich:** Apple-Signierung und Notarisierung
sowie der vollständige Funktionstest mit den echten macOS-Freigaben und dem realen
Agenten. Automatische Tests mit simulierten Freigaben ersetzen diesen Test nicht.

Vor dem Kundeneinsatz auf einem Test-Mac prüfen:

1. DMG öffnen: Logo, Anleitung und beide Symbole prüfen; App nach Programme ziehen.
2. App öffnen: auf dem Server muss der temporäre Client erscheinen.
3. App-Start und Reaktivierung dürfen die Systemeinstellungen nicht öffnen.
   Schalter einschalten: neben dem macOS-Hinweis darf kein Einstellungsfenster
   erscheinen. Dateiübertragung zunächst abbrechen, anschließend bestätigen;
   nur die Bestätigung darf Einstellungen öffnen. Dasselbe für Hinweise zum
   Ausschalten aktiver Freigaben prüfen.
   Wenn die App beim Festplattenvollzugriff fehlt: mit + hinzufügen; der
   Finder-Hilfeknopf muss die laufende App markieren.
4. Bildschirmaufnahme, Bedienung und Dateizugriff erlauben, gegebenenfalls App neu starten.
   Bildschirm, Maus, Tastatur und Dateiübertragungen aus Schreibtisch, Dokumenten
   und Downloads sowie Wiederverbindung nach Netzunterbrechung testen. Freigaben
   auch entziehen und die Statusanzeigen prüfen.
5. Fenster schließen: Sitzung und Serververbindung müssen enden.
6. Mit ⌘Q und „Sofort beenden“ wiederholen; anschließend darf kein Prozess dieser Sitzung laufen.
7. App erneut öffnen und nach einem Mac-Neustart prüfen: Verbindung entsteht erst beim Öffnen.

## Technische Grundlagen

Die unveränderte Agentvorlage ruft in `MeshAgent_Create` zunächst
`kvm_check_permission` auf. Diese Routine fordert Bildschirm- und Bedienungsrechte
an und öffnet bei fehlendem Festplattenvollzugriff die Systemeinstellungen,
unabhängig von den Schaltern der App.

Der Builder ersetzt deshalb ausschließlich den Einstieg dieser Routine in der
**kopierten** Universal-Datei durch eine Rückkehranweisung. Er erkennt sie über
die Mach-O-Funktionsgrenzen und die eindeutige Kombination ihrer drei
Freigabe-API-Aufrufe in Apples Disassemblierung. Beide Architekturen müssen
eindeutig erkennbar sein; andernfalls bricht die Erstellung vor der Änderung ab.
Die Originalvorlage bleibt erhalten. Der angepasste Agent wird anschließend
neu signiert und mit der App notarisiert; die Änderungen stehen im
Erstellungsbericht. Die eigentlichen macOS-Zugriffskontrollen beim Aufnehmen,
Bedienen und Übertragen bleiben wirksam.

Ein nativer Integrationstest verwendet eine kleine eigene Testbibliothek mit den
gleichen drei Funktionsnamen, die lediglich Aufrufe zählt. Vor der Anpassung
meldet die Fixture drei Aufrufe, danach keinen. Der Test verwendet keine echten
Freigabe-APIs und prüft auch den Umgang mit gestrippter Universal-Software und
die anschließende Codesignatur.

- [MeshAgent-Konsole und temporärer Modus](https://github.com/Ylianst/MeshAgent/blob/26846b1c7f0841d71938f6bebc96eef5a947d217/meshconsole/main.c)
- [Konfiguration, Update-Sperre und Verbindungsstatus](https://github.com/Ylianst/MeshAgent/blob/26846b1c7f0841d71938f6bebc96eef5a947d217/meshcore/agentcore.c)
- [macOS-Bildschirmprozess und Benutzer-Socket](https://github.com/Ylianst/MeshAgent/blob/26846b1c7f0841d71938f6bebc96eef5a947d217/meshcore/KVM/MacOS/mac_kvm.c)
- [Apples Paketierung von Mac-Software](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution)
- [Apples Notarisierungsablauf](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)
- [Dateizugriff und Festplattenvollzugriff](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox)
- [Automatische Startabfrage im Agenten](https://github.com/Ylianst/MeshAgent/blob/26846b1c7f0841d71938f6bebc96eef5a947d217/meshcore/KVM/MacOS/mac_kvm.c)
- [Apple DTS zur fehlenden allgemeinen FDA-Statusabfrage](https://developer.apple.com/forums/thread/835851)
