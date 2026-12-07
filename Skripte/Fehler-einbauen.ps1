# Baut zufaellig einen Fehler ins Lab ein und zeigt nur das Symptom an
Import-Module ActiveDirectory

$jeder = (New-Object System.Security.Principal.SecurityIdentifier "S-1-1-0").Translate([System.Security.Principal.NTAccount]).Value

$faelle = @(
    @{ Nr = 1; Benutzer = "m.huber";  Symptom = "Ich kann den Buchhaltungsordner nicht mehr oeffnen.";
       Aktion = { Remove-ADGroupMember -Identity "GG_Buchhaltung" -Members "m.huber" -Confirm:$false } },

    @{ Nr = 2; Benutzer = "a.berger"; Symptom = "Mein Drucker ist verschwunden.";
       Aktion = { Get-ADUser "a.berger" | Move-ADObject -TargetPath "OU=Vertrieb,OU=Benutzer,OU=LAB,DC=lab,DC=local" } },

    @{ Nr = 3; Benutzer = "alle";     Symptom = "Laufwerk G: funktioniert bei allen nicht mehr!";
       Aktion = { Remove-SmbShare -Name "Gemeinsam" -Force
                  New-SmbShare -Name "Gemeinsam2" -Path "C:\Gemeinsam" -FullAccess $jeder | Out-Null } },

    @{ Nr = 4; Benutzer = "l.wagner"; Symptom = "Ich kann mich nicht mehr anmelden.";
       Aktion = { Disable-ADAccount -Identity "l.wagner" } },

    @{ Nr = 5; Benutzer = "t.gruber"; Symptom = "Ich kann den Ordner Vertrieb nicht mehr oeffnen.";
       Aktion = { icacls "C:\Daten\Vertrieb" /remove:g "LAB\GG_Vertrieb" | Out-Null } }
)

$fall = Get-Random -InputObject $faelle
& $fall.Aktion

# Fallnummer fuer die spaetere Aufloesung merken
Add-Content -Path "C:\Skripte\aufloesung.txt" -Value "$(Get-Date -Format 'dd.MM.yyyy HH:mm') - Fall $($fall.Nr)"

Write-Host ""
Write-Host "=== NEUES TICKET ===" -ForegroundColor Yellow
Write-Host "Betroffen: $($fall.Benutzer)"
Write-Host "Meldung:   $($fall.Symptom)"
Write-Host ""