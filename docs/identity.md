# Identity, Group Policy, and file services

Create department OUs and global security groups for IT, HR, Finance, Operations, and Sales. Stage standard employees as disabled accounts and keep administrator identities separate. The provisioner expects group names such as `GG-HR-Employees` and the department OUs used by the script.

Set both the share permission and NTFS permission on FS01. The HR group receives change access on its SMB share and Modify permission on the directory. Validate an authorized HR session and a denied Finance session from a domain-joined endpoint. Use separate sign-in sessions when comparing access. Cached SMB connections can otherwise reuse a previous identity.

```powershell
# DC01
Get-ADGroupMember -Identity GG-HR-Employees
Get-ADDefaultDomainPasswordPolicy | Select-Object MinPasswordLength, LockoutThreshold, LockoutDuration

# FS01
Get-SmbShare -Name HR | Select-Object Name, Path, EncryptData
Get-SmbShareAccess -Name HR
(Get-Acl -LiteralPath 'C:\DepartmentShares\HR').Access

# CLIENT01
gpresult /scope computer /r
Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name InactivityTimeoutSecs
```

The lab demonstrated a 900-second inactivity timeout and a ten-attempt domain lockout. Use disposable identities to verify the expected outcomes in an isolated environment. The onboarding and offboarding cases validate entitlement changes with a fresh authentication attempt.
