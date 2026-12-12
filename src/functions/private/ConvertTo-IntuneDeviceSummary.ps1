function ConvertTo-IntuneDeviceSummary {
    <#
    .SYNOPSIS
    Converts a managed device Graph object to the module's Intune device summary shape.

    .DESCRIPTION
    Maps selected managed device and hardware properties to the output object used by Get-IntuneDevice.

    .PARAMETER Device
    A Microsoft Graph managed device object.

    .EXAMPLE
    $device | ConvertTo-IntuneDeviceSummary

    Converts each input device object to the standardized output object.

    .INPUTS
    System.Object

    .OUTPUTS
    PSCustomObject
    #>

    [OutputType([PSCustomObject])]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [ValidateNotNull()]
        [object]$Device
    )

    process {
        $hardware = $Device.hardwareInformation
        $features = $Device.configurationManagerClientEnabledFeatures
        $lastSyncDateTime = $null
        # Keep output type stable even if Graph returns an unexpected timestamp format.
        if ($null -ne $Device.lastSyncDateTime -and -not [string]::IsNullOrWhiteSpace([string]$Device.lastSyncDateTime)) {
            try {
                $lastSyncDateTime = [datetime]$Device.lastSyncDateTime
            } catch {
                $lastSyncDateTime = $null
            }
        }

        $enrolledDateTime = if ($null -ne $Device.enrolledDateTime -and $Device.enrolledDateTime -ne '') {
            [datetime]$Device.enrolledDateTime
        }
        $easActivationDateTime = if ($null -ne $Device.easActivationDateTime -and $Device.easActivationDateTime -ne '') {
            [datetime]$Device.easActivationDateTime
        }
        $complianceGracePeriodExpirationDateTime = if ($null -ne $Device.complianceGracePeriodExpirationDateTime -and $Device.complianceGracePeriodExpirationDateTime -ne '') {
            [datetime]$Device.complianceGracePeriodExpirationDateTime
        }

        # Stable output contract consumed by Get-IntuneDevice callers.
        [PSCustomObject]@{
            DeviceName                              = [string]$Device.deviceName
            PrimaryUser                             = [string]$Device.userPrincipalName
            DeviceManufacturer                      = [string]$Device.manufacturer
            DeviceModel                             = [string]$Device.model
            OperatingSystem                         = [string]$Device.operatingSystem
            SerialNumber                            = [string]$Device.serialNumber
            Compliance                              = [string]$Device.complianceState
            LastSyncDateTime                        = $lastSyncDateTime
            DeviceId                                = $Device.id
            ManagementName                          = $Device.managedDeviceName
            AzureADRegistered                       = $Device.azureADRegistered
            AzureADDeviceId                         = $Device.azureADDeviceId
            EnrollmentProfile                       = $Device.enrollmentProfileName
            EnrolledDateTime                        = $enrolledDateTime
            OperatingSystemVersion                  = $Device.osVersion
            OperatingSystemLanguage                 = $hardware.operatingSystemLanguage
            OperatingSystemEdition                  = $hardware.operatingSystemEdition
            SecurityPatchLevel                      = $Device.androidSecurityPatchLevel
            SubscriberCarrier                       = $Device.subscriberCarrier
            CellularTechnology                      = $hardware.cellularTechnology
            WiFiMacAddress                          = $Device.wiFiMacAddress
            EthernetMacAddress                      = $Device.ethernetMacAddress
            Iccid                                   = $Device.iccid
            IPAddressV4                             = $hardware.ipAddressV4
            SubnetAddress                           = $hardware.subnetAddress
            WiredIPv4Addresses                      = $hardware.wiredIPv4Addresses
            TotalStorageSpaceInBytes                = $Device.totalStorageSpaceInBytes
            FreeStorageSpaceInBytes                 = $Device.freeStorageSpaceInBytes
            PhysicalMemoryInBytes                   = $Device.physicalMemoryInBytes
            Imei                                    = $Device.imei
            Meid                                    = $Device.meid
            ProcessorArchitecture                   = $Device.processorArchitecture
            PhoneNumber                             = $Device.phoneNumber
            TpmSpecificationVersion                 = $hardware.tpmSpecificationVersion
            TpmManufacturer                         = $hardware.tpmManufacturer
            TpmVersion                              = $hardware.tpmVersion
            SystemManagementBIOSVersion             = $hardware.systemManagementBIOSVersion
            ActivationLockBypassCode                = $Device.activationLockBypassCode
            EasActivated                            = $Device.easActivated
            EasDeviceId                             = $Device.easDeviceId
            EasActivationDateTime                   = $easActivationDateTime
            IsSupervised                            = $Device.isSupervised
            IsEncrypted                             = $Device.isEncrypted
            JailBroken                              = $Device.jailBroken
            ManagementAgent                         = $Device.managementAgent
            IntuneManagedInventory                  = $features.inventory
            IntuneManagedModernApps                 = $features.modernApps
            IntuneManagedResourceAccess             = $features.resourceAccess
            IntuneManagedDeviceConfiguration        = $features.deviceConfiguration
            IntuneManagedCompliancePolicy           = $features.compliancePolicy
            IntuneManagedWindowsUpdateForBusiness   = $features.windowsUpdateForBusiness
            IntuneManagedEndpointProtection         = $features.endpointProtection
            IntuneManagedOfficeApps                 = $features.officeApps
            ManagedDeviceOwnerType                  = $Device.managedDeviceOwnerType
            JoinType                                = $Device.joinType
            DeviceEnrollmentType                    = $Device.deviceEnrollmentType
            ManagementState                         = $Device.managementState
            DeviceCategoryDisplayName               = $Device.deviceCategoryDisplayName
            ComplianceGracePeriodExpirationDateTime = $complianceGracePeriodExpirationDateTime
            AutopilotEnrolled                       = $Device.autopilotEnrolled
        }
    } # Process
} # Cmdlet
