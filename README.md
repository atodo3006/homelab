# Homelab – Firmen-IT im Kleinen

Nachbau einer kleinen Firmen-IT auf einem eigenen Lab-Server: Virtualisierung, Firewall, Active Directory, DHCP, Gruppenrichtlinien, Fileserver, Druckerverteilung sowie ein Ticketsystem mit realistischen Support-Fällen.

**Status:** Projekt 1 (Windows-Firmennetz), Projekt 2 (Support-Alltag) und Projekt 3 (Netzwerk & Firewall) abgeschlossen, gemischte Support-Fälle zur Wiederholung
**Stand:** Dezember 2026

---

## Inhalt

- [Architektur](#architektur)
- [Systeme und IP-Plan](#systeme-und-ip-plan)
- [Umsetzung](#umsetzung)
- [Projekt 1b: Wiederholung ohne Anleitung](#projekt-1b-wiederholung-ohne-anleitung)
- [Projekt 2: Support-Alltag mit GLPI](#projekt-2-support-alltag-mit-glpi)
- [Projekt 3: Netzwerksegmentierung mit VLANs](#projekt-3-netzwerksegmentierung-mit-vlans)
- [Gemischte Support-Fälle](#gemischte-support-fälle-wiederholung-projekt-13)
- [Fehlersuche (Troubleshooting)](#fehlersuche-troubleshooting)
- [Eingesetzte Technologien](#eingesetzte-technologien)
- [Nächste Schritte](#nächste-schritte)

---

## Architektur

```
Internet
   │
Heimrouter
   │  Heimnetz
   └── Lab-Server (Proxmox VE)
          │
          ├── vmbr0 (virtueller Switch → Heimnetz)
          │      │
          │   OPNsense (Firewall/Router, Router-on-a-Stick)
          │   WAN:            DHCP vom Heimrouter
          │   LAN (Server):   10.10.10.1   (ohne VLAN-Tag)
          │   BUERO (VLAN 20): 10.10.20.1
          │   GAESTE (VLAN 30): 10.10.30.1
          │      │  Trunk
          └── vmbr1 (VLAN-fähiger virtueller Switch → abgeschottetes Lab)
                 │
                 ├── Server-Netz 10.10.10.0/24
                 │     ├── DC01    10.10.10.10  (AD, DNS, DHCP, Fileserver, Druckserver)
                 │     └── GLPI01  10.10.10.20  (Ubuntu Server, Ticketsystem GLPI)
                 ├── Büro-Netz 10.10.20.0/24 (VLAN 20)
                 │     └── PC01    DHCP über Relay von DC01  (Windows-11-Client)
                 └── Gäste-Netz 10.10.30.0/24 (VLAN 30)
                       └── Gastgeräte  DHCP und DNS von der OPNsense

Laptop im Heimnetz ──(WireGuard-VPN, UDP 51820)──► OPNsense WAN
   Tunnel-Netz 10.10.99.0/24 → Zugriff auf Server- und Büro-Netz
```

Das Lab ist vom Heimnetz getrennt und erreicht das Internet ausschließlich über die OPNsense (NAT). Innerhalb des Labs sind Server, Arbeitsplätze und Gäste in eigene VLANs segmentiert; der Verkehr zwischen den Netzen läuft über die Firewall.

---

## Systeme und IP-Plan

| System | Rolle | Betriebssystem | IP-Adresse | Netz |
|---|---|---|---|---|
| pve | Hypervisor | Proxmox VE | feste IP im Heimnetz | Heimnetz |
| opnsense (VM 100) | Firewall, Router, NAT | OPNsense | WAN: DHCP / LAN: 10.10.10.1 | beide |
| DC01 (VM 101) | Domain Controller, DNS, DHCP, Datei- und Druckserver | Windows Server 2025 | 10.10.10.10 (statisch) | Lab |
| PC01 (VM 102) | Arbeitsplatz-PC | Windows 11 Enterprise | DHCP (10.10.20.x) | Büro (VLAN 20) |
| GLPI01 (VM 103) | Ticketsystem (Apache, MariaDB, PHP, GLPI) | Ubuntu Server LTS | 10.10.10.20 (statisch, DNS-A-Eintrag) | Server |

**Domäne:** `lab.local` (NetBIOS: `LAB`)

| Netz | VLAN | Adressbereich | Gateway | DHCP-Bereich | DHCP-Server | DNS für Clients |
|---|---|---|---|---|---|---|
| Server | ohne Tag | 10.10.10.0/24 | 10.10.10.1 | 10.10.10.100–200 | DC01 | 10.10.10.10 |
| Büro | 20 | 10.10.20.0/24 | 10.10.20.1 | 10.10.20.100–200 | DC01 (über DHCP-Relay) | 10.10.10.10 |
| Gäste | 30 | 10.10.30.0/24 | 10.10.30.1 | 10.10.30.100–200 | OPNsense | 10.10.30.1 |

---

## Umsetzung

### 1. Virtualisierung (Proxmox VE)
- [x] Proxmox VE auf dediziertem Lab-Server installiert (AMD Ryzen 7, 32 GB RAM, SSD)
- [x] Update-Quellen auf No-Subscription-Repository umgestellt, System aktualisiert
- [x] Zwei virtuelle Switches: `vmbr0` (Heimnetz) und `vmbr1` (isoliertes Lab-Netz)
- [x] Standby/Ruhezustand am Host deaktiviert
- [x] Windows-VMs mit SATA und Intel E1000 (Treiber ohne Zusatzinstallation), UEFI und TPM 2.0 für Windows 11

### 2. Firewall (OPNsense)
- [x] VM mit zwei Netzwerkkarten: WAN (`vtnet0`) und LAN (`vtnet1`)
- [x] Eigenes Lab-Netz 10.10.10.0/24, Gateway 10.10.10.1
- [x] Internetzugang für das Lab per NAT
- [x] DHCP zunächst auf der Firewall, nach Aufbau des Domain Controllers deaktiviert

### 3. Active Directory (DC01)
- [x] Windows Server 2025 mit statischer IP und Servername vor dem Heraufstufen
- [x] Rolle Active Directory-Domänendienste installiert
- [x] Heraufstufung zum Domain Controller, neue Gesamtstruktur `lab.local`
- [x] DNS-Server mit Weiterleitung an die Firewall
- [x] OU-Struktur:

```
lab.local
└── LAB
    ├── Benutzer
    │   ├── Buchhaltung
    │   ├── Vertrieb
    │   └── IT
    ├── Gruppen
    └── Computer
```

- [x] 5 Testbenutzer nach Namensschema `v.nachname`
- [x] Persönliches Admin-Konto (getrennt vom eingebauten Administrator) in der Gruppe Domänen-Admins
- [x] Globale Sicherheitsgruppen `GG_Buchhaltung`, `GG_Vertrieb`, `GG_IT`
- [x] Standard-Container für neue Computer per `redircmp` auf `LAB\Computer` umgeleitet

### 4. DHCP (DC01)
- [x] DHCP-Rolle installiert und im Active Directory autorisiert
- [x] Bereich 10.10.10.100–200 mit Optionen: Router (003), DNS-Server (006), Domänenname (015)
- [x] DHCP-Reservierung für PC01, getestet mit `ipconfig /release` und `/renew`

### 5. Client (PC01)
- [x] Windows 11 Enterprise mit UEFI und TPM 2.0
- [x] Prüfung: IP, Gateway und DNS kommen vom Domain Controller
- [x] Domänenbeitritt zu `lab.local`, Computerobjekt in `LAB\Computer`
- [x] Anmeldung mit Domänenbenutzer

### 6. Gruppenrichtlinien (GPOs)

| GPO | Verknüpft mit | Inhalt |
|---|---|---|
| Default Domain Policy | Domäne | Kennwort min. 10 Zeichen, Komplexität, Kontosperrung nach 5 Fehlversuchen (15 Min.) |
| Benutzer - Bildschirmsperre | OU Benutzer | Bildschirmschoner nach 10 Minuten mit Kennwortschutz |
| Benutzer - Netzlaufwerk | OU Benutzer | Laufwerk `S:` → `\\DC01\Daten` (Group Policy Preferences) |
| Buchhaltung - Drucker | OU Buchhaltung | Freigegebener Drucker `\\DC01\Drucker-Buchhaltung` als Standarddrucker |

- [x] Geprüft mit `gpupdate /force` und `gpresult /r`

### 7. Fileserver und Berechtigungen
- [x] Freigabe `\\DC01\Daten` mit Unterordnern je Abteilung
- [x] Freigabeberechtigungen offen, Zugriffssteuerung ausschließlich über NTFS
- [x] NTFS: Vererbung je Abteilungsordner deaktiviert, nur die zugehörige Gruppe mit „Ändern“
- [x] Test: Benutzer der Buchhaltung hat nur Zugriff auf den Ordner Buchhaltung, alle anderen Ordner verweigert
- [x] Optional: zugriffsbasierte Aufzählung (fremde Ordner werden ausgeblendet)

### 8. Drucker
- [x] Druckserver-Freigabe auf DC01 (Übungsdrucker mit Treiber Generic / Text Only)
- [x] Verteilung per GPO nur an die Buchhaltung
- [x] Test: Drucker entfernt, nach erneuter Anmeldung automatisch wieder eingerichtet

### 9. Automatisierung mit PowerShell
- [x] Skript `Benutzer-anlegen.ps1`: legt neue Mitarbeiter aus einer CSV-Datei an
  - Anmeldename nach Schema `v.nachname`, Umlaute werden ersetzt (ü → ue)
  - Benutzer landet in der OU seiner Abteilung und in der passenden Gruppe `GG_<Abteilung>`
  - Startpasswort wird beim Ausführen abgefragt (nicht im Skript gespeichert), Passwortänderung bei der ersten Anmeldung erzwungen
  - Bereits vorhandene Benutzer werden übersprungen (mehrfaches Ausführen ohne Duplikate)
- [x] CSV-Format:

```
Vorname;Nachname;Abteilung
Julia;Mayer;Buchhaltung
```

---

## Projekt 1b: Wiederholung ohne Anleitung

Zur Überprüfung des Verständnisses wurden zwei Erweiterungen eigenständig umgesetzt (nur mit gezielten Hinweisen bei der Fehlersuche).

### Übung 1: Neue Abteilung „Verkauf“
- [x] OU `LAB\Benutzer\Verkauf` und Sicherheitsgruppe `GG_Verkauf`
- [x] Benutzer manuell angelegt sowie ein weiterer Benutzer per PowerShell-Skript (CSV angepasst)
- [x] Abteilungsordner `C:\Daten\Verkauf` mit eigenen NTFS-Rechten (Vererbung deaktiviert)
- [x] Eigener Drucker `Drucker-Verkauf`, per GPO nur an die OU Verkauf verteilt
- [x] Konto gesperrt und per PowerShell (`Unlock-ADAccount`) entsperrt
- [x] Test: Benutzer sieht Laufwerk S:, öffnet nur den Ordner Verkauf, erhält nur den eigenen Drucker

### Übung 2: Gemeinsames Laufwerk G: mit abgestuften Rechten
- [x] Neuer Ordner `C:\Gemeinsam`, Freigabe `\\DC01\Gemeinsam`
- [x] Laufwerk `G: (Gemeinsam)` über die bestehende GPO „Benutzer - Netzlaufwerk“ (gleiches Zielpublikum wie S:)
- [x] Unterordner mit unterschiedlichen Rechten:

| Ordner | Ändern | Nur Lesen | Kein Zugriff |
|---|---|---|---|
| Allgemein | GG_IT | alle anderen Abteilungen | – |
| Projekte | GG_Vertrieb, GG_Verkauf | GG_Buchhaltung | GG_IT |

- [x] Alle Zugriffsfälle mit verschiedenen Benutzern getestet (Lesen, Schreiben, Zugriff verweigert)
- **Verbesserungen nach Review:**
  - Für „alle Mitarbeiter“ besser die eingebaute Gruppe **Domänen-Benutzer** statt jeder Abteilungsgruppe einzeln (neue Abteilungen sind automatisch berücksichtigt)
  - `GG_IT` von **Vollzugriff** auf **Ändern** reduziert (Least Privilege: Berechtigungen verwalten nur Administratoren)

---

## Projekt 2: Support-Alltag mit GLPI

Aufbau eines Ticketsystems, Anbindung an Active Directory und Bearbeitung realistischer Support-Fälle nach ITIL-Ablauf.

### 1. Linux-Server
- [x] Ubuntu Server (LTS) als VM mit statischer IP 10.10.10.20, DNS-Server = Domain Controller
- [x] Updates per `apt update && apt upgrade`, Verwaltung per **SSH** vom Windows-Client aus
- [x] DNS-A-Eintrag `glpi01.lab.local` manuell auf dem Domain Controller angelegt (Linux-Server mit fester IP registriert sich nicht selbst)

### 2. GLPI-Installation (LAMP-Stack)
- [x] Apache (Webserver), MariaDB (Datenbank), PHP inkl. benötigter Erweiterungen
- [x] Eigene Datenbank `glpi` mit eigenem Datenbankbenutzer, der nur auf diese Datenbank Rechte hat (Least Privilege)
- [x] GLPI 12 nach `/var/www/glpi`, Dateien dem Webserver-Benutzer `www-data` übergeben
- [x] Apache-VirtualHost mit DocumentRoot auf `/var/www/glpi/public` und Rewrite-Regeln
- [x] Absicherung nach der Installation: Standardpasswörter der vier Standardkonten geändert, `install/install.php` gelöscht
- [x] Lokales Super-Admin-Konto bleibt als Notfallkonto (Break-Glass) erhalten

### 3. Anbindung an Active Directory (LDAP)
- [x] Eigenes **Dienstkonto** `svc_glpi` in der OU `LAB\Dienstkonten` (Kennwort läuft nicht ab, nur Leserechte)
- [x] LDAP-Verzeichnis in GLPI: Server `dc01.lab.local`, BaseDN `OU=LAB,DC=lab,DC=local`, Login-Feld `samaccountname`
- [x] Domänenbenutzer melden sich mit ihrem Windows-Konto bei GLPI an; Konto wird beim ersten Login automatisch angelegt
- [ ] **Offener Sicherheitspunkt:** LDAP-Signierung auf dem DC für das Lab gelockert → durch **LDAPS** (Zertifikat aus eigener CA) ersetzen

### 4. Ticket-Organisation
- [x] Rollen: **Self-Service** (Mitarbeiter melden Tickets), **Technician** (IT-Mitarbeiterin bearbeitet Tickets)
- [x] ITIL-Kategorien: Hardware, Software, Netzwerk & Internet, Konto & Zugriff, Drucker
- [x] Ablauf je Ticket: Ticket erstellen → Techniker zuweisen → eingrenzen → Folgeaktion an Anwender → **Lösung mit Ursache** → Genehmigung durch Anwender → geschlossen

### 5. Fernwartung
GPO **Computer - Remotedesktop** an der OU `LAB\Computer` (Computerkonfiguration, gilt für alle Firmen-PCs):

| Methode | Einstellung per GPO | Verhalten |
|---|---|---|
| **Remotedesktop (RDP)**, Port 3389 | Remoteverbindungen erlauben + vordefinierte Firewall-Regel „Remotedesktop“ | Techniker meldet sich mit eigenem Konto an; angemeldeter Benutzer wird nach Rückfrage getrennt (Windows 11: nur eine Sitzung) |
| **Remoteunterstützung** (`msra /offerRA`) | „Remoteunterstützung anbieten“ mit Steuerung; Helfer: `GG_IT`, `Domänen-Admins` + Firewall-Regel „Remoteunterstützung“ | Techniker sieht den Bildschirm des angemeldeten Benutzers; Benutzer muss Zusehen und Steuerung jeweils bestätigen |

- [x] Erreichbarkeit geprüft mit `Test-NetConnection pc01 -Port 3389`
- [x] RDP-Verbindung vom Server auf den Client, Trennung der Benutzersitzung beobachtet
- [x] Remoteunterstützung mit Zustimmung des Benutzers inkl. Steuerung
- **Erkenntnisse:**
  - Vor einer RDP-Verbindung den Benutzer fragen (Sitzung wird getrennt); für gemeinsames Arbeiten Remoteunterstützung verwenden
  - Computer-Richtlinien sind nur in einem Terminal mit Administratorrechten sichtbar (`gpresult /r /scope computer`)
  - Vordefinierte Firewall-Regeln im GPO-Editor erscheinen erst, wenn das zugehörige Feature auf dem verwaltenden Server installiert ist (`Install-WindowsFeature Remote-Assistance`)

### 6. Support-Fälle
Die Fehler wurden per **Zufallsskript** auf dem Domain Controller eingebaut. Das Skript zeigt nur das Symptom und den betroffenen Benutzer an; die Ursache war vorab unbekannt und wurde erst nach der Lösung abgeglichen.

| Ticket (Symptom) | Ursache | Details |
|---|---|---|
| „Ich kann im Ordner Projekte keine Dateien speichern.“ | kein Fehler – Leserechte wie vorgesehen | Service Request statt Incident; Schreibrechte nur mit Freigabe der Abteilungsleitung |
| „Mein Drucker ist verschwunden.“ | Benutzer in falscher OU | [Fall 6](#fall-6-drucker-verschwunden-benutzer-in-falscher-ou) |
| „Ich kann den Ordner Vertrieb nicht mehr öffnen.“ | NTFS-Berechtigung der Gruppe entfernt | [Fall 7](#fall-7-abteilungsordner-nicht-sichtbar-ntfs-berechtigung-fehlt) |
| „Laufwerk G: funktioniert bei allen nicht mehr!“ | Freigabe umbenannt | [Fall 8](#fall-8-laufwerk-g-bei-allen-nicht-erreichbar-freigabe-umbenannt) |

---

## Projekt 3: Netzwerksegmentierung mit VLANs

Trennung von Servern, Arbeitsplätzen und Gästen in eigene Netze, Routing und Filterung über die Firewall.

### 1. VLANs (Router-on-a-Stick)
- [x] Virtueller Switch `vmbr1` in Proxmox VLAN-fähig (VLAN-aware) gemacht
- [x] In der OPNsense VLAN-Geräte mit Tag 20 (Büro) und 30 (Gäste) auf der LAN-Netzwerkkarte `vtnet1` angelegt und als Schnittstellen `BUERO` (10.10.20.1/24) und `GAESTE` (10.10.30.1/24) eingerichtet
- [x] Client-Zuordnung über den VLAN-Tag an der Netzwerkkarte der VM (entspricht einem Access-Port am Switch)
- [x] VLAN-Hardwarefilterung der VirtIO-Netzwerkkarte in der OPNsense deaktiviert (siehe Fall 16)

### 2. DHCP für mehrere Netze
- [x] Büro: zusätzlicher DHCP-Bereich `Buero` auf DC01 (Gateway 10.10.20.1, DNS 10.10.10.10)
- [x] **DHCP-Relay** in der OPNsense: leitet DHCP-Broadcasts aus dem Büro-VLAN gezielt an DC01 weiter; DC01 wählt den Bereich anhand der Relay-Adresse (10.10.20.1)
- [x] Gäste: DHCP und DNS direkt von der OPNsense (Dnsmasq/Unbound), **kein** Relay – Gäste erfahren nichts über interne Server

### 3. Firewall-Regeln
Die Regeln werden von oben nach unten geprüft, die erste passende Regel gilt. Alias `Private_Netze` = 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16.

**BUERO**

| # | Aktion | Ziel | Zweck |
|---|---|---|---|
| 1 | Erlauben (ICMP) | BUERO address | Ping zum Gateway für die Fehlersuche |
| 2 | Erlauben | LAN net (Server-Netz) | Anmeldung, DNS, Laufwerke, GLPI |
| 3 | Sperren | Private_Netze | kein Zugriff auf Gäste, Heimnetz, Proxmox, Firewall-Oberfläche |
| 4 | Erlauben | any | Internet |

**GAESTE**

| # | Aktion | Ziel | Zweck |
|---|---|---|---|
| 1 | Erlauben (TCP/UDP 53) | GAESTE address | DNS bei der Firewall |
| 2 | Sperren | Private_Netze | kein Zugriff auf interne Netze und Heimnetz |
| 3 | Erlauben | any | Internet |

- [x] Verwaltung von Firewall und Proxmox nur noch aus dem Server-Netz möglich
- [x] Tests mit `ping`, `nslookup` und `Test-NetConnection <ziel> -Port <port>` aus Büro- und Gäste-VLAN:

| Test | Büro | Gäste |
|---|---|---|
| Internet (`ping google.com`) | ✅ | ✅ |
| DC01 (10.10.10.10) | ✅ | ❌ |
| Interne Domäne (`nslookup dc01.lab.local`) | ✅ | ❌ |
| Heimnetz / Proxmox-Oberfläche | ❌ | ❌ |
| Firewall-Oberfläche (Port 443) | ❌ | ❌ |
| DNS bei der Firewall (Port 53) | – | ✅ |

### 4. Paketanalyse mit Wireshark
Mitschnitt auf dem Client im Büro-VLAN.

**DHCP (DORA)** – Filter `dhcp`, ausgelöst mit `ipconfig /release` und `/renew`:

| Paket | Quelle → Ziel | Beobachtung |
|---|---|---|
| Discover | 0.0.0.0 → 255.255.255.255 | Broadcast, der Client hat noch keine Adresse und kennt keinen DHCP-Server |
| Offer | **10.10.20.1** → Client | Absender ist das **DHCP-Relay** (OPNsense); im Paketinhalt steht als *DHCP Server Identifier* **10.10.10.10** (DC01) |
| Request | 0.0.0.0 → 255.255.255.255 | Client nimmt das Angebot an |
| ACK | 10.10.20.1 → Client | Bestätigung mit Subnetzmaske, Router 10.10.20.1, DNS 10.10.10.10, Domäne lab.local, Lease 8 Tage |

**DNS** – Filter `dns`, ausgelöst mit `nslookup`:
- Anfragen gehen an den DNS-Server 10.10.10.10; die gesuchte Adresse steht im Inhalt der Antwort (*Answers*), nicht in Quelle/Ziel des Pakets
- `nslookup` stellt zuerst eine **PTR**-Anfrage (Reverse Lookup des eigenen DNS-Servers, daher „Server: UnKnown“ ohne Reverse-Zone), dann **A** (IPv4) und **AAAA** (IPv6)
- Das per DHCP verteilte DNS-Suffix wird angehängt (`glpi01.lab.local.lab.local` → „No such name“); ein Punkt am Ende (`glpi01.lab.local.`) kennzeichnet einen vollständigen Namen

### 5. VPN mit WireGuard
- [x] WireGuard-Instanz auf der OPNsense: Port UDP 51820, Tunnel-Netz **10.10.99.0/24** (Firewall 10.10.99.1, Laptop 10.10.99.2)
- [x] Authentifizierung über **Schlüsselpaare**: öffentliche Schlüssel ausgetauscht, private Schlüssel verbleiben auf dem jeweiligen Gerät
- [x] Client-Konfiguration als **Split Tunnel**: nur Lab-Netze (Server, Büro, Tunnel) laufen durch das VPN, DNS = DC01
- [x] WAN: „Block private networks“/„Block bogon networks“ deaktiviert (WAN liegt im privaten Heimnetz), Regel UDP 51820 nur aus dem Heimnetz
- [x] Regeln für die WireGuard-Gruppe: Zugriff nur auf Server- und Büro-Netz (Gäste und Internet über VPN gesperrt)
- [x] Remotedesktop auf DC01 aktiviert (`fDenyTSConnections` per PowerShell) → Administration vom Laptop per VPN + RDP mit Domänenkonto
- **Erkenntnisse:**
  - Der Firewall-Live-View protokolliert standardmäßig nur blockierten Verkehr; für die Fehlersuche Logging an der eigenen Regel aktivieren
  - Ein erfolgreicher Handshake bedeutet nicht, dass alles erreichbar ist: Ping auf die Tunnel-Adresse der Firewall war ohne eigene Regel gesperrt
  - Die GPO für Remotedesktop gilt nur für die OU der Arbeitsplätze; Domain Controller liegen in einer eigenen OU

### 6. Netzwerk-Support-Fälle
Per Zufallsskript auf DC01 eingebaute DNS-/DHCP-Fehler (nur Symptom bekannt), gelöst nach der Checkliste „von unten nach oben“: IP-Konfiguration → Gateway → Server → Internet per IP → DNS intern → DNS extern.

| Ticket (Symptom) | Ursache | Details |
|---|---|---|
| „Ich komme nirgends mehr hin.“ | falsches Gateway in DHCP-Option 003 | [Fall 11](#fall-11-kein-zugriff-auf-internet-und-laufwerke-falsches-gateway-per-dhcp) |
| „Laufwerke gehen, aber keine Internetseite.“ | DNS-Rekursion auf DC01 deaktiviert | [Fall 12](#fall-12-webseiten-laden-nicht-laufwerke-funktionieren-dns-rekursion-deaktiviert) |
| „Internet geht, Laufwerke weg, Anmeldung langsam.“ | DNS 8.8.8.8 in DHCP-Option 006 | [Fall 13](#fall-13-internet-geht-laufwerke-weg-externer-dns-per-dhcp) |
| „Mein PC hat überhaupt kein Netzwerk mehr.“ | DHCP-Bereich inaktiv (plus Altfehler) | [Fall 15](#fall-15-kein-netzwerk-apipa-dhcp-bereich-inaktiv-mehrere-fehler-gleichzeitig) |

---

## Gemischte Support-Fälle (Wiederholung Projekt 1–3)

Zur Festigung wurden mit einem zweiten Zufallsskript Fehler aus allen bisherigen Bereichen eingebaut (AD, GPO, Fileserver, DNS, DHCP, GLPI). Das Skript zeigt nur das Ticket des Anwenders; jeder Fall wurde als Ticket in GLPI angelegt, eigenständig eingegrenzt, gelöst und mit Ursache dokumentiert.

| Ticket (Symptom) | Ursache | Details |
|---|---|---|
| „Im Büro bekommen PCs nach dem Neustart kein Netzwerk.“ | DHCP-Server in AD nicht autorisiert | [Fall 17](#fall-17-apipa-im-büro-dhcp-server-nicht-autorisiert) |
| „Internetseiten gehen nicht, GLPI und Laufwerke schon.“ | DNS-Weiterleitung zeigt ins Leere | [Fall 18](#fall-18-keine-internetseiten-dns-weiterleitung-falsch) |
| „Ich kann mich nicht mehr anmelden, Passwort stimmt.“ | Benutzerkonto abgelaufen | [Fall 19](#fall-19-anmeldung-nicht-möglich-konto-abgelaufen) |
| „Fernwartung per RDP auf PC01 geht nicht.“ | PC01 im Standard-Container „Computers“ | [Fall 20](#fall-20-rdp-auf-pc01-nicht-möglich-computer-im-falschen-container) |
| „Mein Abteilungsordner auf S: ist weg.“ | Benutzer nicht mehr in der Abteilungsgruppe | [Fall 21](#fall-21-abteilungsordner-fehlt-gruppenmitgliedschaft-entfernt) |

---

## Fehlersuche (Troubleshooting)

### Fall 1: Konto gesperrt
- **Symptom:** Benutzer kann sich nach mehreren Fehleingaben nicht anmelden.
- **Ursache:** Kontosperrungsrichtlinie (5 Fehlversuche).
- **Lösung:** Konto in „Active Directory-Benutzer und -Computer“ entsperrt, alternativ per PowerShell:
  ```powershell
  Search-ADAccount -LockedOut
  Unlock-ADAccount -Identity <benutzername>
  ```
- **Erkenntnis:** Kurze Verzögerung nach dem Entsperren ist normal; bei mehreren Domain Controllern kann die Replikation zusätzlich Zeit brauchen.

### Fall 2: Drucker per GPO erscheint nicht
- **Symptom:** Nach der Anmeldung nur „Microsoft Print to PDF“ sichtbar.
- **Eingrenzung:**
  1. `gpresult /r` → GPO „Buchhaltung - Drucker“ wird angewendet
  2. Manuelle Verbindung zu `\\DC01\Drucker-Buchhaltung` → funktioniert ohne Admin-Rechte (kein Treiberproblem)
  3. `Get-Printer` → Drucker ist installiert, die Einstellungen-App zeigt ihn nur verzögert
- **Gegenprobe:** Drucker mit `Remove-Printer` entfernt, neu angemeldet → GPO richtet ihn automatisch wieder ein.
- **Erkenntnis:** Bei widersprüchlicher Anzeige der grafischen Oberfläche ist die Kommandozeile die verlässlichere Quelle.

### Fall 3: Skript legt Benutzer an, Gruppenzuordnung schlägt fehl
- **Symptom:** `Add-ADGroupMember` meldet „kein Objekt mit der ID `GG_Buchhaltung ` gefunden“; zusätzlich heißt ein Benutzer `s.müller` statt `s.mueller`.
- **Ursache 1:** Leerzeichen am Zeilenende in der CSV („Buchhaltung␣“) → Gruppenname existiert so nicht. In der Fehlermeldung am Leerzeichen vor dem Anführungszeichen erkennbar.
- **Ursache 2:** Skript ohne BOM gespeichert → Windows PowerShell 5.1 liest Umlaute im Skript falsch, die Ersetzung `ü → ue` greift nicht.
- **Lösung:** Fehlerhaften Benutzer mit `Remove-ADUser` entfernt, CSV bereinigt, Skript als „UTF-8 mit BOM“ gespeichert, Skript erneut ausgeführt (vorhandene Benutzer wurden übersprungen).
- **Erkenntnis:** Bei Teilfehlern prüfen, welcher Schritt fehlschlug; Eingabedaten und Dateikodierung sind häufige Fehlerquellen.

### Fall 4: Drucker-GPO greift nicht (GPO nicht verknüpft)
- **Symptom:** Der neue Drucker der Abteilung Verkauf erscheint beim Benutzer nicht; bei der Buchhaltung funktioniert dieselbe Konfiguration.
- **Eingrenzung:**
  1. Freigabename des Druckers geprüft: `Get-Printer | Select-Object Name, ShareName, Shared` → stimmt mit dem Pfad in der GPO überein
  2. `gpresult /r` beim Benutzer → Drucker-GPO wird **nicht** angewendet → Problem liegt bei der Zuordnung, nicht beim Drucker
  3. OU des Benutzers mit den Verknüpfungen der GPO verglichen (Gruppenrichtlinienverwaltung → GPO → Reiter „Bereich“)
- **Ursache:** Die GPO war erstellt und konfiguriert, aber **nicht mit der OU Verkauf verknüpft**.
- **Lösung:** OU Verkauf → „Vorhandenes Gruppenrichtlinienobjekt verknüpfen“, danach `gpupdate /force` und Neuanmeldung → Drucker vorhanden.
- **Erkenntnis:** Eine GPO zu erstellen und sie zu verknüpfen sind zwei getrennte Schritte; erst die Verknüpfung legt fest, für wen sie gilt.

### Fall 5: Benutzer kann scheinbar Berechtigungen ändern
- **Symptom:** Ein Benutzer mit nur Leserechten konnte in „Erweiterte Sicherheitseinstellungen“ einen neuen Eintrag mit Vollzugriff für sich zusammenstellen.
- **Prüfung:** Berechtigungsliste des Ordners als Administrator kontrolliert → kein neuer Eintrag vorhanden; beim Klick auf „Übernehmen“ erscheint als Benutzer „Zugriff verweigert“.
- **Ergebnis:** Keine Sicherheitslücke – das Dialogfenster ist für jeden bedienbar, die Berechtigung wird erst beim Speichern geprüft (Leserechte enthalten „Berechtigungen lesen“, aber nicht „Berechtigungen ändern“).
- **Nebenbefund:** `GG_IT` hatte unnötig Vollzugriff → auf „Ändern“ reduziert (Least Privilege).
- **Erkenntnis:** Sicherheit wird daran geprüft, ob eine Änderung gespeichert wird, nicht daran, was sich anklicken lässt. Kontrolle über den Reiter „Effektiver Zugriff“.

### Fall 6: Drucker verschwunden (Benutzer in falscher OU)
- **Ticket:** „Mein Drucker ist verschwunden.“ (A. Berger, Buchhaltung, Kategorie Drucker)
- **Eingrenzung:**
  1. `Get-Printer` am Client → Drucker tatsächlich nicht vorhanden
  2. `gpresult /r` → GPO „Buchhaltung - Drucker“ wird nicht angewendet
  3. Gruppenrichtlinienverwaltung → GPO aktiv und korrekt mit der OU Buchhaltung verknüpft
  4. Active Directory → Benutzerkonto liegt in der OU **Vertrieb** statt **Buchhaltung**
- **Ursache:** Benutzerkonto in falscher OU, dadurch greift die OU-gebundene Drucker-GPO nicht.
- **Lösung:** Konto in die OU Buchhaltung verschoben, `gpupdate /force` am Client; Kontrolle mit `gpresult /r` und `Get-Printer` → Drucker wieder vorhanden.
- **Erkenntnis:** Der Zugriff auf den Buchhaltungsordner funktionierte weiterhin, da die Gruppenmitgliedschaft (GG_Buchhaltung) unverändert war. OUs steuern Richtlinien, Gruppen steuern Berechtigungen.

### Fall 7: Abteilungsordner nicht sichtbar (NTFS-Berechtigung fehlt)
- **Ticket:** „Ich kann den Ordner Vertrieb nicht mehr öffnen.“ (T. Gruber, Vertrieb)
- **Eingrenzung:**
  1. `gpresult /r` → GPO „Benutzer - Netzlaufwerk“ wird angewendet, Laufwerk S: vorhanden
  2. Ordner Vertrieb auf S: nicht sichtbar (zugriffsbasierte Aufzählung blendet Ordner ohne Berechtigung aus)
  3. NTFS-Berechtigungen von `C:\Daten\Vertrieb` → Eintrag GG_Vertrieb fehlt
- **Ursache:** NTFS-Berechtigung der Gruppe GG_Vertrieb am Ordner entfernt.
- **Lösung:** GG_Vertrieb mit „Ändern“ wieder eingetragen; Kontrolle am Client → Ordner wieder sichtbar und beschreibbar.
- **Erkenntnis:** Gleiches Symptom wie bei fehlender Gruppenmitgliedschaft, aber andere Ursache – daher beides prüfen. NTFS-Änderungen wirken sofort, Gruppenänderungen erst nach Neuanmeldung (Gruppen stehen im Kerberos-Ticket).

### Fall 8: Laufwerk G: bei allen nicht erreichbar (Freigabe umbenannt)
- **Ticket:** „Laufwerk G: funktioniert bei allen nicht mehr!“ (mehrere Benutzer)
- **Eingrenzung:**
  1. Mehrere Benutzer betroffen → Ursache eher zentral (Server/GPO) als am einzelnen Client
  2. GPO „Benutzer - Netzlaufwerk“ aktiv, enthält G: → `\\DC01\Gemeinsam`
  3. Freigaben auf DC01 geprüft (`Get-SmbShare`) → Freigabe heißt `Gemeinsam2`, Pfad in der GPO zeigt ins Leere
- **Ursache:** Freigabe auf dem Server umbenannt, Freigabename und GPO-Pfad passten nicht mehr zusammen.
- **Lösung:** Freigabe wieder auf den ursprünglichen Namen `Gemeinsam` zurückgesetzt (Ursache behoben statt GPO an den neuen Namen anzupassen, damit Verknüpfungen und andere Verweise weiter funktionieren); Test mit betroffenem Benutzer erfolgreich.
- **Erkenntnis:** Bei vielen Betroffenen zuerst zentrale Komponenten prüfen. Ursache beheben, nicht das Symptom umgehen.

### Fall 9: LDAP-Anbindung scheitert („Strong(er) authentication required“)
- **Symptom:** GLPI-Verbindungstest: TCP, BaseDN und URI erfolgreich, Bind-Anmeldung abgelehnt.
- **Ursache:** Windows Server 2025 verlangt standardmäßig signierte bzw. verschlüsselte LDAP-Anmeldungen; GLPI meldete sich unverschlüsselt über Port 389 an.
- **Lösung (Lab):** LDAP-Signaturanforderung auf den Domain Controllern vorübergehend gelockert.
- **Geplant:** Umstellung auf LDAPS (Port 636) mit Zertifikat aus eigener Zertifizierungsstelle und Rücknahme der Lockerung.

### Fall 10: GLPI-Admin-Anmeldung meldet falsches Passwort
- **Ursache:** Als Anmeldequelle war noch das LDAP-Verzeichnis (lab.local) ausgewählt; das lokale Konto existiert nur in der GLPI-Datenbank.
- **Lösung:** Anmeldequelle „GLPI interne Datenbank“ gewählt.
- **Erkenntnis:** Bei mehreren Anmeldequellen ist die Meldung „Passwort falsch“ oft irreführend.

### Fall 11: Kein Zugriff auf Internet und Laufwerke (falsches Gateway per DHCP)
- **Ticket:** „Ich komme nirgends mehr hin, weder ins Internet noch auf die Laufwerke.“ (A. Berger, PC01, VLAN Büro)
- **Eingrenzung:**
  1. `ipconfig /all` → IP-Adresse korrekt (10.10.20.x), aber Standardgateway **10.10.20.254** statt 10.10.20.1
  2. Da der Wert per DHCP kommt: DHCP-Bereich „Buero“ auf DC01 geprüft → Bereichsoption **003 Router** = 10.10.20.254
- **Ursache:** Falsches Gateway in der DHCP-Bereichsoption; der Client konnte nichts außerhalb seines eigenen Netzes erreichen.
- **Lösung:** Option 003 Router auf 10.10.20.1 korrigiert, am Client `ipconfig /renew` → `ping 8.8.8.8` erfolgreich, Laufwerke wieder verbunden.
- **Erkenntnis:** Seit der VLAN-Trennung liegt auch der Domain Controller (DNS, Fileserver) in einem anderen Netz. Ein falsches Gateway unterbricht daher nicht nur das Internet, sondern auch DNS, Anmeldung und Laufwerke.

### Fall 12: Webseiten laden nicht, Laufwerke funktionieren (DNS-Rekursion deaktiviert)
- **Ticket:** „Die Laufwerke gehen, aber keine Internetseite lädt mehr.“ (A. Berger, PC01, VLAN Büro)
- **Eingrenzung:**
  1. `ipconfig /all` → IP, Gateway und DNS-Server korrekt
  2. `ping 10.10.20.1`, `ping 10.10.10.10`, `ping 8.8.8.8` → alle erfolgreich, Internet per IP erreichbar
  3. `nslookup glpi01.lab.local` → interne Namen werden aufgelöst
  4. `nslookup google.com` → keine Antwort; `nslookup google.com 8.8.8.8` → funktioniert
  5. Folgerung: Der Client erreicht seinen DNS-Server, aber DC01 löst keine externen Namen auf
- **Ursache:** Im DNS-Server auf DC01 war „Rekursion deaktivieren (deaktiviert auch Weiterleitungen)“ aktiv. Der Server beantwortete nur noch die eigene Zone `lab.local`.
- **Lösung:** DNS-Manager → DC01 → Eigenschaften → Erweitert → Rekursion wieder aktiviert; Test am Client erfolgreich.
- **Erkenntnis:** Ein Vergleich mit einem anderen DNS-Server (`nslookup <name> 8.8.8.8`) zeigt schnell, ob das Problem am eigenen DNS-Server liegt. Funktionieren Pings auf IP-Adressen, aber keine Namen, liegt das Problem fast immer bei DNS.

### Fall 13: Internet geht, Laufwerke weg (externer DNS per DHCP)
- **Ticket:** „Internet geht, aber meine Laufwerke sind weg und die Anmeldung dauert ewig.“ (A. Berger, PC01)
- **Eingrenzung:** `ipconfig /all` → DNS-Server **8.8.8.8** statt 10.10.10.10
- **Ursache:** DHCP-Bereichsoption **006 DNS-Server** auf 8.8.8.8 geändert. Der Client fragte Google statt DC01; Google kennt `lab.local` nicht, daher wurde der Domain Controller nicht gefunden.
- **Lösung:** Option 006 im DHCP-Bereich „Buero“ auf 10.10.10.10 korrigiert, am Client `ipconfig /renew` und Neuanmeldung (Netzlaufwerke werden bei der Anmeldung verbunden).
- **Erkenntnis:** Clients einer Domäne müssen einen DNS-Server verwenden, der die Domäne kennt – sonst funktionieren Anmeldung, Gruppenrichtlinien und Laufwerke nicht, obwohl das Internet geht.

### Fall 14: Ungewollter Zugriff auf alle Abteilungsordner (Freigabe-Assistent)
- **Auslöser:** Nach der Korrektur in Fall 13 waren die Laufwerke nicht sofort wieder da. Als vermeintliche Lösung wurde über die Schaltfläche **„Freigabe…“** (einfacher Freigabe-Assistent) die Gruppe „Benutzer“ zu den Freigaben `Daten` und `Gemeinsam` hinzugefügt.
- **Folge:** Der Assistent verändert neben den Freigabe- auch die **NTFS-Rechte**. Danach konnte ein Benutzer der Buchhaltung den Ordner IT sehen und öffnen.
- **Tatsächliche Ursache der fehlenden Laufwerke:** Der Client hatte die korrigierte DNS-Einstellung noch nicht übernommen; `ipconfig /renew` und eine Neuanmeldung hätten gereicht.
- **Lösung:** NTFS-Rechte aller Abteilungsordner per PowerShell/`icacls` nach dem Berechtigungskonzept wiederhergestellt (Vererbung deaktiviert, „Benutzer“ entfernt, Gruppen neu gesetzt); Kontrolle mit `icacls` und Test mit Benutzerkonten.
- **Erkenntnisse:**
  - Für Server-Freigaben nur „Erweiterte Freigabe“ (Freigaberechte) und den Reiter „Sicherheit“ (NTFS) verwenden, nie den Freigabe-Assistenten
  - Immer nur eine Änderung auf einmal und danach testen
  - Erst prüfen, ob der Client eine Korrektur übernommen hat, bevor an anderer Stelle geändert wird

### Fall 15: Kein Netzwerk, APIPA (DHCP-Bereich inaktiv, mehrere Fehler gleichzeitig)
- **Ticket:** „Mein PC hat überhaupt kein Netzwerk mehr.“ (A. Berger, PC01)
- **Eingrenzung:** `ipconfig /all` → IP-Adresse **169.254.x.x** (APIPA) → kein DHCP-Server hat geantwortet
- **Ursachen:** DHCP-Bereich „Buero“ **inaktiv**; zusätzlich waren durch mehrfaches Ausführen des Fehlerskripts die DNS-Option 8.8.8.8 und die deaktivierte Rekursion erneut aktiv.
- **Lösung:** Bereich aktiviert, DNS-Option auf 10.10.10.10 korrigiert, Rekursion aktiviert; `ipconfig /renew` → Internet und Laufwerke wieder verfügbar. Nach der Lösung Gesamtzustand geprüft (`Get-DhcpServerv4Scope`, `Get-DhcpServerv4OptionValue`, `Get-DnsServerRecursion`, `Resolve-DnsName`).
- **Erkenntnis:** Ein Symptom kann mehrere Ursachen gleichzeitig haben. Nach der ersten Korrektur weiter von unten nach oben testen, bis alles funktioniert. Das Fehlerskript wurde so angepasst, dass es nur noch nicht gezogene Fälle auswählt.

### Fall 16: Kein DHCP im neuen VLAN (VLAN-Hardwarefilterung)
- **Symptom:** Nach dem Umzug von PC01 ins Büro-VLAN schlug `ipconfig /renew` fehl („Verbindung zum DHCP-Server konnte nicht hergestellt werden“).
- **Eingrenzung:**
  1. Statische Test-IP 10.10.20.50 vergeben, um DHCP auszuschließen
  2. `ping 10.10.20.1` (Gateway) → keine Antwort → Problem liegt im VLAN selbst, nicht beim DHCP-Relay
  3. VLAN-Tag an der VM, VLAN-aware am Switch und VLAN-Schnittstelle in der OPNsense geprüft → korrekt
- **Ursache:** Die VirtIO-Netzwerkkarte der OPNsense filterte VLAN-markierte Pakete per Hardware-Filterung heraus.
- **Lösung:** OPNsense → Interfaces → Settings → „Disable VLAN Hardware Filtering“, OPNsense neu gestartet → Gateway erreichbar, DHCP über Relay funktioniert.
- **Erkenntnis:** Mit einer statischen Test-IP lässt sich ein Problem halbieren: Klappt der Ping zum Gateway nicht, liegt der Fehler im Netz (VLAN), nicht im Dienst (DHCP).

### Fall 17: APIPA im Büro (DHCP-Server nicht autorisiert)
- **Ticket:** „Im Büro bekommen PCs nach einem Neustart kein Netzwerk mehr.“
- **Eingrenzung:** `ipconfig /all` auf PC01 → 169.254.x.x, kein DHCP-Server antwortet → DHCP-Manager auf DC01: Server mit roten Symbolen bei IPv4/IPv6
- **Ursache:** DHCP-Server war im Active Directory nicht mehr autorisiert. Ein nicht autorisierter DHCP-Server in einer Domäne verteilt keine Adressen (Schutz vor fremden „Rogue“-DHCP-Servern).
- **Lösung:** Rechtsklick auf den Server → **Autorisieren**, Ansicht aktualisiert; am Client `ipconfig /renew` → IP, Gateway, DNS korrekt; Test mit `ping` und `nslookup` erfolgreich.

### Fall 18: Keine Internetseiten (DNS-Weiterleitung falsch)
- **Ticket:** „Internetseiten gehen nicht mehr, GLPI und Laufwerke funktionieren.“
- **Eingrenzung:**
  1. `ipconfig /all` → Konfiguration korrekt
  2. `ping 8.8.8.8` → erfolgreich, Internet per IP erreichbar
  3. `nslookup google.com` → Zeitüberschreitung → Problem bei der DNS-Auflösung externer Namen
  4. DNS-Manager → DC01 → Eigenschaften → Weiterleitungen → nicht existierende IP eingetragen, Stammhinweise deaktiviert
- **Ursache:** DC01 leitete Anfragen für externe Namen an einen nicht vorhandenen DNS-Server weiter.
- **Lösung:** Weiterleitung auf die OPNsense (10.10.10.1) gesetzt, „Stammhinweise verwenden“ aktiviert, Cache geleert; Test am Client erfolgreich.
- **Erkenntnisse:**
  - Zwei Stufen: Die Clients verwenden DC01 (10.10.10.10) als DNS-Server, DC01 selbst leitet unbekannte Namen an die OPNsense (10.10.10.1) weiter. Eine Weiterleitung auf den eigenen Server erzeugt eine Schleife.
  - Reiter „Schnittstellen“ = auf welcher Adresse DC01 Anfragen annimmt, Reiter „Weiterleitungen“ = wen DC01 selbst fragt.
  - `ipconfig /release` / `/renew` nur an Clients verwenden, nie an Servern mit fester IP.

### Fall 19: Anmeldung nicht möglich (Konto abgelaufen)
- **Ticket:** „Ich kann mich seit heute früh nicht mehr anmelden, das Passwort stimmt.“ (S. Hofer)
- **Eingrenzung:** Anmeldung an PC01 nachgestellt → Meldung zum Konto; Benutzerkonto in ADUC → Reiter „Konto“ → Ablaufdatum in der Vergangenheit
- **Ursache:** Ablaufdatum des Benutzerkontos überschritten.
- **Lösung:** „Konto läuft ab“ auf **Nie** gesetzt, zusätzlich Kontosperre aufgehoben (Fehlversuche); Anmeldung erfolgreich.
- **Erkenntnis:** Ein Passwort-Reset war für die Lösung nicht nötig. In der Praxis Kennwörter nur nach Identitätsprüfung zurücksetzen (Rückruf), mit Änderungspflicht bei der nächsten Anmeldung und nie per E-Mail übermitteln.

### Fall 20: RDP auf PC01 nicht möglich (Computer im falschen Container)
- **Ticket:** „Fernwartung per Remotedesktop auf PC01 geht nicht mehr.“
- **Eingrenzung:** RDP-Fehlermeldung „Remotezugriff nicht aktiviert“ → Computerobjekt in ADUC gesucht → PC01 lag im Standard-Container **Computers** statt in `LAB\Computer`
- **Ursache:** Im Container „Computers“ wirkt die GPO „Computer - Remotedesktop“ nicht (Container können nicht mit GPOs verknüpft werden).
- **Lösung:** PC01 nach `LAB\Computer` verschoben, `gpupdate /force`, Kontrolle mit `gpresult /r /scope computer` (GPO angewendet). `Test-NetConnection pc01 -Port 3389` blieb zunächst negativ, nach einem **Neustart** von PC01 erfolgreich; RDP funktioniert.
- **Erkenntnis:** Computerrichtlinien greifen vollständig erst beim Start; Dienste und Firewall-Regeln brauchen oft einen Neustart (vorher Benutzer fragen).

### Fall 21: Abteilungsordner fehlt (Gruppenmitgliedschaft entfernt)
- **Ticket:** „Mein Abteilungsordner auf Laufwerk S: ist weg.“ (S. Hofer, Vertrieb)
- **Eingrenzung:** Als Benutzer angemeldet → Laufwerk S: vorhanden, Ordner Vertrieb fehlt (zugriffsbasierte Aufzählung) → ADUC → Benutzer → „Mitglied von“: nur „Domänen-Benutzer“
- **Ursache:** Benutzer war nicht mehr Mitglied der Gruppe `GG_Vertrieb`; das Konto lag weiterhin in der richtigen OU.
- **Lösung:** Zur Gruppe `GG_Vertrieb` hinzugefügt, Benutzer ab- und wieder angemeldet → Ordner wieder sichtbar.
- **Erkenntnis:** OU steuert GPOs (Laufwerk S: war deshalb noch da), Gruppe steuert Berechtigungen (Ordner fehlte). Gruppenänderungen wirken erst nach Neuanmeldung (Kerberos-Ticket).

### Nützliche Befehle

| Befehl | Zweck |
|---|---|
| `ipconfig /all` | IP, Gateway, DNS- und DHCP-Server prüfen |
| `ipconfig /release` / `/renew` | DHCP-Adresse neu anfordern |
| `ping` | Erreichbarkeit prüfen (Gateway, Internet per IP, Name) |
| `nslookup` | DNS-Auflösung prüfen |
| `gpupdate /force` | Gruppenrichtlinien sofort anwenden |
| `gpresult /r` | Angewendete Gruppenrichtlinien anzeigen |
| `Get-Printer` | Installierte Drucker anzeigen |
| `redircmp` | Standard-OU für neue Computer festlegen |
| `Get-ADPrincipalGroupMembership <benutzer>` | Gruppenmitgliedschaften eines Benutzers anzeigen |
| `Get-ADGroupMember <gruppe>` | Mitglieder einer Gruppe anzeigen |
| `Unlock-ADAccount -Identity <benutzer>` | Gesperrtes Konto entsperren |
| `Get-SmbShare` | Freigaben auf dem Server anzeigen |
| `ssh benutzer@server` | Verbindung zu einem Linux-Server |
| `sudo apt update && sudo apt upgrade -y` | Linux-Server aktualisieren |
| `ip a` | IP-Konfiguration unter Linux anzeigen |
| `Test-NetConnection <pc> -Port <port>` | Namensauflösung, Erreichbarkeit und offenen Port prüfen |
| `gpresult /r /scope computer` | Computer-Richtlinien anzeigen (nur als Administrator) |
| `mstsc` | Remotedesktop-Verbindung |
| `msra /offerRA <pc>` | Remoteunterstützung anbieten |
| `nslookup <name> <dns-server>` | Namensauflösung gezielt bei einem bestimmten DNS-Server testen |
| `Get-DhcpServerv4Scope` | DHCP-Bereiche und ihren Status anzeigen |
| `Get-DhcpServerv4OptionValue -ScopeId <netz>` | DHCP-Optionen eines Bereichs anzeigen (Gateway, DNS) |
| `Get-DnsServerRecursion` | Prüfen, ob der DNS-Server Anfragen rekursiv beantwortet |
| `icacls <ordner>` | NTFS-Berechtigungen eines Ordners anzeigen bzw. setzen |
| `Get-DnsServerForwarder` | DNS-Weiterleitungen des Servers anzeigen |
| `Get-DhcpServerInDC` | Im AD autorisierte DHCP-Server anzeigen |
| `Clear-ADAccountExpiration -Identity <benutzer>` | Ablaufdatum eines Kontos entfernen |
| `gpresult /h bericht.html` | Ausführlichen GPO-Bericht als HTML erstellen |

---

## Eingesetzte Technologien

- **Virtualisierung:** Proxmox VE (KVM), virtuelle Switches (Linux Bridges)
- **Netzwerk:** OPNsense, IPv4-Adressierung und Subnetting, NAT, DHCP, DHCP-Relay, DNS, VLANs (802.1Q, Router-on-a-Stick), Firewall-Regeln und Aliase, Netzwerksegmentierung, WireGuard-VPN, Paketanalyse mit Wireshark
- **Windows Server 2025:** Active Directory Domain Services, DNS, DHCP, Datei- und Druckdienste
- **Verwaltung:** Gruppenrichtlinienverwaltung (GPMC), Group Policy Preferences, NTFS-Berechtigungen
- **Client:** Windows 11 Enterprise, Domänenbeitritt
- **Linux:** Ubuntu Server, SSH, apt, nano
- **Webanwendung:** Apache, MariaDB, PHP (LAMP-Stack), GLPI 12
- **Verzeichnisdienst-Anbindung:** LDAP, Dienstkonto
- **IT-Service-Management:** Ticket-Lebenszyklus, Incident vs. Service Request (ITIL)
- **Kommandozeile:** PowerShell, cmd, Bash

---

## Nächste Schritte

### Als Nächstes: Zertifikate und E-Mail-Security
Vorgezogen für die Bewerbung bei R4C (Junior IT Security Support Engineer: E-Mail-Security, Verschlüsselung, digitale Zertifikate, SMTP, DNS, TLS).

- [ ] Eigene Zertifizierungsstelle mit **AD CS** auf DC01 (Unternehmens-Stammzertifizierungsstelle)
- [ ] **LDAPS** (Port 636) für die GLPI-Anbindung mit Zertifikat aus der eigenen CA, Lockerung der LDAP-Signierung zurücknehmen (siehe Fall 9)
- [ ] Optional: HTTPS für GLPI (Apache) mit Zertifikat aus der eigenen CA
- [ ] **SPF, DKIM und DMARC** verstehen: TXT-Einträge bekannter Domains mit `nslookup -type=TXT <domain>` bzw. `Resolve-DnsName <domain> -Type TXT` abfragen und erklären können
- [ ] Grundlagen **SMTP und TLS** (STARTTLS bei E-Mail); TLS-Handshake mit Wireshark mitschneiden und die Zertifikatskette nachvollziehen

### Danach
- [ ] Projekt 4: Microsoft 365, Entra ID, Intune, MFA und bedingter Zugriff
- [ ] Eigene Domain mit SPF, DKIM und DMARC im M365-Testtenant einrichten (im Rahmen von Projekt 4)
- [ ] Security: Defender über Intune, Schwachstellen-Scan mit Greenbone/OpenVAS

### Projekt 5: SOC / Security Analyst
Ziel: Arbeitsweise eines SOC Analysten praktisch üben – Logs zentral sammeln, Alarme bewerten, Angriffe nachstellen und erkennen.

- [ ] **Wazuh** als SIEM auf einer eigenen VM im Server-Netz installieren
- [ ] Wazuh-Agenten auf DC01 und PC01, Logs der OPNsense per Syslog anbinden
- [ ] **Sysmon** auf DC01 und PC01 für detailliertere Windows-Ereignisse
- [ ] Wichtige Windows-Ereignis-IDs verstehen: 4624/4625 (An- und fehlgeschlagene Anmeldung), 4740 (Konto gesperrt), 4720 (Benutzer angelegt), 4728/4732 (Mitglied zu Gruppe hinzugefügt)
- [ ] Angriffe im Lab nachstellen und im SIEM erkennen: Passwort-Angriff auf ein Testkonto, neues Konto in Domänen-Admins, Portscan aus dem Gäste-VLAN
- [ ] Jeden Fall als Vorfall dokumentieren: Alarm → Bewertung (echt oder Fehlalarm) → Maßnahme → Erkenntnis
- [ ] Parallel: Lernpfad **„SOC Level 1“ auf TryHackMe**

---

*Alle Passwörter und internen Daten in diesem Lab sind Testwerte und werden hier nicht veröffentlicht.*
