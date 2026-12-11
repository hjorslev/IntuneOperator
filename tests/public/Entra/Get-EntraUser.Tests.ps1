BeforeAll {
    $ModuleRoot = Split-Path -Path (Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent) -Parent
    $PrivateFunctionsPath = Join-Path -Path $ModuleRoot -ChildPath 'src/functions/private'

    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'Get-FirstPropertyValue.ps1')
    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'Invoke-GraphGet.ps1')
    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'ConvertTo-EntraUserSummary.ps1')
    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'ConvertTo-EntraGroupSummary.ps1')
    . (Join-Path -Path $ModuleRoot -ChildPath 'src\functions\public\Entra\Get-EntraUserGroupMembership.ps1')
    . (Join-Path -Path $ModuleRoot -ChildPath 'src\functions\public\Entra\Get-EntraUser.ps1')
}

Describe 'Get-EntraUser' {
    BeforeEach {
        [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
        $userId = 'c1f5d1d7-2d2b-4d8c-9f0a-0d2a3d1e2f3a'
        Mock -CommandName 'Invoke-GraphGet' -MockWith {
            switch -Wildcard ($Uri) {
                '*/manager*' {
                    return @{ id = 'm1'; displayName = 'Boss'; userPrincipalName = 'boss@contoso.com' }
                }
                '*/memberOf/*' {
                    return @{ value = @(
                            @{ id = 'g2'; displayName = 'Zeta'; groupTypes = @('Unified'); securityEnabled = $false; mailEnabled = $true },
                            @{ id = 'g1'; displayName = 'Alpha'; groupTypes = @('DynamicMembership'); securityEnabled = $true; mailEnabled = $false }
                        )
                    }
                }
                '*/transitiveMemberOf/*' {
                    return @{ value = @(@{ id = 'g3'; displayName = 'Nested'; groupTypes = @(); securityEnabled = $true; mailEnabled = $false }) }
                }
                default {
                    return @{
                        id                = 'c1f5d1d7-2d2b-4d8c-9f0a-0d2a3d1e2f3a'
                        displayName       = 'Jane Doe'
                        userPrincipalName = 'jane.doe@contoso.com'
                        mail              = 'jane.doe@contoso.com'
                        department        = 'IT'
                        accountEnabled    = $true
                    }
                }
            }
        }
    }

    It 'Returns standard user info by UPN' {
        $result = Get-EntraUser -UserPrincipalName 'jane.doe@contoso.com'

        $result.DisplayName | Should -Be 'Jane Doe'
        $result.Department | Should -Be 'IT'
        $result.AccountEnabled | Should -BeTrue
        $result.PSObject.TypeNames | Should -Contain 'Entra.User'
        $result.PSObject.Properties.Name | Should -Not -Contain 'Groups'
        Should -Invoke 'Invoke-GraphGet' -Times 1 -Exactly -ParameterFilter { $Uri -like 'https://graph.microsoft.com/v1.0/users/jane.doe%40contoso.com?*' }
    }

    It 'Returns user info by id' {
        $result = Get-EntraUser -UserId $userId

        $result.Id | Should -Be $userId
        Should -Invoke 'Invoke-GraphGet' -ParameterFilter { $Uri -like "https://graph.microsoft.com/v1.0/users/$userId`?*" }
    }

    It 'Includes sorted direct groups with type and dynamic flag' {
        $result = Get-EntraUser -UserId $userId -IncludeGroups

        $result.Groups.DisplayName | Should -Be @('Alpha', 'Zeta')
        $result.Groups[0].GroupType | Should -Be 'Security'
        $result.Groups[0].IsDynamic | Should -BeTrue
        $result.Groups[1].GroupType | Should -Be 'Microsoft365'
    }

    It 'Uses transitiveMemberOf with -Transitive' {
        $result = Get-EntraUser -UserId $userId -Transitive

        $result.Groups.DisplayName | Should -Be 'Nested'
        Should -Invoke 'Invoke-GraphGet' -ParameterFilter { $Uri -like '*/transitiveMemberOf/*' }
    }

    It 'Includes manager by default' {
        $result = Get-EntraUser -UserId $userId

        $result.Manager.UserPrincipalName | Should -Be 'boss@contoso.com'
    }

    It 'Returns null manager when the user has none' {
        Mock -CommandName 'Invoke-GraphGet' -ParameterFilter { $Uri -like '*/manager*' } -MockWith { throw 'Request_ResourceNotFound' }

        $result = Get-EntraUser -UserId $userId

        $result.Manager | Should -BeNullOrEmpty
        $result.DisplayName | Should -Be 'Jane Doe'
    }

    It 'Writes a UserNotFound error when the user does not exist' {
        Mock -CommandName 'Invoke-GraphGet' -MockWith { throw 'Request_ResourceNotFound' }

        { Get-EntraUser -UserPrincipalName 'nobody@contoso.com' -ErrorAction Stop } | Should -Throw -ErrorId 'UserNotFound,Get-EntraUser'
    }

    It 'Delegates group lookup using the resolved user id and requested switch' {
        Mock -CommandName 'Get-EntraUserGroupMembership' -MockWith { }

        $result = Get-EntraUser -UserPrincipalName 'jane.doe@contoso.com' -Transitive

        Should -ActualValue $result.Groups -BeOfType [array]
        $result.Groups.Count | Should -Be 0
        Should -Invoke 'Get-EntraUserGroupMembership' -Times 1 -Exactly -ParameterFilter { $UserId -eq $userId -and $Transitive }
    }

    It 'Does not look up groups unless requested' {
        Mock -CommandName 'Get-EntraUserGroupMembership' -MockWith { }

        Get-EntraUser -UserId $userId | Out-Null

        Should -Invoke 'Get-EntraUserGroupMembership' -Times 0 -Exactly
    }

    It 'Preserves a single group as an array' {
        $result = Get-EntraUser -UserId $userId -Transitive

        Should -ActualValue $result.Groups -BeOfType [array]
        $result.Groups.Count | Should -Be 1
    }

    It 'Reports membership failures with the original identifier' {
        Mock -CommandName 'Get-EntraUserGroupMembership' -MockWith { throw 'Forbidden' }

        { Get-EntraUser -UserPrincipalName 'jane.doe@contoso.com' -IncludeGroups } |
            Should -Throw -ErrorId 'GroupLookupFailed,Get-EntraUser' -ExpectedMessage "*jane.doe@contoso.com*Forbidden*"
    }
}
