#Sets the network profile to private for server host
Set-NetConnectionProfile -NetworkCategory Private
Get-NetConnectionProfile
pause
