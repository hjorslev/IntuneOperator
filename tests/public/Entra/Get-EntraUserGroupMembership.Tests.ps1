BeforeAll {
    $ModuleRoot = Split-Path -Path (Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent) -Parent
    $PrivateFunctionsPath = Join-Path -Path $ModuleRoot -ChildPath 'src\functions\private'

    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'Get-FirstPropertyValue.ps1')
    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'Invoke-GraphGet.ps1')
    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'ConvertTo-EntraGroupSummary.ps1')
    . (Join-Path -Path $ModuleRoot -ChildPath 'src\functions\public\Entra\Get-EntraUserGroupMembership.ps1')
}

Describe 'Get-EntraUserGroupMembership' {
    BeforeEach {
        [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
        $userId = 'c1f5d1d7-2d2b-4d8c-9f0a-0d2a3d1e2f3a'
        Mock -CommandName 'Invoke-GraphGet' -MockWith {
            return @{ value = @(
                    @{ id = 'g2'; displayName = 'Zeta'; groupTypes = @('Unified'); securityEnabled = $false; mailEnabled = $true },
                    $null,
                    @{ id = 'g1'; displayName = 'Alpha'; groupTypes = @('DynamicMembership'); securityEnabled = $true; mailEnabled = $false }
                )
            }
        }
    }

    It 'Returns sorted direct memberships by id with group summaries' {
        $result = @(Get-EntraUserGroupMembership -UserId $userId)

        $result.DisplayName | Should -Be @('Alpha', 'Zeta')
        $result[0].Id | Should -Be 'g1'
        $result[0].GroupType | Should -Be 'Security'
        $result[0].IsDynamic | Should -BeTrue
        $result[1].GroupType | Should -Be 'Microsoft365'
        $result[1].IsDynamic | Should -BeFalse
        Should -Invoke 'Invoke-GraphGet' -Times 1 -Exactly -ParameterFilter {
            $Uri -eq "https://graph.microsoft.com/v1.0/users/$userId/memberOf/microsoft.graph.group?`$select=id,displayName,groupTypes,securityEnabled,mailEnabled"
        }
    }

    It 'Escapes a UPN and selects transitive memberships' {
        Get-EntraUserGroupMembership -UserPrincipalName 'jane+test@contoso.com' -Transitive | Out-Null

        Should -Invoke 'Invoke-GraphGet' -Times 1 -Exactly -ParameterFilter {
            $Uri -like 'https://graph.microsoft.com/v1.0/users/jane%2Btest%40contoso.com/transitiveMemberOf/microsoft.graph.group?*'
        }
    }

    It 'Accepts UPNs by pipeline and user ids by property name' {
        'jane@contoso.com', 'john@contoso.com' | Get-EntraUserGroupMembership | Out-Null
        [PSCustomObject]@{ Id = $userId } | Get-EntraUserGroupMembership | Out-Null

        Should -Invoke 'Invoke-GraphGet' -Times 3 -Exactly
        Should -Invoke 'Invoke-GraphGet' -Times 1 -Exactly -ParameterFilter { $Uri -like "*/$userId/memberOf/*" }
    }

    It 'Accepts a user object containing both id and UPN' {
        [PSCustomObject]@{ Id = $userId; UserPrincipalName = 'jane@contoso.com' } |
            Get-EntraUserGroupMembership | Out-Null

        Should -Invoke 'Invoke-GraphGet' -Times 1 -Exactly -ParameterFilter { $Uri -like '*/jane%40contoso.com/memberOf/*' }
    }

    It 'Returns no groups for an empty response' {
        Mock -CommandName 'Invoke-GraphGet' -MockWith { return @{ value = @() } }

        @(Get-EntraUserGroupMembership -UserId $userId).Count | Should -Be 0
    }

    It 'Surfaces Graph failures with the identifier' {
        Mock -CommandName 'Invoke-GraphGet' -MockWith { throw 'Forbidden' }

        { Get-EntraUserGroupMembership -UserId $userId } |
            Should -Throw -ErrorId 'GroupLookupFailed,Get-EntraUserGroupMembership' -ExpectedMessage "*$userId*Forbidden*"
    }
}
