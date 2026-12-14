# Virtual-Homelab

Documenting the design, configuration, and troubleshooting of an isolated Windows enterprise network lab built in **VMware Workstation Pro**.

## Architecture Overview

* **Hypervisor:** VMware Workstation Pro
* **Network Topology:** Isolated Layer 2 virtual switch (`vSwitch` / `192.168.50.0/24`) with an on-demand secondary `NAT` adapter on `DC01` for offline package/update downloads
* **Server OS:** Windows Server 2022 (`DC01`)
* **Client OS:** Windows 10 Pro (`Win10-Client1`, currently operating under local workgroup accounts)

### IP Addressing & Service Matrix

| Hostname | Role | `vSwitch` IPv4 Address | Active Services & Ports |
| :--- | :--- | :--- | :--- |
| **`DC01`** | Infrastructure Server (Future DC) | `192.168.50.10/24` *(Static, outside DHCP pool)* | DHCP (`UDP 67/68`), SMB (`TCP 445`), IIS (`TCP 80/443`) |
| **`Win10-Client1`** | Workstation Client | `192.168.50.100` *(DHCP Lease)* | SMB Client, Web Browser, `pktmon` Trace Client |

---

## Current Configuration (`WORKGROUP` Phase)

* **Network Profile & Firewall (`scripts/Set-PrivateNetwork.ps1`):** Configured Windows Server 2022 (`DC01`) and Windows 10 (`Win10-Client1`) interfaces on the `192.168.50.0/24` `vSwitch` as `Private` networks to permit bidirectional ICMP (`ping`) and SMB traffic.
* **DHCP Server:** Configured an IPv4 scope (`192.168.50.100-200`) on `DC01` with its static server IP (`192.168.50.10`) excluded and assigned via Option `003 Router` so Windows 10 Network Location Awareness (NLA) classifies `vSwitch` as an identifiable network.
* **SMB File Share (`\\192.168.50.10\Test Share`):** Installed the **File Server** role service and provisioned a shared folder via Server Manager using single-layer NTFS `Modify` permissions.
* **IIS Web Server (`web/index.html`):** Hosted a static HTML intranet page accessible from Windows 10 clients via `http://192.168.50.10`.
* **Packet Capture & Traffic Verification (`scripts/Packet_Capture_Script.ps1`):** Built PowerShell scripts around `pktmon` to filter `TCP 80` traffic across `vSwitch`, strip driver-stack and component clutter, and verify TCP three-way handshakes alongside cleartext HTTP requests.

---

## Implementation Roadmap

- [x] Provision isolated VMware `vSwitch` (`192.168.50.0/24`) and verify bidirectional ICMP connectivity
- [x] Configure standalone DHCP scope on Windows Server 2022
- [x] Deploy SMB file share via Server Manager and verify read/write access from Windows 10
- [x] Install IIS Web Server and serve static HTML page over HTTP
- [x] Automate cleartext HTTP (`TCP 80`) packet captures with PowerShell and `pktmon` to validate handshake and payload behavior
- [ ] Expand IIS with firewall source-IP scoping, `/downloads` directory browsing (`.ps1` MIME type), self-signed SAN HTTPS (`443`), multi-site hosting (`:8080` and host-header), Basic Authentication (`/secure`), and W3C log inspection
- [ ] Add a second Windows 10 client VM (`Win10-Client2`) to validate multi-client networking and firewall isolation
- [ ] Install **Active Directory Domain Services (AD DS)** and **DNS Server** on `DC01`
- [ ] Authorize DHCP in Active Directory, join Windows 10 clients to the domain, and transition IIS URLs from IP addresses to DNS hostnames
- [ ] Deploy Group Policy Objects (GPOs) for internal root certificate trust, automated `LabShare` drive mapping, and firewall baselines
- [ ] Integrate a Linux client VM to validate cross-platform DHCP, DNS, SMB, and HTTPS connectivity
- [ ] Develop PowerShell scripts for automated network/IIS log parsing and build an interactive lab management dashboard
- [ ] Segment server and client traffic across multiple VLANs/subnets with virtual routing before migrating to VMware ESXi hosting
