[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('IT', 'HR', 'FIN', 'OPS', 'SALES')]
    [string]$Department,

    [Parameter(Mandatory)]
    [ValidateRange(1, 999)]
    [int]$EmployeeNumber
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

if ($env:COMPUTERNAME -ne 'DC01') { throw 'Run this lab provisioning script on DC01.' }
$server = 'localhost'
$domain = Get-ADDomain -Server $server
if ($domain.DNSRoot -ne 'corp.example.test') { throw 'Unexpected directory domain.' }

$departmentNames = @{
    IT = 'IT Department'
    HR = 'Human Resources'
    FIN = 'Finance'
    OPS = 'Operations'
    SALES = 'Sales'
}
$code = $Department.ToUpperInvariant()
$label = $departmentNames[$code]
$number = '{0:00}' -f $EmployeeNumber
$sam = '{0}.employee{1}' -f $code.ToLowerInvariant(), $number
$upn = '{0}@{1}' -f $sam, $domain.DNSRoot
$displayName = '{0} Lab Employee {1}' -f $code, $number
$ou = "OU=$label,$($domain.DistinguishedName)"
$groupName = "GG-$code-Employees"
$automationTag = 'Phase Three Demo synthetic lab account'
$allowedTags = @('Phase Two Demo synthetic lab account', $automationTag)

Get-ADOrganizationalUnit -Identity $ou -Server $server | Out-Null
$group = Get-ADGroup -Identity $groupName -Server $server
if ($group.DistinguishedName -ne "CN=$groupName,$ou" -or $group.GroupCategory -ne 'Security' -or $group.GroupScope -ne 'Global') {
    throw "Unexpected definition for $groupName."
}

try { $user = Get-ADUser -Identity $sam -Properties Department,Description -Server $server }
catch [Microsoft.ActiveDirectory.Management.ADIdentityNotFoundException] { $user = $null }
$outcome = 'Unchanged'
if (-not $user) {
    if (-not $PSCmdlet.ShouldProcess($upn, 'Create a disabled synthetic employee')) { return }
    $user = New-ADUser -Name $displayName -DisplayName $displayName -SamAccountName $sam -UserPrincipalName $upn -Department $label -Description $automationTag -Path $ou -Enabled $false -Server $server -PassThru
    $outcome = 'Created'
} elseif ($user.Enabled -or $user.Description -notin $allowedTags -or $user.Department -ne $label -or $user.UserPrincipalName -ne $upn -or $user.DistinguishedName -ne "CN=$displayName,$ou") {
    throw "Existing user $sam differs from the staged synthetic account."
}

$isMember = Get-ADGroupMember -Identity $group -Server $server | Where-Object DistinguishedName -eq $user.DistinguishedName
if (-not $isMember) {
    if (-not $PSCmdlet.ShouldProcess("$sam -> $groupName", 'Add department security group membership')) { return }
    Add-ADGroupMember -Identity $group -Members $user -Server $server
    if ($outcome -ne 'Created') { $outcome = 'MembershipAdded' }
}

$verified = Get-ADUser -Identity $sam -Properties MemberOf -Server $server
if ($verified.Enabled -or $verified.MemberOf -notcontains $group.DistinguishedName) { throw "Verification failed for $sam." }

[pscustomobject]@{
    User = $sam
    Department = $label
    Group = $groupName
    Enabled = $verified.Enabled
    Outcome = $outcome
}
