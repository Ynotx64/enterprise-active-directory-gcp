# Infrastructure and verification

```mermaid
flowchart LR
    Admin[Lab administrator] --> IAP[Google Cloud IAP]
    IAP --> DC[DC01 · AD DS and DNS]
    IAP --> FS[FS01 · SMB]
    IAP --> Client[CLIENT01 · domain member]
    IAP --> Wazuh[WAZUH01 · SIEM]
    Client -->|DNS and domain authentication| DC
    Client -->|SMB TCP 445| FS
    DC -->|Agent TCP 1514| Wazuh
    FS -->|Agent TCP 1514| Wazuh
    Client -->|Agent TCP 1514| Wazuh
```

Use a dedicated project and a private subnet with no external VM interfaces. Give the named lab hosts stable private addresses. Allow IAP TCP forwarding for Windows RDP and Linux SSH, using IAM permissions and rules targeted to the appropriate hosts. Review the complete effective policy for overlaps. A separate narrow rule cannot override a broader ingress allow.

| Example host | Illustrative private IP |
| --- | --- |
| DC01 | `10.50.0.10` |
| FS01 | `10.50.0.20` |
| CLIENT01 | `10.50.0.30` |
| WAZUH01 | `10.50.0.40` |

```bash
project='YOUR_LAB_PROJECT'
region='YOUR_REGION'
subnet='YOUR_SUBNET'
gcloud compute instances list --project="$project" \
  --format='table(name,status,zone.basename(),networkInterfaces[0].networkIP,networkInterfaces[0].accessConfigs[0].natIP)'
gcloud compute networks subnets describe "$subnet" --project="$project" --region="$region"
gcloud compute firewall-rules list --project="$project" \
  --format='table(name,direction,sourceRanges.list(),targetTags.list(),disabled)'
```

```powershell
# DC01
Get-ADDomain | Select-Object DNSRoot, NetBIOSName
Get-SmbShare -Name SYSVOL, NETLOGON
Resolve-DnsName _ldap._tcp.dc._msdcs.corp.example.test -Type SRV

# CLIENT01
Get-CimInstance Win32_ComputerSystem | Select-Object Name, Domain, PartOfDomain
Test-ComputerSecureChannel -Server dc01.corp.example.test
Test-NetConnection fs01.corp.example.test -Port 445
```

The infrastructure inventory, host roles, and network checks provide a baseline for triage and recovery planning.
