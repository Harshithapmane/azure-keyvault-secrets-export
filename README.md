# Azure Key Vault Secrets Export

PowerShell script that exports secrets from an Azure Key Vault to an Excel (`.xlsx`) file and uploads it to an Azure Storage Account blob container.

## Prerequisites
```powershell
Install-Module Az, ImportExcel -Scope CurrentUser
```
- Key Vault: **Get** and **List** secret permissions (access policy, or *Key Vault Secrets User* role)
- Storage: **Storage Blob Data Contributor** on the storage account

## Usage
```powershell
.\Export-KeyVaultSecretsToStorage.ps1 -VaultName "<vault>" -StorageAccountName "<storage>" -ContainerName "backup"

# Names/metadata only, no secret values
.\Export-KeyVaultSecretsToStorage.ps1 -VaultName "<vault>" -StorageAccountName "<storage>" -ExcludeValues
```

## Security warning
With values included, the Excel file contains **plaintext secrets**. Keep the container private, restrict access with RBAC, and delete the file when done. For real backups prefer Key Vault's built-in backup. **Never commit exported files to this repo.**
