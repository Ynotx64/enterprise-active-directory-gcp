# Monitoring and recovery

## Windows authentication telemetry

Enable effective Windows Logon auditing for success and failure. Install a vendor-verified Wazuh Windows agent on the domain controller, file server, and endpoint. Enroll the agents over an authorized private path, then close temporary enrollment access. The Wazuh server collects local Linux events through its built-in local manager entry.

```powershell
# Windows hosts
auditpol /get /subcategory:"Logon"
Get-Service WazuhSvc
Get-WinEvent -FilterHashtable @{LogName = 'Security'; Id = 4624, 4625} -MaxEvents 10 |
    Select-Object TimeCreated, Id, RecordId, MachineName
```

```bash
# Wazuh manager
sudo /var/ossec/bin/agent_control -lc
systemctl is-active wazuh-manager wazuh-indexer wazuh-dashboard filebeat
```

Use events 4624 and 4625 for successful and failed logons. Match host, event ID, timestamp, and Windows record ID to the SIEM event after a controlled test.

## Snapshot and file-level recovery

Use guest-flush VSS snapshots for supported Windows Persistent Disks and record the consistency method for each backup. The Linux Wazuh disk used a crash-consistent snapshot. Verify the expected source disks and a `READY` status.

```bash
gcloud compute snapshots list --project="$project" \
  --format='table(name,sourceDisk.basename(),status,storageLocations.list())'
```

For the controlled drill, restore a Wazuh snapshot to a temporary disk and attach the disk read-only as a secondary device. Mount its filesystem read-only and disable journal replay. Restore only the selected public certificate into an empty staging location and compare its SHA-256 against a known-good copy saved beforehand. Remove the temporary disk after the test and verify the original snapshot is still ready. This test validates recovery of a selected file, while service recovery and domain controller recovery require their own acceptance checks.

## Isolated Active Directory system-state restore

This drill recovered a single domain controller's directory and stored Group Policy. The original lab VMs were stopped. A temporary VPC with no peering, internet route, or external VM address held the disposable DC01 copy. The Google Cloud boot snapshot supplied the copy's starting disk. Windows Server Backup wrote the recovery point to a separate `R:` disk, and the restore ran on that same Windows installation.

### 1. Prepare the test objects and record the backup

On the isolated copy, create a disabled synthetic user and an unlinked GPO. Record the user's GUID, the GPO GUID, the registry marker value, and the SHA-256 of the GPO's `Registry.pol` on the backup disk or in the drill notes so you can compare them after reboot.

**Command snippet · elevated PowerShell on the isolated DC01 copy.** Create the two test objects and read their policy file. Install Windows Server Backup and use the separate backup volume to store and catalog the system-state backup.

```powershell
$dc = 'dc01.corp.example.test'
$account = 'state-restore-test'
$key = 'HKLM\Software\Policies\EnterpriseLab\SystemStateDrill'
$marker = [guid]::NewGuid().ToString()

$user = New-ADUser -Name $account -SamAccountName $account -Enabled $false -Server localhost -PassThru
$gpo = New-GPO -Name 'System State Recovery Marker' -Server $dc
Set-GPRegistryValue -Guid $gpo.Id -Key $key -ValueName Marker -Type String -Value $marker -Server $dc

$gpt = '{' + $gpo.Id.ToString().ToUpperInvariant() + '}'
$policyFile = Join-Path (Get-SmbShare -Name SYSVOL).Path "corp.example.test\Policies\$gpt\Machine\Registry.pol"
$user.ObjectGUID
$gpo.Id
$marker
Get-FileHash -LiteralPath $policyFile -Algorithm SHA256

Install-WindowsFeature -Name Windows-Server-Backup
wbadmin start systemstatebackup -backupTarget:R: -quiet
wbadmin get versions -backupTarget:R: -machine:DC01
```

The backup point was **December 11, 2026 at 10:43 a.m. ET**. The guest catalog recorded version `12/11/2026-15:43` in UTC and was ready at **11:57:40 a.m. ET**. After the successful catalog readback, the drill deleted the two synthetic objects on the copy and confirmed that the user, GPO, and SYSVOL policy file were all absent. [Microsoft system-state backup command](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wbadmin-start-systemstatebackup)

**Command snippet · simulated loss on the isolated DC01 copy.** Use the recorded object IDs to remove the markers and check that the three artifacts are absent.

```powershell
Remove-ADUser -Identity $user.ObjectGUID -Server localhost -Confirm:$false
Remove-GPO -Guid $gpo.Id -Server $dc -Confirm:$false
$null -eq (Get-ADUser -Filter { SamAccountName -eq $account } -Server localhost)
$null -eq (Get-GPO -Guid $gpo.Id -Server $dc -ErrorAction SilentlyContinue)
Test-Path -LiteralPath $policyFile  # Expected False
```

### 2. Restore from Directory Services Restore Mode

The copy used a one-time Directory Services Restore Mode (DSRM) boot entry. The boot configuration showed `DsRepair` and the `NTDS` service was stopped when recovery started. The command performed a nonauthoritative restore of AD DS and an authoritative restore of SYSVOL. Use the version from the local backup catalog when repeating the exercise. [Microsoft AD DS and SYSVOL restore guidance](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-perform-nonauthoritative-restore)

**Command snippet · DSRM on the isolated DC01 copy.** Check the boot mode and directory service before running the restore. Windows reported success and requested a restart. The drill then restarted the copy into normal Windows.

```powershell
bcdedit /enum '{current}'
Get-Service NTDS
wbadmin start systemstaterecovery -version:12/11/2026-15:43 -backupTarget:R: -machine:DC01 -authsysvol -quiet
```

![Cropped Windows guest display during the DSRM recovery window](images/ad-system-state/dsrm-guest.jpg)

*Windows guest display during recovery. The boot configuration and NTDS service state supplied the DSRM verification.*

### 3. Verify the user, policy, and recovery time

The original test user returned with the same GUID and disabled state. The original GPO returned with the same GUID and registry marker. The SYSVOL policy file matched the pre-backup SHA-256. AD DS, DNS, Netlogon, and DFS Replication were running, the local LDAP service record resolved, and `SYSVOL` and `NETLOGON` were available. Windows Server Backup's recovery summary confirmed success.

![Cropped Windows Boot Manager screen showing normal Windows Server selected](images/ad-system-state/normal-boot.jpg)

**Command snippet · elevated PowerShell after normal boot.** Enter the recorded GUIDs, registry marker, and SHA-256 from step 1. The GUID lookups verify that the original objects returned, and the comparisons verify the policy setting and file. The remaining commands check services, domain shares, local DNS, and the Windows Server Backup summary.

```powershell
$userId = [guid](Read-Host 'Recorded test user GUID')
$gpoId = [guid](Read-Host 'Recorded test GPO GUID')
$expectedMarker = Read-Host 'Recorded GPO registry marker'
$expectedHash = Read-Host 'Recorded Registry.pol SHA-256'
$dc = 'dc01.corp.example.test'
$key = 'HKLM\Software\Policies\EnterpriseLab\SystemStateDrill'
$gpt = '{' + $gpoId.ToString().ToUpperInvariant() + '}'
$policyFile = Join-Path (Get-SmbShare -Name SYSVOL).Path "corp.example.test\Policies\$gpt\Machine\Registry.pol"

Get-ADUser -Identity $userId -Server localhost | Select-Object SamAccountName, ObjectGUID, Enabled
Get-GPO -Guid $gpoId -Server $dc | Select-Object DisplayName, Id
(Get-GPRegistryValue -Guid $gpoId -Key $key -ValueName Marker -Server $dc).Value -eq $expectedMarker
(Get-FileHash -LiteralPath $policyFile -Algorithm SHA256).Hash -eq $expectedHash
Get-Service NTDS,DNS,Netlogon,DFSR
Get-SmbShare -Name SYSVOL,NETLOGON
Resolve-DnsName _ldap._tcp.dc._msdcs.corp.example.test -Type SRV -Server 127.0.0.1
wbadmin start systemstaterecovery -showsummary
```

![Rendered Windows serial output showing the restored test user, matching Group Policy and SYSVOL checks, and recovery time](images/ad-system-state/verification-console.jpg)

*Rendered excerpt from live Windows serial output after the normal reboot.*

| Milestone | December 11, 2026 |
| --- | --- |
| Cataloged backup point | 10:43 a.m. ET (15:43 UTC) |
| Backup ready | 11:57:40.709 a.m. ET (16:57:40.709 UTC) |
| `wbadmin` restore started | 12:05:27.142 p.m. ET (17:05:27.142 UTC) |
| Directory and policy checks passed | 12:23:13.620 p.m. ET (17:23:13.620 UTC) |
| **Restore command to verified service** | **17 minutes 46.48 seconds** |

The timer covered the restore, normal reboot, and directory and policy checks. Provisioning and backup creation occurred before the timer started. The measured result covers one isolated domain controller and its stored policies. For an IT team, these checks establish whether directory objects and their corresponding policy files recover together and give a measured time to compare with a recovery target. After verification, the lab removed the disposable VM, its disks and provisioning snapshot, and the temporary network. [Microsoft system-state recovery command](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wbadmin-start-systemstaterecovery)
