BeforeAll {
    $ModuleRoot = Split-Path -Path (Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent) -Parent
    $PublicFunctionPath = Join-Path -Path $ModuleRoot -ChildPath 'src\functions\public\Entra\Get-EntraGroupMember.ps1'
    $PrivateFunctionsPath = Join-Path -Path $ModuleRoot -ChildPath 'src\functions\private'

    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'Resolve-EntraGroupByName.ps1')
    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'Invoke-GraphGet.ps1')

    . $PublicFunctionPath
}

Describe 'Get-EntraGroupMember' {
    Context 'When group is found and has members' {
        BeforeEach {
            [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
            $testGroupName = 'HR-Admins'
            [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
            $mockGroup = [PSCustomObject]@{
                id          = '11111111-2222-3333-4444-555555555555'
                displayName = $testGroupName
            }

            [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
            $mockUserMember = [PSCustomObject]@{
                id                = '99999999-8888-7777-6666-555555555555'
                displayName       = 'Jane Doe'
                userPrincipalName = 'jane.doe@contoso.com'
                mail              = 'jane.doe@contoso.com'
                '@odata.type'     = '#microsoft.graph.user'
            }

            [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
            $mockDeviceMember = [PSCustomObject]@{
                id            = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
                displayName   = 'PC-001'
                deviceId      = 'bbbbbbbb-cccc-dddd-eeee-ffffffffffff'
                '@odata.type' = '#microsoft.graph.device'
            }
        }

        It 'Should return one output object per group member' {
            Mock -CommandName 'Resolve-EntraGroupByName' -MockWith { return @($mockGroup) }
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @($mockUserMember, $mockDeviceMember) } }

            $result = Get-EntraGroupMember -GroupName $testGroupName

            $result | Should -Not -BeNullOrEmpty
            $result.Count | Should -Be 2
            $result[0].GroupDisplayName | Should -Be $testGroupName
            $result[0].MemberDisplayName | Should -Be 'Jane Doe'
            $result[0].MemberType | Should -Be 'user'
            $result[1].MemberDisplayName | Should -Be 'PC-001'
            $result[1].MemberType | Should -Be 'device'
        }

        It 'Should call Resolve-EntraGroupByName and members endpoint once' {
            Mock -CommandName 'Resolve-EntraGroupByName' -MockWith { return @($mockGroup) }
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @($mockUserMember) } }

            Get-EntraGroupMember -GroupName $testGroupName | Out-Null

            Assert-MockCalled -CommandName 'Resolve-EntraGroupByName' -Times 1 -Exactly -Scope It
            Assert-MockCalled -CommandName 'Invoke-GraphGet' -Times 1 -Exactly -Scope It
            Assert-MockCalled -CommandName 'Invoke-GraphGet' -ParameterFilter {
                $Uri -match [regex]::Escape("/groups/$($mockGroup.id)/members")
            } -Times 1 -Exactly -Scope It
        }

        It 'Should accept GroupName from pipeline by property name' {
            $pipelineObject = [PSCustomObject]@{ GroupName = $testGroupName }
            Mock -CommandName 'Resolve-EntraGroupByName' -MockWith { return @($mockGroup) }
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @($mockUserMember) } }

            $result = $pipelineObject | Get-EntraGroupMember

            $result | Should -Not -BeNullOrEmpty
            $result.GroupDisplayName | Should -Be $testGroupName
        }
    }

    Context 'When group is not found' {
        It 'Should return nothing and write GroupNotFound error' {
            Mock -CommandName 'Resolve-EntraGroupByName' -MockWith { return @() }
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @() } }

            $result = Get-EntraGroupMember -GroupName 'Unknown-Group' -ErrorAction SilentlyContinue -ErrorVariable groupNotFoundError

            $result | Should -BeNullOrEmpty
            $groupNotFoundError | Should -Not -BeNullOrEmpty
            $groupNotFoundError[0].FullyQualifiedErrorId | Should -Match 'GroupNotFound'
            Assert-MockCalled -CommandName 'Invoke-GraphGet' -Times 0 -Exactly -Scope It
        }
    }

    Context 'When resolving group fails unexpectedly' {
        It 'Should throw a terminating GroupLookupFailed error' {
            Mock -CommandName 'Resolve-EntraGroupByName' -MockWith { throw 'ServiceUnavailable: 503' }

            { Get-EntraGroupMember -GroupName 'HR-Admins' -ErrorAction Stop } | Should -Throw
        }
    }

    Context 'When members lookup fails for a group' {
        It 'Should write non-terminating GroupMembersLookupFailed error and continue' {
            $mockGroup = [PSCustomObject]@{
                id          = '11111111-2222-3333-4444-555555555555'
                displayName = 'HR-Admins'
            }
            Mock -CommandName 'Resolve-EntraGroupByName' -MockWith { return @($mockGroup) }
            Mock -CommandName 'Invoke-GraphGet' -MockWith { throw 'Forbidden: 403' }

            { Get-EntraGroupMember -GroupName 'HR-Admins' -ErrorAction SilentlyContinue | Out-Null } | Should -Not -Throw
            Assert-MockCalled -CommandName 'Invoke-GraphGet' -Times 1 -Exactly -Scope It
        }
    }
}

