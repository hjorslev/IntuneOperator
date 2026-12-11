#SkipTest:PublicHelpLink:GitHub Pages is the canonical documentation site for this module
#Requires -Modules @{ ModuleName = 'Microsoft.Graph.Authentication'; ModuleVersion = '2.28.0' }

function Get-IntuneUser {
    <#
    .SYNOPSIS
    Looks up an Entra ID user and returns standard information and, optionally, group memberships.

    .DESCRIPTION
    Uses Microsoft Graph (v1.0) to read a user by object ID or user principal name.
    With -IncludeGroups the user's group memberships are added as a Groups property.
    With -Transitive the memberships include nested groups.
    The user's manager is always included as a Manager property (null when the user has none).

    Scopes (minimum):
        - User.Read.All
        - GroupMember.Read.All (for -IncludeGroups / -Transitive)

    .PARAMETER UserId
    The Entra ID user object identifier (GUID). Parameter set: ById.

    .PARAMETER UserPrincipalName
    The user principal name (UPN). Parameter set: ByUserPrincipalName.

    .PARAMETER IncludeGroups
    Adds a Groups property with the user's group memberships (Id, DisplayName, GroupType, IsDynamic).

    .PARAMETER Transitive
    Includes nested group memberships. Implies -IncludeGroups.

    .EXAMPLE
    Connect-MgGraph -Scopes "User.Read.All","GroupMember.Read.All"
    Get-IntuneUser -UserPrincipalName "jane.doe@contoso.com"

    Returns standard information about the user.

    .EXAMPLE
    Get-IntuneUser -UserPrincipalName "jane.doe@contoso.com" -IncludeGroups | Select-Object -ExpandProperty Groups

    Lists the groups the user is a direct member of.

    .EXAMPLE
    Get-IntuneUser -UserId "c1f5d1d7-2d2b-4d8c-9f0a-0d2a3d1e2f3a" -Transitive

    Returns the user with nested group memberships.

    .INPUTS
    System.String (UserId or UserPrincipalName via pipeline/property name)

    .OUTPUTS
    PSCustomObject with the following properties
    - Id, DisplayName, UserPrincipalName, Mail, GivenName, Surname
    - JobTitle, Department, CompanyName, OfficeLocation, UsageLocation
    - AccountEnabled, UserType, CreatedDateTime, OnPremisesSyncEnabled, LastPasswordChangeDateTime
    - Manager (Id, DisplayName, UserPrincipalName)
    - Groups (with -IncludeGroups or -Transitive)

    .LINK
    https://hjorslev.github.io/IntuneOperator/Functions/User/Get-IntuneUser/

    .NOTES
    Uses Microsoft Graph /v1.0 endpoints.
    #>

    [OutputType([PSCustomObject])]
    [CmdletBinding(DefaultParameterSetName = 'ByUserPrincipalName')]
    param(
        [Parameter(
            ParameterSetName = 'ById',
            Mandatory = $true,
            ValueFromPipelineByPropertyName = $true
        )]
        [ValidatePattern('^[0-9a-fA-F]{8}\-[0-9a-fA-F]{4}\-[0-9a-fA-F]{4}\-[0-9a-fA-F]{4}\-[0-9a-fA-F]{12}$')]
        [Alias('Id')]
        [string]$UserId,

        [Parameter(
            ParameterSetName = 'ByUserPrincipalName',
            Mandatory = $true,
            Position = 0,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true
        )]
        [ValidateNotNullOrEmpty()]
        [Alias('UPN')]
        [string]$UserPrincipalName,

        [Parameter()]
        [switch]$IncludeGroups,

        [Parameter()]
        [switch]$Transitive
    )

    begin {
        $baseUri = 'https://graph.microsoft.com/v1.0/users'
        $select = 'id,displayName,userPrincipalName,mail,givenName,surname,jobTitle,department,companyName,officeLocation,usageLocation,accountEnabled,userType,createdDateTime,onPremisesSyncEnabled,lastPasswordChangeDateTime'
        $groupSelect = 'id,displayName,groupTypes,securityEnabled,mailEnabled'
    }

    process {
        $identifier = if ($PSCmdlet.ParameterSetName -eq 'ById') { $UserId } else { $UserPrincipalName }
        $escaped = [System.Uri]::EscapeDataString($identifier)

        try {
            $graphUser = Invoke-GraphGet -Uri "$baseUri/${escaped}?`$select=$select"
        } catch {
            $errorMessage = $_.Exception.Message
            $isNotFound = $errorMessage -match 'Request_ResourceNotFound|NotFound|404'
            if ($isNotFound) {
                $message = "User not found: '$identifier'. $errorMessage"
                $errorId = 'UserNotFound'
                $category = [System.Management.Automation.ErrorCategory]::ObjectNotFound
            } else {
                $message = "Failed to look up user '$identifier': $errorMessage"
                $errorId = 'UserLookupFailed'
                $category = [System.Management.Automation.ErrorCategory]::NotSpecified
            }
            $ErrorRecord = [System.Management.Automation.ErrorRecord]::new(
                [Exception]::new($message, $_.Exception), $errorId, $category, $identifier
            )
            $PSCmdlet.WriteError($ErrorRecord)
            return
        }

        $summary = ConvertTo-IntuneUserSummary -User $graphUser

        try {
            $manager = Invoke-GraphGet -Uri "$baseUri/$($summary.Id)/manager?`$select=id,displayName,userPrincipalName"
            $managerValue = [PSCustomObject]@{
                Id                = Get-FirstPropertyValue -InputObject $manager -PropertyNames 'id'
                DisplayName       = Get-FirstPropertyValue -InputObject $manager -PropertyNames 'displayName'
                UserPrincipalName = Get-FirstPropertyValue -InputObject $manager -PropertyNames 'userPrincipalName'
            }
        } catch {
            # Users without a manager return 404
            Write-Verbose -Message "No manager found for '$identifier': $($_.Exception.Message)"
            $managerValue = $null
        }
        Add-Member -InputObject $summary -MemberType NoteProperty -Name 'Manager' -Value $managerValue

        if ($IncludeGroups -or $Transitive) {
            $relation = if ($Transitive) { 'transitiveMemberOf' } else { 'memberOf' }
            try {
                $response = Invoke-GraphGet -Uri "$baseUri/$($summary.Id)/$relation/microsoft.graph.group?`$select=$groupSelect"
            } catch {
                $ErrorRecord = [System.Management.Automation.ErrorRecord]::new(
                    [Exception]::new("Failed to retrieve group memberships for '$identifier': $($_.Exception.Message)", $_.Exception),
                    'GroupLookupFailed',
                    [System.Management.Automation.ErrorCategory]::NotSpecified,
                    $identifier
                )
                $PSCmdlet.ThrowTerminatingError($ErrorRecord)
            }

            $groups = @($response.value | Where-Object { $null -ne $_ } | ConvertTo-IntuneGroupSummary | Sort-Object -Property DisplayName)
            Add-Member -InputObject $summary -MemberType NoteProperty -Name 'Groups' -Value $groups
        }

        $summary
    }
}
