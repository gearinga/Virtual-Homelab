# Virtual-Homelab
Documenting my virtual homelab

Using VM Workstation as my hypervisor for the VMs. Using the virtual network to simulate having a private network over the switch though I do eventually want to properly virtualize a switch. The OS I have using my for server is Windows Server 2022 and the client OS I use is Windows 10.

Windows 2022 Server: 
Use a powershell script to force the network profile to private so ICMP and network sharing is enabled

Services set up so far: DHCP, File Share, IIS (Web server)

DHCP: Have the server's static address set outside of the clients' dhcp scope.

Shared drive: A folder that is shared on the network that allows accounts on all machines to edit for now.

Web Server: For now I have a static HTML page hosted that is accessed through typing the host server IP address. Planned - eventually allowing DNS to direct to the webpage through a name. Also a more interactive web page (maybe a dashboard to manage more stuff)

Planned: DNS and DA, script to look at network logs

Windows 10 Client: 
Under local accounts for now
