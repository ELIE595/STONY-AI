# New-Item -Force vide-t-il une cle du registre qui existe deja ?
$k = 'HKCU:\Software\EssaiStony'
New-Item -Path $k -Force | Out-Null; New-ItemProperty -LiteralPath $k -Name A -Value 1 | Out-Null; New-Item -Path "$k\Sous" -Force | Out-Null
New-Item -Path $k -Force | Out-Null
$i = Get-Item -LiteralPath $k
Write-Host "MINI valeurs apres New-Item -Force : $($i.ValueCount) ; sous-cles : $($i.SubKeyCount) (avant : 1 et 1)"
Remove-Item -LiteralPath $k -Recurse -Force
