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
