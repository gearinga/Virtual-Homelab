#Filters out the packet capture log for only web traffic
pause
Get-Content C:\http-trace.txt | Select-String "HTTP:|Flags"
pause
