function ConvertTo-IntuneGroupSummary {
    <#
    .SYNOPSIS
    Converts a Microsoft Graph group object to a summary object.

    .DESCRIPTION
    Maps a Graph group to Id, DisplayName, GroupType (Microsoft365, Security, MailEnabledSecurity, Distribution)
    and IsDynamic (true when the group uses dynamic membership).

    .PARAMETER Group
    The group object returned by Microsoft Graph.

    .EXAMPLE
    ConvertTo-IntuneGroupSummary -Group $graphGroup

    .INPUTS
    PSObject

    .OUTPUTS
    PSCustomObject

    .NOTES
    Part of the Intune User helper functions.
    #>

    [OutputType([PSCustomObject])]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [ValidateNotNull()]
        [PSObject]$Group
    )

    process {
        $groupTypes = @(Get-FirstPropertyValue -InputObject $Group -PropertyNames 'groupTypes' -DefaultValue @())
        $securityEnabled = [bool](Get-FirstPropertyValue -InputObject $Group -PropertyNames 'securityEnabled' -DefaultValue $false)
        $mailEnabled = [bool](Get-FirstPropertyValue -InputObject $Group -PropertyNames 'mailEnabled' -DefaultValue $false)

        $groupType = if ($groupTypes -contains 'Unified') {
            'Microsoft365'
        } elseif ($securityEnabled -and $mailEnabled) {
            'MailEnabledSecurity'
        } elseif ($securityEnabled) {
            'Security'
        } else {
            'Distribution'
        }

        [PSCustomObject]@{
            Id          = Get-FirstPropertyValue -InputObject $Group -PropertyNames 'id'
            DisplayName = Get-FirstPropertyValue -InputObject $Group -PropertyNames 'displayName'
            GroupType   = $groupType
            IsDynamic   = ($groupTypes -contains 'DynamicMembership')
        }
    }
}
