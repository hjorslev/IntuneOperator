function Get-EntraUserGroupMembership {
    <#
    .SYNOPSIS
    Gets an Entra user's group memberships.

    .DESCRIPTION
    Queries Microsoft Graph for direct group memberships. Use -Transitive to include
    nested memberships. Requires an established Graph connection with the
    User.Read.All and GroupMember.Read.All scopes.

    .PARAMETER UserId
    The Entra user object identifier (GUID).

    .PARAMETER UserPrincipalName
    The user principal name (UPN).

    .PARAMETER Transitive
    Includes nested group memberships.

    .EXAMPLE
    Get-EntraUserGroupMembership -UserPrincipalName '<UserPrincipalName>'

    Returns the user's direct groups.

    .EXAMPLE
    Get-EntraUserGroupMembership -UserId 'c1f5d1d7-2d2b-4d8c-9f0a-0d2a3d1e2f3a' -Transitive

    Returns the user's direct and nested groups.

    .INPUTS
    System.String (UserPrincipalName via pipeline; UserId or UserPrincipalName by property name)

    .OUTPUTS
    PSCustomObject with Id, DisplayName, GroupType and IsDynamic, sorted by DisplayName.

    .LINK
    https://hjorslev.github.io/IntuneOperator/Functions/Entra/Get-EntraUserGroupMembership/

    .LINK
    https://hjorslev.github.io/IntuneOperator/Functions/Entra/Get-EntraUser/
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
        [switch]$Transitive
    )

    begin {
        $baseUri = 'https://graph.microsoft.com/v1.0/users'
        $groupSelect = 'id,displayName,groupTypes,securityEnabled,mailEnabled'
    }

    process {
        $identifier = if ($PSCmdlet.ParameterSetName -eq 'ById') { $UserId } else { $UserPrincipalName }
        $escaped = [System.Uri]::EscapeDataString($identifier)
        $relation = if ($Transitive) { 'transitiveMemberOf' } else { 'memberOf' }

        try {
            $response = Invoke-GraphGet -Uri "$baseUri/$escaped/$relation/microsoft.graph.group?`$select=$groupSelect"
        } catch {
            $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                [Exception]::new("Failed to retrieve group memberships for '$identifier': $($_.Exception.Message)", $_.Exception),
                'GroupLookupFailed',
                [System.Management.Automation.ErrorCategory]::NotSpecified,
                $identifier
            )
            $PSCmdlet.ThrowTerminatingError($errorRecord)
        }

        $response.value | Where-Object { $null -ne $_ } | ConvertTo-EntraGroupSummary | Sort-Object -Property DisplayName
    }
}
