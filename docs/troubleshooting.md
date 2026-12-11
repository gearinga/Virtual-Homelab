# Troubleshooting & Root-Cause Log

This document records technical issues, Windows OS behaviors, and configuration pitfalls encountered while building the isolated **VMware Workstation Pro** lab (`192.168.50.0/24`), structured by **Symptom**, **Root Cause**, and **Resolution**.

---

## 1. Windows Network Location Awareness (NLA) Resets `vSwitch` to `Public` on Reboot

### Symptom
* On an isolated VMware `vSwitch` without an upstream router, both **Windows Server 2022 (`DC01`)** and **Windows 10 (`Win10-Client1`)** classify the network as **Unidentified network** under the **Public** firewall profile.
* Inbound ICMP (`ping`) and SMB (`TCP 445`) traffic are blocked by Windows Defender Firewall.
* Configuring **DHCP Option `003 Router` (`192.168.50.10`)** unlocks the **Private** profile toggle on Windows 10, whereas `DC01` reverts to **Public** after every reboot even if changed manually via PowerShell (`Set-NetConnectionProfile`).
* Attempting to assign `192.168.50.10` as `DC01`'s own Default Gateway is blocked by Windows TCP/IP validation.

### Root Cause
* On non-domain networks, the **Network Location Awareness (`NlaSvc`)** service fingerprints a network interface by resolving the **Default Gateway's IP address to a Layer 2 MAC address** via ARP.
* **Why Windows 10 succeeds with Option `003`:** `192.168.50.10` is a distinct neighbor on `vSwitch`. Windows 10 broadcasts an ARP request, receives `DC01`'s virtual NIC MAC address, and creates a persistent network signature that unlocks the **Private** setting.
* **Why `DC01` fails:** A host cannot use its own IP address as a Default Gateway because Windows maps self-referential addresses to the internal software loopback interface (`00-00-00-00-00-00`) without transmitting ARP frames on `vSwitch`. With no gateway MAC address to fingerprint, NLA resets `DC01`'s connection to **Public** on every startup.

### Resolution
Use any of the following three persistent workarounds on `DC01` while operating in `WORKGROUP` mode *(Note: Once `DC01` is promoted to an Active Directory Domain Controller, NLA switches to domain authentication and locks the interface to `DomainAuthenticated` automatically)*:

1. **Enforce Private via Local Security Policy (`secpol.msc`):**
   * Run `secpol.msc` -> **Network List Manager Policies** -> double-click **Unidentified Networks** -> set **Location type** to **Private** -> **OK**.
   * *Note:* `Get-NetConnectionProfile` will still show `Name : Unidentified network` (expected without a gateway), while `NetworkCategory` persists as `Private`.
2. **Scope Public Firewall Rules to `LocalSubnet`:**
   ```powershell
   Set-NetFirewallRule -DisplayName "File and Printer Sharing (Echo Request - ICMPv4-In)" -Profile Public -Enabled True -RemoteAddress LocalSubnet
   Set-NetFirewallRule -DisplayName "File and Printer Sharing (SMB-In)" -Profile Public -Enabled True -RemoteAddress LocalSubnet
   ```
3. **Register a Startup Scheduled Task (`SYSTEM`):**
   ```powershell
   $Action = New-ScheduledTaskAction -Execute "PowerShell.exe" -Argument "-NoProfile -WindowStyle Hidden -Command `"Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private`""
   $Trigger = New-ScheduledTaskTrigger -AtStartup
   Register-ScheduledTask -TaskName "Set-vSwitch-Private" -Action $Action -Trigger $Trigger -User "SYSTEM" -RunLevel Highest
   ```

---

## 2. Server Manager `New Share` Wizard Unavailable & SMB `Access Denied` Errors

### Symptom
* Opening **Server Manager -> File and Storage Services -> Shares** displays *"To use this functionality, install the File Server role service"* and disables the **New Share...** task.
* Shares created via File Explorer's **Advanced Sharing** allow clients to view files but return **Destination Folder Access Denied** when creating or modifying files.
* Connecting to `\\192.168.50.10\LabShare` from a workgroup Windows 10 client returns **The user name or password is incorrect** even when valid server credentials are entered.

### Root Cause
* **Missing Role Service:** Windows Server 2022 installs the base *File and Storage Services* management snap-in by default, while the *File Server* role service (`FS-FileServer`) that powers the graphical **New Share Wizard** must be added explicitly.
* **Dual-Layer SMB vs. NTFS Evaluation:** Windows evaluates both **Share Permissions** and **NTFS Security Permissions**, enforcing whichever rule is more restrictive. File Explorer defaults to `Everyone: Read` at the share boundary, blocking writes even when NTFS permissions allow them.
* **Workgroup Credential Prefixing:** When a workgroup client submits a bare username (such as `ShareUser`), Windows 10 automatically prepends its own local computer name (`DESKTOP-XXXX\ShareUser`), which `DC01` rejects.

### Resolution
1. **Install the File Server Role Service:**
   ```powershell
   Install-WindowsFeature -Name FS-FileServer
   ```
2. **Provision Shares via Server Manager (`New Share Wizard`):**
   * Server Manager sets **Share permissions** to `Everyone: Full Control` by default and delegates access enforcement strictly to **NTFS permissions** (granting `Modify` to `ShareUser` or `Users`), avoiding dual-layer permission conflicts.
3. **Prefix Workgroup Logins with the Server Hostname:**
   * Authenticate from Windows 10 using `DC01\ShareUser` or `192.168.50.10\ShareUser`.

---

## 3. `pktmon` Parameter Errors on Earlier Windows 10 Builds

### Symptom
* Running `pktmon start --etw -p 0 -f C:\http-trace.etl` on Windows 10 returns `Error: '0' is not a valid event provider Id`.
* Running `pktmon etl2txt` fails as an unrecognized subcommand.

### Root Cause
* Windows 10 builds prior to version 2004 (Build 19041) do not support `0` as a wildcard component ID for `-p` and use `pktmon format` instead of `pktmon etl2txt` to convert `.etl` traces into readable text.

### Resolution
1. **Filter by target IP and omit `-p 0` during capture:**
   ```cmd
   pktmon filter add -i 192.168.50.10
   pktmon start --etw -f C:\http-trace.etl
   ```
2. **Stop and convert with `pktmon format`:**
   ```cmd
   pktmon stop
   pktmon format C:\http-trace.etl -o C:\http-trace.txt
   pktmon filter remove
   ```
3. **Inspect full cleartext HTTP headers and HTML payloads via PowerShell:**
   ```powershell
   (Invoke-WebRequest -Uri "[http://192.168.50.10](http://192.168.50.10)" -UseBasicParsing).RawContent
   ```

---

## 4. IIS Browser Connection Refusals, TLS Warnings, and Blocked Extensions

### Symptom
* Typing `192.168.50.10` into Microsoft Edge results in `ERR_CONNECTION_REFUSED` before HTTPS is configured.
* Self-signed certificates created purely through the IIS GUI fail validation in modern Chromium browsers with `NET::ERR_CERT_COMMON_NAME_INVALID` or `NET::ERR_CERT_AUTHORITY_INVALID`.
* Downloading `.ps1` scripts from an IIS **Directory Browsing** folder returns HTTP error `404.3` (MIME type restriction).

### Root Cause
* **HTTPS-First Browser Behavior:** Modern browsers automatically upgrade bare IP/hostname inputs to `https://` (TCP port `443`), which fails until a certificate is bound and the **World Wide Web Services (HTTPS Traffic-In)** firewall rule is enabled.
* **Subject Alternative Name (SAN) Requirement:** Modern browsers ignore the certificate `Common Name (CN)` field and validate strictly against the **SAN (`DnsName`)** extension.
* **Strict Static File Handling:** IIS blocks unregistered file extensions by default to prevent accidental source-code exposure.

### Resolution
1. **Explicitly specify `http://192.168.50.10`** when testing unencrypted port `80` bindings.
2. **Generate a SAN-enabled certificate via PowerShell and import it into Windows 10's Trusted Root Store:**
   ```powershell
   $Cert = New-SelfSignedCertificate -DnsName "DC01", "dc01.lab.local", "192.168.50.10" -CertStoreLocation "cert:\LocalMachine\My" -FriendlyName "DC01-Lab-TLS"
   Export-Certificate -Cert $Cert -FilePath "C:\LabShare\DC01-Lab-TLS.cer"
   Enable-NetFirewallRule -DisplayName "World Wide Web Services (HTTPS Traffic-In)"
   ```
   Import `DC01-Lab-TLS.cer` into **Local Machine -> Trusted Root Certification Authorities** on client VMs.
3. **Register custom MIME types in IIS Manager:** Under the `/downloads` virtual directory, open **MIME Types -> Add...** and map `.ps1` to `text/plain`.

---

## 5. Multi-Homed `DC01` Isolation Hygiene (`vSwitch` + On-Demand `NAT`)

### Symptom
* Adding a second `NAT` network adapter to `DC01` for Windows Updates or tool downloads risks exposing the `NAT` IP address to DHCP bindings or Active Directory DNS records.

### Root Cause
* By default, Windows services bind to all active IPv4 interfaces, and Domain Controllers automatically register every assigned IPv4 address into Active Directory DNS (`A` and `SRV` records), causing isolated `vSwitch` clients to attempt connections to an unreachable `NAT` subnet.

### Resolution
1. **Keep the `NAT` adapter disconnected by default:** In VMware Workstation Pro (**VM -> Settings -> Network Adapter 2**), uncheck **Connect at power on** and toggle **Connected** via the status bar only when downloading updates.
2. **Verify DHCP Server interface bindings:** In **DHCP Manager -> IPv4 -> Add/Remove Bindings...**, confirm only `192.168.50.10` (`vSwitch`) is checked.
3. **Disable DNS registration on the `NAT` NIC before AD DS promotion:** Open `ncpa.cpl` -> `NAT` adapter **Properties -> IPv4 -> Advanced... -> DNS** tab -> uncheck **Register this connection's addresses in DNS**.
