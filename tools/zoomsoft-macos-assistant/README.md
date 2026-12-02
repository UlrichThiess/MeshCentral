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

Version **1.10** fragt den Status der Bildschirmaufnahme regelmäßig in einem
jeweils frischen Prozess derselben signierten App ab. So wird die Anzeige nicht
aus dem zwischengespeicherten Status des Hauptprozesses gespeist. Die Abfrage ist
rein lesend und läuft auch, während die Systemeinstellungen im Vordergrund sind.

Dateiübertragung hat einen **Systemeinstellungen …**-Button ohne Ein-/Aus-Status.
Der bisherige Ordnerzugriff konnte den Schalter „Festplattenvollzugriff“ nicht
verlässlich abbilden. Die missverständliche Anzeige und die hierfür verwendete
Ordnerprüfung sind entfernt. Der Button öffnet die Freigabe direkt.

Version **1.10** registriert die App beim ersten bewussten Einschalten der
Bildschirmaufnahme wieder automatisch über `CGRequestScreenCaptureAccess()`.
Damit entfällt das manuelle Hinzufügen über „+“. macOS kann dabei einmalig seinen
Freigabedialog zeigen. Auch „Nicht erlauben“ lässt den Listeneintrag bestehen;
die Freigabe bleibt dann ausgeschaltet. Ein eigener Hinweisdialog erscheint nicht.
Bedienung öffnet ihre Einstellungsseite weiterhin bei Ein und Aus direkt.

Weder App-Start noch Statusaktualisierung fordern Freigaben an oder öffnen die
Systemeinstellungen. Der eingebettete Agent stellt beim Verbindungsstart keine
eigenen Freigabeanfragen mehr.

Der in Version 1.3 korrigierte Name **Fernwartung | ZOOMsoft GmbH** bleibt erhalten.
Die Oberfläche bietet zwei Schalter und den Dateiübertragungsbutton. Die Bundle-ID
bleibt ebenfalls erhalten, damit Geräteidentität und Freigaben weiter zugeordnet
werden können.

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
  --ausgabe "$HOME/Downloads/ZOOMsoft-Fernwartung-Ergebnis-1.10"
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
~/Downloads/ZOOMsoft-Fernwartung-Ergebnis-1.10/Fernwartung-ZOOMsoft-GmbH.dmg
```

Zusätzlich entstehen eine SHA-256-Prüfsumme und ein Erstellungsbericht. Die
macOS-Mindestversion je Architektur wird aus dem verwendeten Agenten übernommen;
bei der bisherigen Vorlage sind dies Intel macOS 15 und Apple Silicon macOS 26.

Ein Abgleich über `Server-aktualisieren.command` ist für diesen Client nicht
erforderlich: Er startet als temporärer Agent mit deaktiviertem Austausch seiner
ausführbaren Datei. Das JavaScript-Modul für Fernsteuerung kommt weiterhin von
deinem MeshCentral-Server.

## Freigaben und Daten

| Funktion | Geöffnete Seite unter Datenschutz & Sicherheit | Anzeige |
| --- | --- | --- |
| Bildschirmaufnahme | Bildschirmaufnahme | Frische öffentliche macOS-Statusabfrage, normalerweise alle zwei Sekunden |
| Bedienung | Bedienungshilfen | Öffentliche macOS-Statusabfrage |
| Dateiübertragung | Festplattenvollzugriff | Einstellungsbutton ohne Ein-/Aus-Status |

Die Bildschirmaufnahme wird über einen internen Aufruf desselben ausführbaren
Programms mit `--screen-permission-status` geprüft. Dieser Modus ruft nur
`CGPreflightScreenCaptureAccess()` auf und beendet sich sofort wieder. Er startet
keine Oberfläche oder Agentensitzung, nimmt keinen Bildschirm auf, liest keine
Dateien und fordert keine Freigabe an. Das signierte Programm bleibt dasselbe;
es gibt keine zweite Bundle-ID oder separat zu erlaubende Hilfs-App.

Die Statusabfrage läuft außerhalb des UI-Threads. Jeweils nur eine Abfrage ist
aktiv. Unvollständige, ungültige oder erfolglose Antworten werden als „Prüfen“
angezeigt. Der Prozess begrenzt seine Laufzeit selbst; ein zusätzlicher
Zeitwächter beendet hängende Abfragen. Beim Beenden der App wird eine laufende
Statusabfrage gestoppt. Tests mit wechselnden Fixture-Ergebnissen prüfen den
Wechsel Ein → Aus → Ein und die Behandlung von Fehlern und Zeitüberschreitungen.

Beim ersten Einschalten der Bildschirmaufnahme ohne bestätigte Freigabe ruft
die Oberfläche `CGRequestScreenCaptureAccess()` auf. Diese Anfrage trägt die App
in macOS ein und kann den systemeigenen Dialog anzeigen. Der Kunde kann dort
„Systemeinstellungen öffnen“ wählen und die App freigeben. Auch beim Ablehnen
bleibt der Eintrag ausgeschaltet bestehen; er muss nicht manuell angelegt werden.
Neben dem macOS-Dialog öffnet die App kein konkurrierendes Einstellungsfenster.

Die Anfrage ist auf einen bewussten Einschaltklick und einmal pro App-Sitzung
begrenzt. Sie funktioniert auch dann, wenn die erste Statusabfrage noch nicht
abgeschlossen ist. Eine bereits bestätigte Freigabe sowie weitere Klicks und
das Ausschalten öffnen die Einstellungsseite direkt. Wenn der native Aufruf eine
inzwischen erteilte Freigabe bestätigt, geht es ebenfalls direkt dorthin.
Bedienung öffnet bei jeder Betätigung sofort ihre Einstellungsseite.

Die drei Freigabelisten werden von macOS unabhängig verwaltet. Die App fordert
beim Start keine Bildschirmfreigabe an. Die automatische Registrierung wird erst
durch den bewussten Einschaltklick ausgelöst. Es gibt keinen zusätzlichen eigenen
Hinweisdialog und keinen automatisierten Eingriff in die Systemeinstellungen.

Die eigentliche Berechtigung wird in den Systemeinstellungen geändert. Eine
Änderung kann für bereits laufende Bildschirmprozesse einen App-Neustart erfordern,
auch wenn die Statusanzeige schon den neu abgefragten Wert zeigt. Die App setzt
keine Berechtigungen mit `tccutil` zurück und erteilt sich keine Rechte selbst.

Für Festplattenvollzugriff gibt es keine zuverlässige allgemeine öffentliche
Statusabfrage. Deshalb behauptet der Dateiübertragungsbutton weder „Ein“ noch
„Aus“. Die frühere Prüfung von Schreibtisch, Dokumenten und Downloads ist
vollständig entfernt. Der Button öffnet ausschließlich die Einstellungen;
Dateien und geschützte Ordner werden erst bei einer tatsächlichen Übertragung
vom Agenten verwendet. Die Dateiübertragung erfolgt weiterhin über den Dateien-Tab
von MeshCentral. Der Client installiert keinen zusätzlichen Übertragungsdienst.

Falls macOS ein manuelles Hinzufügen in einer Freigabeliste erfordert, kann die
App dort über **+** aus „Programme“ gewählt werden.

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
| `agent_freigaben.py` | Abgrenzung der Agent-Startabfrage und Verlagerung der Freigabeanfragen in die UI |
| `Verbindungsstatus.h` | Erkennung der Verbindungs- und Fehlermeldungen |
| `Sitzungswaechter.c` | Bildschirmprozess, Agent, Elternüberwachung und Aufräumen der Sitzung |
| `DMGHintergrund.m` | Deutscher DMG-Hintergrund mit Logo und Pfeil |
| `erstellen.py` | Konfiguration, Universal-Build, Signatur, DMG-Ansicht und Notarisierung |
| `test_assistant.py` | Prozess- und Konfigurationstests ohne Netzwerk oder Installation |
| `test_oberflaeche.m` | Native Schalter-, Button- und Systemeinstellungsprüfungen mit Testdaten |
| `test_statusprobe.m` | Frische Abfrageprozesse, Wechsel Ein/Aus, Fehler, Timeout und echter lesender Helper-Modus |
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

**Für Version 1.10 auf deinem Mac erforderlich:** Apple-Signierung und Notarisierung
sowie der vollständige Funktionstest mit den echten macOS-Freigaben und dem realen
Agenten. Automatische Tests mit simulierten Freigaben ersetzen diesen Test nicht.

Vor dem Kundeneinsatz auf einem Test-Mac prüfen:

1. DMG öffnen: Logo, Anleitung und beide Symbole prüfen; App nach Programme ziehen.
2. App öffnen: auf dem Server muss der temporäre Client erscheinen.
3. App-Start und Reaktivierung dürfen keine Freigabe anfordern und keine
   Systemeinstellungen öffnen. Bildschirmaufnahme bei zuvor entfernter App
   einschalten: macOS muss die App automatisch in seine Freigabeliste aufnehmen.
   Den Systemdialog einmal ablehnen und den ausgeschalteten Listeneintrag prüfen.
   Ein weiterer Einschaltklick muss direkt die Systemeinstellungen öffnen.
   Danach den macOS-Schalter Ein → Aus → Ein ändern: Die Anzeige muss ohne
   App-Neustart nachziehen. Bedienung in beiden Richtungen prüfen.
   Dateiübertragung zeigt weiterhin den Einstellungsbutton für Festplattenvollzugriff.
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
- [Apple DTS zu Statusabfrage und Freigabeanfrage](https://developer.apple.com/forums/thread/839069?answerId=898801022)
- [Bildschirmfreigabe und manuelles Hinzufügen einer App](https://support.apple.com/guide/mac-help/mchld6aa7d23/mac)
- [Apple DTS zur fehlenden allgemeinen FDA-Statusabfrage](https://developer.apple.com/forums/thread/835851)
