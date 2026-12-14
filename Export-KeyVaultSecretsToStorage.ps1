<#
.SYNOPSIS
  Exports secrets from an Azure Key Vault to an Excel file and uploads it to a Storage Account blob container.

.PREREQUISITES
  Install-Module Az -Scope CurrentUser
  Install-Module ImportExcel -Scope CurrentUser

  Your account needs:
    - Key Vault: "Get" and "List" secret permissions (Access policies or RBAC: Key Vault Secrets User)
    - Storage:   "Storage Blob Data Contributor" on the storage account/container

.EXAMPLE
  .\Export-KeyVaultSecretsToStorage.ps1 -StorageAccountName "mystorageacct" -ContainerName "kv-exports"

  # Names/metadata only (no secret values):
  .\Export-KeyVaultSecretsToStorage.ps1 -StorageAccountName "mystorageacct" -ContainerName "kv-exports" -ExcludeValues
#>

param(
    [Parameter(Mandatory)][string]$VaultName,
    [Parameter(Mandatory)][string]$StorageAccountName,
    [string]$ContainerName      = "kv-exports",
    [string]$SubscriptionId,
    [switch]$ExcludeValues
)

$ErrorActionPreference = "Stop"

# --- Login ---
if (-not (Get-AzContext)) { Connect-AzAccount | Out-Null }
if ($SubscriptionId) { Set-AzContext -SubscriptionId $SubscriptionId | Out-Null }

Import-Module ImportExcel

# --- Read secrets from Key Vault ---
Write-Host "Reading secrets from $VaultName ..."
$secrets = Get-AzKeyVaultSecret -VaultName $VaultName

$rows = foreach ($s in $secrets) {
    $value = $null
    if (-not $ExcludeValues) {
        try {
            $value = Get-AzKeyVaultSecret -VaultName $VaultName -Name $s.Name -AsPlainText
        } catch {
            $value = "<<unable to read: $($_.Exception.Message)>>"
        }
    }

    [pscustomobject]@{
        Name        = $s.Name
        Type        = $s.ContentType
        Status      = if ($s.Enabled) { "Enabled" } else { "Disabled" }
        Expires     = $s.Expires
        Created     = $s.Created
        Updated     = $s.Updated
        Value       = $value
    }
}

if (-not $ExcludeValues) { Write-Warning "File will contain PLAINTEXT secret values. Protect the destination accordingly." }
else { $rows = $rows | Select-Object -ExcludeProperty Value }

# --- Write Excel locally ---
$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$fileName  = "$VaultName-secrets-$timestamp.xlsx"
$localPath = Join-Path $env:TEMP $fileName

$rows | Export-Excel -Path $localPath -WorksheetName "Secrets" -AutoSize -FreezeTopRow -BoldTopRow -AutoFilter
Write-Host "Excel created: $localPath"

# --- Upload to Storage Account (Azure AD auth, no keys) ---
$ctx = New-AzStorageContext -StorageAccountName $StorageAccountName -UseConnectedAccount

if (-not (Get-AzStorageContainer -Name $ContainerName -Context $ctx -ErrorAction SilentlyContinue)) {
    New-AzStorageContainer -Name $ContainerName -Context $ctx -Permission Off | Out-Null
}

Set-AzStorageBlobContent -File $localPath -Container $ContainerName -Blob $fileName -Context $ctx -Force | Out-Null
Write-Host "Uploaded to: https://$StorageAccountName.blob.core.windows.net/$ContainerName/$fileName"

# --- Clean up local copy ---
Remove-Item $localPath -Force
Write-Host "Local temp file removed. Done."
