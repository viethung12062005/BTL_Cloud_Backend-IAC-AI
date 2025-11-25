// Tệp: azure_ai.tf

// ---------------------------------------------------------------
// 1. Resource Group (Tại Singapore)
// ---------------------------------------------------------------
resource "azurerm_resource_group" "main" {
  name     = "${local.project_name}-rg"
  location = var.azure_location
}

// ---------------------------------------------------------------
// 2. Azure Storage (Cho Backup)
// ---------------------------------------------------------------
locals {
  sa_base = substr(replace(lower(local.project_name), "-", ""), 0, 20) // first 20 chars
  sa_name = "${local.sa_base}${substr(local.project_suffix, 0, 4)}"    // + 4 hex chars -> 24 total
}

resource "azurerm_storage_account" "backup_storage" {
  name                     = local.sa_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
}

resource "azurerm_storage_container" "raw_file_backup" {
  name                  = "raw-file-backups"
  storage_account_name  = azurerm_storage_account.backup_storage.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "json_backup" {
  name                  = "json-backups"
  storage_account_name  = azurerm_storage_account.backup_storage.name
  container_access_type = "private"
}

// ---------------------------------------------------------------
// 3. Azure AI Services
// ---------------------------------------------------------------
resource "azurerm_cognitive_account" "speech_service" {
  name                = "${local.project_name}-speech"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  kind                = "SpeechServices"
  sku_name            = "S0"
}

resource "azurerm_cognitive_account" "text_analytics_service" {
  name                = "${local.project_name}-text"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  kind                = "TextAnalytics"
  sku_name            = "F0" # change S0 -> F0 for dev/testing
}
