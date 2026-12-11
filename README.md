# Enterprise Active Directory lab on Google Cloud

A portfolio lab for Windows infrastructure, identity administration, help-desk troubleshooting, security monitoring, and recovery. The lab models five business departments with 25 synthetic identities. The public examples use `corp.example.test`, symbolic resource names, and illustrative private addresses.

| Component | Responsibility |
| --- | --- |
| DC01 | Active Directory Domain Services, DNS, organizational units, and Group Policy |
| FS01 | Departmental SMB shares protected by share and NTFS permissions |
| CLIENT01 | Domain-joined endpoint for policy, authentication, and access checks |
| WAZUH01 | Wazuh manager, indexer, dashboard, and local Linux monitoring |

## Walkthrough

1. [Infrastructure and verification](docs/infrastructure.md) covers project isolation, the private VPC, IAP, and host-specific checks.
2. [Identity, Group Policy, and file services](docs/identity.md) covers staged accounts, least privilege, departmental shares, and effective policy checks.
3. [Help-desk case registry](docs/helpdesk.md) summarizes ten resolved synthetic cases and the verification that supported each closure.
4. [Monitoring and recovery](docs/monitoring-recovery.md) covers Windows log forwarding, snapshot verification, and recovery drills for a Wazuh file and [Active Directory system state](docs/monitoring-recovery.md#isolated-active-directory-system-state-restore).

The [PowerShell provisioner](scripts/Provision-LabEmployee.ps1) demonstrates a guarded, repeatable operation for one disabled synthetic identity. It expects the lab OUs and global security groups to exist. Start on DC01 with elevated Windows PowerShell and the Active Directory module.

```powershell
.\scripts\Provision-LabEmployee.ps1 -Department HR -EmployeeNumber 6 -WhatIf
```

The release includes the provisioning example and verification procedures. Building the infrastructure and configuring services require an authorized disposable lab. The recovery walkthrough verifies a certificate from a Wazuh snapshot and shows how an isolated DC01 copy recovered a test user, Group Policy, and SYSVOL from a system-state backup.
