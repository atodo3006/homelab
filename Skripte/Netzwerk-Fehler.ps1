# Baut zufaellig einen Netzwerkfehler (DNS/DHCP) ein und zeigt nur das Symptom an
$faelle = @(
    @{ Nr = 1; Symptom = "Die GLPI-Webseite laesst sich nicht mehr oeffnen.";
       Aktion = { Remove-DnsServerResourceRecord -ZoneName "lab.local" -Name "glpi01" -RRType A -Force } },

    @{ Nr = 2; Symptom = "Mein PC hat ueberhaupt kein Netzwerk mehr.";
       Aktion = { Set-DhcpServerv4Scope -ScopeId 10.10.20.0 -State InActive } },

    @{ Nr = 3; Symptom = "Internet geht, aber meine Laufwerke sind weg und die Anmeldung dauert ewig.";
       Aktion = { Set-DhcpServerv4OptionValue -ScopeId 10.10.20.0 -DnsServer 8.8.8.8 -Force } },

    @{ Nr = 4; Symptom = "Ich komme nirgends mehr hin, weder ins Internet noch auf die Laufwerke.";
       Aktion = { Set-DhcpServerv4OptionValue -ScopeId 10.10.20.0 -Router 10.10.20.254 } },

    @{ Nr = 5; Symptom = "Die Laufwerke gehen, aber keine Internetseite laedt mehr.";
       Aktion = { Set-DnsServerRecursion -Enable $false } }
)

$fall = Get-Random -InputObject $faelle
& $fall.Aktion

Add-Content -Path "C:\Skripte\aufloesung.txt" -Value "$(Get-Date -Format 'dd.MM.yyyy HH:mm') - Netz-Fall $($fall.Nr)"

Write-Host ""
Write-Host "=== NEUES TICKET ===" -ForegroundColor Yellow
Write-Host "Betroffen: Anna Berger (PC01, Buero)"
Write-Host "Meldung:   $($fall.Symptom)"
Write-Host ""
Write-Host "Bitte PC01 einmal neu starten, damit der Fehler sichtbar wird." -ForegroundColor Cyan