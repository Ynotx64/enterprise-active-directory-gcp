# Help-desk case registry

The labels below are public aliases for resolved exercises in a ServiceNow developer instance. Each records a symptom, the decision made, and the evidence that supported closure.

| Case | Report | Resolution and verification |
| --- | --- | --- |
| LAB-01 | Account locked | Verified Windows event 4740 and read back the unlocked account state. |
| LAB-02 | Finance could not open HR share | Confirmed the expected denial using share permissions, NTFS permissions, and group membership. |
| LAB-03 | HR employee could not open HR share | Restored authorized HR group membership and performed a fresh SMB read/write test. |
| LAB-04 | Forgotten password | Reset a synthetic account, verified a fresh authentication event, and returned the account to its lab staging state. |
| LAB-05 | Workstation could not resolve the domain controller | Corrected the client resolver, then verified the host record and AD LDAP SRV record. |
| LAB-06 | Workstation lost domain trust | Re-enabled the existing computer account in the simulated failure, verified the secure channel, and tested a domain sign-in. |
| LAB-07 | Computer GPO did not apply | Re-enabled the test link, refreshed the endpoint, verified the applied policy and test marker, and removed the temporary GPO. |
| LAB-08 | Workstation could not reach FS01 over SMB | Removed the scoped test firewall rule, then verified TCP 445 and an SMB session. |
| LAB-09 | Onboard an HR employee | Provisioned a synthetic identity and verified allowed HR access and denied Finance access during a controlled login. |
| LAB-10 | Offboard an HR employee | Disabled the account, removed the HR entitlement, ended the test session, and confirmed a fresh sign-in was rejected. |

```powershell
# DC01 | Review recent account lockouts
Get-WinEvent -FilterHashtable @{LogName = 'Security'; Id = 4740} -MaxEvents 5 |
    Select-Object TimeCreated, Id, RecordId

# CLIENT01 | Distinguish DNS, domain trust, and SMB reachability
Resolve-DnsName dc01.corp.example.test -Type A -DnsOnly
Test-ComputerSecureChannel -Server dc01.corp.example.test
Test-NetConnection fs01.corp.example.test -Port 445
```

The service-desk workflow records the diagnostic findings in internal work notes and the verified outcome in resolution information. The lab used the `Solution provided` resolution code and reopened the saved record to confirm `Resolved`.
