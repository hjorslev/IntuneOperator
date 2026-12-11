BeforeAll {
    $ModuleRoot = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent
    $PrivateFunctionsPath = Join-Path -Path $ModuleRoot -ChildPath 'src\functions\private'

    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'Invoke-GraphGet.ps1')
    . (Join-Path -Path $PrivateFunctionsPath -ChildPath 'Resolve-EntraGroupByName.ps1')
}

Describe 'Resolve-EntraGroupByName' {
    Context 'When the filtered query succeeds and a match is found' {
        BeforeEach {
            [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
            $testGroupName = 'HR-Admins'
            [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
            $mockGroup = [PSCustomObject]@{
                id              = '11111111-2222-3333-4444-555555555555'
                displayName     = $testGroupName
                description     = 'HR administrators'
                mail            = 'hr-admins@contoso.com'
                mailEnabled     = $true
                securityEnabled = $true
                groupTypes      = @()
            }
        }

        It 'Should return the matching group object' {
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @($mockGroup) } }

            $result = Resolve-EntraGroupByName -Name $testGroupName

            $result | Should -Not -BeNullOrEmpty
            $result.id | Should -Be $mockGroup.id
            $result.displayName | Should -Be $testGroupName
            $result.mail | Should -Be $mockGroup.mail
            $result.securityEnabled | Should -BeTrue
        }

        It 'Should call Invoke-GraphGet with filter and select query first' {
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @($mockGroup) } }

            Resolve-EntraGroupByName -Name $testGroupName | Out-Null

            Assert-MockCalled -CommandName 'Invoke-GraphGet' -Times 1 -Exactly -Scope It
            Assert-MockCalled -CommandName 'Invoke-GraphGet' -ParameterFilter {
                $Uri -match [regex]::Escape('$filter=') -and $Uri -match [regex]::Escape('$select=')
            } -Times 1 -Exactly -Scope It
        }

        It 'Should accept Name from pipeline' {
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @($mockGroup) } }

            $result = $testGroupName | Resolve-EntraGroupByName

            $result | Should -Not -BeNullOrEmpty
            $result.displayName | Should -Be $testGroupName
        }

        It 'Should accept Name from pipeline by property name' {
            $pipelineObject = [PSCustomObject]@{ Name = $testGroupName }
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @($mockGroup) } }

            $result = $pipelineObject | Resolve-EntraGroupByName

            $result | Should -Not -BeNullOrEmpty
            $result.displayName | Should -Be $testGroupName
        }
    }

    Context 'When the filtered query returns BadRequest (fallback behaviour)' {
        BeforeEach {
            [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
            $testGroupName = 'IT-Support'
            [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
            $mockGroup = [PSCustomObject]@{
                id              = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
                displayName     = $testGroupName
                description     = 'IT support group'
                mail            = 'it-support@contoso.com'
                mailEnabled     = $false
                securityEnabled = $true
                groupTypes      = @()
            }
        }

        It 'Should fall back to the next candidate URI and return the matched group' {
            $script:fallbackCallCount = 0
            Mock -CommandName 'Invoke-GraphGet' -MockWith {
                $script:fallbackCallCount++
                if ($script:fallbackCallCount -eq 1) { throw 'BadRequest: 400' }
                return [PSCustomObject]@{ value = @($mockGroup) }
            }

            $result = Resolve-EntraGroupByName -Name $testGroupName

            $result | Should -Not -BeNullOrEmpty
            $result.displayName | Should -Be $testGroupName
        }

        It 'Should throw when all candidate URIs return BadRequest' {
            Mock -CommandName 'Invoke-GraphGet' -MockWith { throw 'BadRequest: 400' }

            { Resolve-EntraGroupByName -Name $testGroupName } | Should -Throw
        }
    }

    Context 'When no matching group is found' {
        It 'Should return an empty array when response contains no groups' {
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @() } }

            $result = Resolve-EntraGroupByName -Name 'Unknown-Group'

            $result | Should -BeNullOrEmpty
        }

        It 'Should return an empty array when Graph response is null' {
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return $null }

            $result = Resolve-EntraGroupByName -Name 'Unknown-Group'

            $result | Should -BeNullOrEmpty
        }
    }

    Context 'When group name contains single quotes' {
        It 'Should escape single quotes in the OData filter' {
            $nameWithQuote = "O'Brien-Admins"
            Mock -CommandName 'Invoke-GraphGet' -MockWith { return [PSCustomObject]@{ value = @() } }

            Resolve-EntraGroupByName -Name $nameWithQuote | Out-Null

            Assert-MockCalled -CommandName 'Invoke-GraphGet' -ParameterFilter {
                $Uri -match [regex]::Escape("O''Brien-Admins")
            } -Times 1 -Exactly -Scope It
        }
    }

    Context 'When a non-BadRequest error occurs' {
        It 'Should re-throw the error immediately without falling back' {
            Mock -CommandName 'Invoke-GraphGet' -MockWith { throw 'Unauthorized: 401' }

            { Resolve-EntraGroupByName -Name 'Finance-Readers' } | Should -Throw 'Unauthorized: 401'

            Assert-MockCalled -CommandName 'Invoke-GraphGet' -Times 1 -Exactly -Scope It
        }
    }
}

