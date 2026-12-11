function Get-EntraGroupMember {
    <#
    .SYNOPSIS
    Finds an Entra group by name and returns the group's members.

    .DESCRIPTION
    Resolves one or more Entra groups by display name and queries each group's members
    from Microsoft Graph. Returns one output object per member enriched with group metadata.

    .PARAMETER GroupName
    The Entra group display name to resolve before listing members.

    .EXAMPLE
    Get-EntraGroupMember -GroupName "HR-Admins"

    Resolves the group HR-Admins and returns all members.

    .INPUTS
    System.String

    .OUTPUTS
    PSCustomObject

    .NOTES
    Requires Group.Read.All scope.

    .LINK
    https://hjorslev.github.io/IntuneOperator/Functions/Entra/Get-EntraGroupMember/
    #>

    [OutputType([PSCustomObject])]
    [CmdletBinding(SupportsShouldProcess = $false)]
    param(
        [Parameter(
            Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true,
            HelpMessage = "The display name of the Entra group"
        )]
        [Alias('Name', 'DisplayName')]
        [ValidateNotNullOrEmpty()]
        [string[]]$GroupName
    )

    begin {
        $membersBaseUri = 'https://graph.microsoft.com/v1.0/groups'
        $membersSelect = 'id,displayName,userPrincipalName,mail,deviceId'
    }

    process {
        foreach ($currentGroupName in $GroupName) {
            Write-Verbose -Message "Resolving Entra group by name: $currentGroupName"

            try {
                $groups = Resolve-EntraGroupByName -Name $currentGroupName
            } catch {
                $exception = [Exception]::new("Failed to resolve Entra group '$currentGroupName': $($_.Exception.Message)", $_.Exception)
                $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                    $exception,
                    'GroupLookupFailed',
                    [System.Management.Automation.ErrorCategory]::NotSpecified,
                    $currentGroupName
                )
                $PSCmdlet.ThrowTerminatingError($errorRecord)
            }

            if ($null -eq $groups -or $groups.Count -eq 0) {
                $exception = [Exception]::new("Entra group not found for display name '$currentGroupName'.")
                $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                    $exception,
                    'GroupNotFound',
                    [System.Management.Automation.ErrorCategory]::ObjectNotFound,
                    $currentGroupName
                )
                $PSCmdlet.WriteError($errorRecord)
                continue
            }

            foreach ($group in $groups) {
                $groupId = $group.id
                $groupDisplayName = $group.displayName
                $membersUri = "$membersBaseUri/$groupId/members`?`$select=$membersSelect"

                Write-Verbose -Message "Retrieving members for group '$groupDisplayName' ($groupId)"

                try {
                    $response = Invoke-GraphGet -Uri $membersUri
                } catch {
                    $exception = [Exception]::new("Failed to retrieve members for group '$groupDisplayName' ($groupId): $($_.Exception.Message)", $_.Exception)
                    $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                        $exception,
                        'GroupMembersLookupFailed',
                        [System.Management.Automation.ErrorCategory]::NotSpecified,
                        $groupId
                    )
                    $PSCmdlet.WriteError($errorRecord)
                    continue
                }

                # Normalize Graph list/single response before mapping output objects.
                $members = @()
                if ($null -ne $response) {
                    if ($null -ne $response.value) {
                        $members = @($response.value)
                    } else {
                        $members = @($response)
                    }
                }

                foreach ($member in $members) {
                    if ($null -eq $member) {
                        continue
                    }

                    $memberType = $null
                    if ($null -ne $member.'@odata.type') {
                        $memberType = [string]$member.'@odata.type'
                        if ($memberType -like '#microsoft.graph.*') {
                            $memberType = $memberType.Substring('#microsoft.graph.'.Length)
                        }
                    }

                    [PSCustomObject]@{
                        GroupId           = $groupId
                        GroupDisplayName  = $groupDisplayName
                        MemberId          = $member.id
                        MemberDisplayName = $member.displayName
                        MemberType        = $memberType
                        UserPrincipalName = $member.userPrincipalName
                        Mail              = $member.mail
                        DeviceId          = $member.deviceId
                    }
                }
            }
        }
    } # Process
} # Cmdlet
