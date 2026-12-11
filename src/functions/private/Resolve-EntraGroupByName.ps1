function Resolve-EntraGroupByName {
    <#
    .SYNOPSIS
    Resolves one or more Entra ID groups by display name.

    .DESCRIPTION
    Queries Microsoft Graph groups using displayName and returns matching groups.
    Uses a fallback chain for resilience when Graph rejects filtered requests.

    .PARAMETER Name
    The Entra group display name to resolve.

    .EXAMPLE
    Resolve-EntraGroupByName -Name "HR-Admins"

    Returns all groups with display name HR-Admins.

    .INPUTS
    System.String

    .OUTPUTS
    PSCustomObject[]

    .NOTES
    Uses Microsoft Graph /v1.0 endpoint.
    Requires Group.Read.All scope.
    #>

    [OutputType([PSCustomObject[]])]
    [CmdletBinding()]
    param(
        [Parameter(
            Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true,
            HelpMessage = "The display name of the Entra group to resolve"
        )]
        [Alias('GroupName', 'DisplayName')]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    begin {
        $baseUri = 'https://graph.microsoft.com/v1.0/groups'
        $select = 'id,displayName,description,mail,mailEnabled,securityEnabled,groupTypes'
    }

    process {
        # Escape only the literal value, not the OData expression.
        $escapedName = $Name.Replace("'", "''")
        $filter = "displayName eq '$escapedName'"

        # Retry with less strict URIs if Graph returns BadRequest.
        $candidateUris = @(
            "$baseUri`?`$filter=$filter&`$select=$select",
            "$baseUri`?`$filter=$filter",
            "$baseUri`?`$select=$select",
            $baseUri
        )

        $resp = $null
        $lastBadRequestError = $null

        foreach ($candidateUri in $candidateUris) {
            try {
                $resp = Invoke-GraphGet -Uri $candidateUri
                break
            } catch {
                $errorMessage = $_.Exception.Message
                if ($errorMessage -match 'BadRequest|400') {
                    $lastBadRequestError = $_
                    Write-Verbose -Message "Group query returned BadRequest for URI '$candidateUri'. Trying next fallback."
                    continue
                }

                throw
            }
        }

        if ($null -eq $resp -and $null -ne $lastBadRequestError) {
            throw $lastBadRequestError
        }

        # Normalize list response and apply exact case-insensitive match locally.
        $groups = @()
        if ($null -ne $resp) {
            if ($null -ne $resp.value) {
                $groups = @($resp.value)
            } else {
                $groups = @($resp)
            }
        }

        $matchedGroups = @($groups | Where-Object -FilterScript { [string]$_.displayName -ieq $Name })

        if ($matchedGroups.Count -eq 0) {
            Write-Verbose -Message "No Entra groups found with display name '$Name'."
            return [PSCustomObject[]]@()
        }

        $matchedGroups | ForEach-Object -Process {
            [PSCustomObject]@{
                id              = $_.id
                displayName     = $_.displayName
                description     = $_.description
                mail            = $_.mail
                mailEnabled     = $_.mailEnabled
                securityEnabled = $_.securityEnabled
                groupTypes      = $_.groupTypes
            }
        }
    } # Process
} # Cmdlet
