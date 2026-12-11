function ConvertTo-IntuneUserSummary {
    <#
    .SYNOPSIS
    Converts a Microsoft Graph user object to a summary object.

    .DESCRIPTION
    Maps the Graph user properties to a flat PSCustomObject with PascalCase property names.
    Manager and Groups are added by the caller when requested.

    .PARAMETER User
    The user object returned by Microsoft Graph.

    .EXAMPLE
    ConvertTo-IntuneUserSummary -User $graphUser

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
        [PSObject]$User
    )

    process {
        [PSCustomObject]@{
            PSTypeName                 = 'Intune.User'
            Id                         = Get-FirstPropertyValue -InputObject $User -PropertyNames 'id'
            DisplayName                = Get-FirstPropertyValue -InputObject $User -PropertyNames 'displayName'
            UserPrincipalName          = Get-FirstPropertyValue -InputObject $User -PropertyNames 'userPrincipalName'
            Mail                       = Get-FirstPropertyValue -InputObject $User -PropertyNames 'mail'
            GivenName                  = Get-FirstPropertyValue -InputObject $User -PropertyNames 'givenName'
            Surname                    = Get-FirstPropertyValue -InputObject $User -PropertyNames 'surname'
            JobTitle                   = Get-FirstPropertyValue -InputObject $User -PropertyNames 'jobTitle'
            Department                 = Get-FirstPropertyValue -InputObject $User -PropertyNames 'department'
            CompanyName                = Get-FirstPropertyValue -InputObject $User -PropertyNames 'companyName'
            OfficeLocation             = Get-FirstPropertyValue -InputObject $User -PropertyNames 'officeLocation'
            UsageLocation              = Get-FirstPropertyValue -InputObject $User -PropertyNames 'usageLocation'
            AccountEnabled             = Get-FirstPropertyValue -InputObject $User -PropertyNames 'accountEnabled'
            UserType                   = Get-FirstPropertyValue -InputObject $User -PropertyNames 'userType'
            CreatedDateTime            = Get-FirstPropertyValue -InputObject $User -PropertyNames 'createdDateTime'
            OnPremisesSyncEnabled      = [bool](Get-FirstPropertyValue -InputObject $User -PropertyNames 'onPremisesSyncEnabled' -DefaultValue $false)
            LastPasswordChangeDateTime = Get-FirstPropertyValue -InputObject $User -PropertyNames 'lastPasswordChangeDateTime'
        }
    }
}
