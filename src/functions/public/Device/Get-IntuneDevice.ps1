#SkipTest:PublicHelpLink:GitHub Pages is the canonical documentation site for this module
#Requires -Modules @{ ModuleName = 'Microsoft.Graph.Authentication'; ModuleVersion = '2.28.0' }

function Get-IntuneDevice {
    <#
    .SYNOPSIS
    Retrieves Intune managed device details by DeviceId, DeviceName, or primary user UPN.

    .DESCRIPTION
    Queries Microsoft Graph (beta) for managed device details.
    Supports lookup by managed device ID, by device name, or by the primary user's UPN.
    Name and user lookups make an additional request per matching device. Some values depend on
    the device platform and what the device reports. The activation lock bypass code is sensitive.
    EnrolledBy, subscription status, operating system SKU, and TPM manufacturer version are not
    included because their correspondence to documented Graph properties has not been established.
    SecurityPatchLevel is the Android security patch level reported by Graph.
    ManagementAgent is the Graph management agent type. IntuneManaged* properties report
    Graph's ConfigMgr client enabled features: true means managed by Intune, false means
    not managed by Intune, and an absent value remains null. They are not policy history.

    Requires an authenticated Graph session with appropriate scopes.

    Scopes (minimum):
        - DeviceManagementManagedDevices.Read.All

    .PARAMETER DeviceId
    The Intune managed device identifier (GUID). Parameter set: ById.

    .PARAMETER DeviceName
    One or more device names to resolve in Intune managed devices. Parameter set: ByName.
    If multiple devices share the same name, all matches are returned.
    Accepts multiple names via array or pipeline.

    .PARAMETER UserPrincipalName
    The UPN of the primary user whose devices should be returned. Parameter set: ByUser.
    If the user has multiple enrolled devices, all matches are returned.
    .EXAMPLE
    Connect-MgGraph -Scopes "DeviceManagementManagedDevices.Read.All","User.Read.All"
    Get-IntuneDevice -DeviceId "c1f5d1d7-2d2b-4d8c-9f0a-0d2a3d1e2f3a"

    Retrieves summary details for the specified managed device.

    .EXAMPLE
    Get-IntuneDevice -DeviceName PC-001

    Resolves device by name and returns summary details for each matching managed device.

    .EXAMPLE
    Get-IntuneDevice -UserPrincipalName `jane.doe@contoso.com`

    Returns summary details for all managed devices whose primary user is `jane.doe@contoso.com`.

    .INPUTS
    System.String (DeviceId, DeviceName, or UserPrincipalName via pipeline/property name)

    .OUTPUTS
    PSCustomObject containing the following properties
    DeviceName, PrimaryUser, DeviceManufacturer, DeviceModel, OperatingSystem, SerialNumber,
    Compliance, LastSyncDateTime, DeviceId, ManagementName, AzureADRegistered, AzureADDeviceId,
    EnrollmentProfile, EnrolledDateTime, OperatingSystemVersion, OperatingSystemLanguage,
    OperatingSystemEdition, SecurityPatchLevel, SubscriberCarrier, CellularTechnology,
    WiFiMacAddress, EthernetMacAddress, Iccid, IPAddressV4, SubnetAddress, WiredIPv4Addresses,
    TotalStorageSpaceInBytes, FreeStorageSpaceInBytes, PhysicalMemoryInBytes, Imei, Meid,
    ProcessorArchitecture, PhoneNumber, TpmSpecificationVersion, TpmManufacturer, TpmVersion,
    SystemManagementBIOSVersion, ActivationLockBypassCode, EasActivated, EasDeviceId,
    EasActivationDateTime, IsSupervised, IsEncrypted, JailBroken, ManagementAgent,
    IntuneManagedInventory, IntuneManagedModernApps, IntuneManagedResourceAccess,
    IntuneManagedDeviceConfiguration, IntuneManagedCompliancePolicy,
    IntuneManagedWindowsUpdateForBusiness, IntuneManagedEndpointProtection, and
    IntuneManagedOfficeApps, ManagedDeviceOwnerType, JoinType, DeviceEnrollmentType,
    ManagementState, DeviceCategoryDisplayName, ComplianceGracePeriodExpirationDateTime,
    and AutopilotEnrolled.
    Storage and memory sizes are in bytes; WiredIPv4Addresses is a collection.
    LastSyncDateTime, EnrolledDateTime, EasActivationDateTime, and
    ComplianceGracePeriodExpirationDateTime are datetime values when present.

    .LINK
    https://hjorslev.github.io/IntuneOperator/Functions/Device/Get-IntuneDevice/

    .NOTES
    Author: FHN & GitHub Copilot
    Uses /beta Graph endpoints for managed device properties.
    #>

    [OutputType([PSCustomObject])]
    [CmdletBinding(DefaultParameterSetName = 'ById', SupportsShouldProcess = $false)]
    param(
        [Parameter(
            ParameterSetName = 'ById',
            Mandatory = $true,
            ValueFromPipelineByPropertyName = $true
        )]
        [ValidatePattern('^[0-9a-fA-F]{8}\-[0-9a-fA-F]{4}\-[0-9a-fA-F]{4}\-[0-9a-fA-F]{4}\-[0-9a-fA-F]{12}$')]
        [Alias('Id', 'ManagedDeviceId')]
        [string]$DeviceId,

        [Parameter(
            ParameterSetName = 'ByName',
            Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true
        )]
        [ValidateNotNullOrEmpty()]
        [Alias('Name', 'ComputerName')]
        [string[]]$DeviceName,

        [Parameter(
            ParameterSetName = 'ByUser',
            Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true
        )]
        [ValidateNotNullOrEmpty()]
        [Alias('UPN', 'PrimaryUser')]
        [string]$UserPrincipalName
    )

    begin {
        $baseUri = 'https://graph.microsoft.com/beta/deviceManagement/managedDevices'
        $select = @(
            'id', 'deviceName', 'userPrincipalName', 'manufacturer', 'model', 'operatingSystem',
            'serialNumber', 'complianceState', 'lastSyncDateTime', 'managedDeviceName',
            'azureADRegistered', 'azureADDeviceId', 'enrollmentProfileName', 'enrolledDateTime',
            'osVersion', 'androidSecurityPatchLevel', 'hardwareInformation', 'subscriberCarrier',
            'wiFiMacAddress', 'ethernetMacAddress', 'iccid', 'totalStorageSpaceInBytes',
            'freeStorageSpaceInBytes', 'physicalMemoryInBytes', 'imei', 'meid',
            'processorArchitecture', 'phoneNumber', 'activationLockBypassCode', 'easActivated',
            'easDeviceId', 'easActivationDateTime', 'isSupervised', 'isEncrypted', 'jailBroken',
            'managementAgent', 'configurationManagerClientEnabledFeatures', 'managedDeviceOwnerType',
            'joinType', 'deviceEnrollmentType', 'managementState', 'deviceCategoryDisplayName',
            'complianceGracePeriodExpirationDateTime', 'autopilotEnrolled'
        ) -join ','
    }

    process {
        switch ($PSCmdlet.ParameterSetName) {
            'ById' {
                Write-Verbose -Message "Resolving managed device by id: $DeviceId"
                $uri = "$baseUri/${DeviceId}?`$select=$select"
                try {
                    $device = Invoke-GraphGet -Uri $uri
                } catch {
                    $errorMessage = $_.Exception.Message
                    # Distinguish 404 (not found) from network/auth failures.
                    if ($errorMessage -match 'Request_ResourceNotFound|NotFound|404') {
                        $exception = [Exception]::new("Managed device not found for id '$DeviceId': $errorMessage", $_.Exception)
                        $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                            $exception,
                            'DeviceNotFound',
                            [System.Management.Automation.ErrorCategory]::ObjectNotFound,
                            $DeviceId
                        )
                        $PSCmdlet.WriteError($errorRecord)
                        return
                    }

                    $exception = [Exception]::new("Failed to resolve device id '$DeviceId': $errorMessage", $_.Exception)
                    $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                        $exception,
                        'DeviceLookupFailed',
                        [System.Management.Automation.ErrorCategory]::NotSpecified,
                        $DeviceId
                    )
                    $PSCmdlet.ThrowTerminatingError($errorRecord)
                }

                # Graph returned null; invalid or removed device.
                if (-not $device) {
                    $exception = [Exception]::new("Managed device not found for id '$DeviceId'.")
                    $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                        $exception,
                        'DeviceNotFound',
                        [System.Management.Automation.ErrorCategory]::ObjectNotFound,
                        $DeviceId
                    )
                    $PSCmdlet.WriteError($errorRecord)
                    return
                }

                # Map to public output contract.
                ConvertTo-IntuneDeviceSummary -Device $device
            }

            'ByName' {
                # Iterate through each provided device name.
                foreach ($currentDeviceName in $DeviceName) {
                    Write-Verbose -Message "Resolving managed device(s) by name: $currentDeviceName"

                    try {
                        $deviceSummaries = Resolve-IntuneDeviceByName -Name $currentDeviceName
                    } catch {
                        $errorMessage = $_.Exception.Message
                        # Distinguish name resolution failure (no match) from actual Graph errors.
                        if ($errorMessage -match 'Request_ResourceNotFound|NotFound|404') {
                            $exception = [Exception]::new("Managed device not found for name '$currentDeviceName': $errorMessage", $_.Exception)
                            $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                                $exception,
                                'DeviceNameNotFound',
                                [System.Management.Automation.ErrorCategory]::ObjectNotFound,
                                $currentDeviceName
                            )
                            $PSCmdlet.WriteError($errorRecord)
                            continue
                        }

                        $exception = [Exception]::new("Failed to resolve device name '$currentDeviceName': $errorMessage", $_.Exception)
                        $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                            $exception,
                            'DeviceNameLookupFailed',
                            [System.Management.Automation.ErrorCategory]::NotSpecified,
                            $currentDeviceName
                        )
                        $PSCmdlet.ThrowTerminatingError($errorRecord)
                    }

                    # Empty result set: name does not match any device.
                    if ($null -eq $deviceSummaries -or $deviceSummaries.Count -eq 0) {
                        $exception = [Exception]::new("Managed device not found for name '$currentDeviceName'.")
                        $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                            $exception,
                            'DeviceNameNotFound',
                            [System.Management.Automation.ErrorCategory]::ObjectNotFound,
                            $currentDeviceName
                        )
                        $PSCmdlet.WriteError($errorRecord)
                        continue
                    }

                    foreach ($device in $deviceSummaries) {
                        if (-not $device) {
                            continue
                        }

                        Get-IntuneDevice -DeviceId $device.id -ErrorAction Stop
                    }
                }
            }

            'ByUser' {
                Write-Verbose -Message "Resolving managed device(s) by user: $UserPrincipalName"

                try {
                    $deviceSummaries = Resolve-IntuneDeviceByUser -UserPrincipalName $UserPrincipalName
                } catch {
                    $errorMessage = $_.Exception.Message
                    # Distinguish user not found from actual Graph errors.
                    if ($errorMessage -match 'Request_ResourceNotFound|NotFound|404') {
                        $exception = [Exception]::new("Managed device not found for user '$UserPrincipalName': $errorMessage", $_.Exception)
                        $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                            $exception,
                            'DeviceUserNotFound',
                            [System.Management.Automation.ErrorCategory]::ObjectNotFound,
                            $UserPrincipalName
                        )
                        $PSCmdlet.WriteError($errorRecord)
                        return
                    }

                    $exception = [Exception]::new("Failed to resolve devices for user '$UserPrincipalName': $errorMessage", $_.Exception)
                    $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                        $exception,
                        'DeviceUserLookupFailed',
                        [System.Management.Automation.ErrorCategory]::NotSpecified,
                        $UserPrincipalName
                    )
                    $PSCmdlet.ThrowTerminatingError($errorRecord)
                }

                # Empty result set: user has no enrolled devices.
                if ($null -eq $deviceSummaries -or $deviceSummaries.Count -eq 0) {
                    $exception = [Exception]::new("No managed devices found for user '$UserPrincipalName'.")
                    $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                        $exception,
                        'DeviceUserNotFound',
                        [System.Management.Automation.ErrorCategory]::ObjectNotFound,
                        $UserPrincipalName
                    )
                    $PSCmdlet.WriteError($errorRecord)
                    return
                }

                foreach ($device in $deviceSummaries) {
                    if (-not $device) {
                        continue
                    }

                    Get-IntuneDevice -DeviceId $device.id -ErrorAction Stop
                }
            }
        }
    } # Process
} # Cmdlet
