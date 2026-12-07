# Legt neue Benutzer aus einer CSV-Datei im Active Directory an
Import-Module ActiveDirectory

$csv = Import-Csv -Path "C:\Skripte\neue-benutzer.csv" -Delimiter ";" -Encoding UTF8
$startPasswort = Read-Host -AsSecureString "Startpasswort fuer neue Benutzer"

foreach ($u in $csv) {
    # Anmeldename nach Schema v.nachname, Umlaute ersetzen
    $login = ($u.Vorname.Substring(0,1) + "." + $u.Nachname).ToLower()
    $login = $login -replace 'ä','ae' -replace 'ö','oe' -replace 'ü','ue' -replace 'ß','ss'

    $ou     = "OU=$($u.Abteilung),OU=Benutzer,OU=LAB,DC=lab,DC=local"
    $gruppe = "GG_$($u.Abteilung)"

    # Doppelte Benutzer verhindern
    if (Get-ADUser -Filter "SamAccountName -eq '$login'") {
        Write-Warning "$login existiert bereits - uebersprungen"
        continue
    }

    New-ADUser -Name "$($u.Vorname) $($u.Nachname)" `
        -GivenName $u.Vorname `
        -Surname $u.Nachname `
        -SamAccountName $login `
        -UserPrincipalName "$login@lab.local" `
        -Path $ou `
        -AccountPassword $startPasswort `
        -ChangePasswordAtLogon $true `
        -Enabled $true

    Add-ADGroupMember -Identity $gruppe -Members $login
    Write-Host "Angelegt: $login in $($u.Abteilung)" -ForegroundColor Green
}