#Captures packet for DC01
pktmon filter remove
pktmon filter add -i 192.168.50.10

Read-Host "Press enter to start"
pktmon start --etw -f C:\http-trace.etl

Read-Host "Press enter to stop"
pktmon stop
pktmon format C:\http-trace.etl -o C:\http-trace.txt
pktmon filter remove
pause
