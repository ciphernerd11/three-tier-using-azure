terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "4.57.0"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = "7c9acbcd-f931-4117-a026-6f9296f56acf"
}

# ---------------------------------------------------
# Existing Resource Group (DATA SOURCE)
# ---------------------------------------------------
data "azurerm_resource_group" "anand_three_tier" {
  name = "anand-three-tier"
}

# ---------------------------------------------------
# Virtual Network
# ---------------------------------------------------
resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-app-dev"
  address_space       = ["10.10.0.0/16"]
  location            = data.azurerm_resource_group.anand_three_tier.location
  resource_group_name = data.azurerm_resource_group.anand_three_tier.name
}

# ---------------------------------------------------
# Subnet for App Service VNet Integration
# ---------------------------------------------------
resource "azurerm_subnet" "appsvc" {
  name                 = "snet-appsvc"
  resource_group_name  = data.azurerm_resource_group.anand_three_tier.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.10.1.0/24"]

  delegation {
    name = "appsvc-delegation"

    service_delegation {
      name = "Microsoft.Web/serverFarms"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action"
      ]
    }
  }
}

# ---------------------------------------------------
# Subnet for Private Endpoints
# ---------------------------------------------------
resource "azurerm_subnet" "private_endpoint" {
  name                 = "snet-private-endpoint"
  resource_group_name  = data.azurerm_resource_group.anand_three_tier.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.10.2.0/24"]
}

# ---------------------------------------------------
# Azure SQL Server
# ---------------------------------------------------
resource "azurerm_mssql_server" "sql" {
  name                = "sqlananddev123"
  resource_group_name = data.azurerm_resource_group.anand_three_tier.name
  location            = data.azurerm_resource_group.anand_three_tier.location
  version             = "12.0"

  administrator_login          = "sqladminuser"
  administrator_login_password = "StrongPassword@123"

  public_network_access_enabled = false
}


# ---------------------------------------------------
# Azure SQL Database
# ---------------------------------------------------
resource "azurerm_mssql_database" "mydb" {
  name      = "appdb"
  server_id = azurerm_mssql_server.sql.id
  sku_name  = "Basic"
}

# ---------------------------------------------------
# Private DNS Zone for SQL
# ---------------------------------------------------
resource "azurerm_private_dns_zone" "dns_sql" {
  name                = "privatelink.database.windows.net"
  resource_group_name = data.azurerm_resource_group.anand_three_tier.name
}

# ---------------------------------------------------
# Link DNS Zone to VNet
# ---------------------------------------------------
resource "azurerm_private_dns_zone_virtual_network_link" "link_sql" {
  name                  = "sql-dns-link"
  resource_group_name   = data.azurerm_resource_group.anand_three_tier.name
  private_dns_zone_name = azurerm_private_dns_zone.dns_sql.name
  virtual_network_id    = azurerm_virtual_network.vnet.id
}

# ---------------------------------------------------
# Private Endpoint for SQL (WITH DNS ZONE GROUP)
# ---------------------------------------------------
resource "azurerm_private_endpoint" "pe_sql" {
  name                = "pe-sql"
  location            = data.azurerm_resource_group.anand_three_tier.location
  resource_group_name = data.azurerm_resource_group.anand_three_tier.name
  subnet_id           = azurerm_subnet.private_endpoint.id

  private_service_connection {
    name                           = "sql-connection"
    private_connection_resource_id = azurerm_mssql_server.sql.id
    subresource_names              = ["sqlServer"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name = "sql-dns-group"

    private_dns_zone_ids = [
      azurerm_private_dns_zone.dns_sql.id
    ]
  }
}


# ---------------------------------------------------
# App Service Plan
# ---------------------------------------------------
resource "azurerm_service_plan" "asp" {
  name                = var.app_service_plan_name
  location            = data.azurerm_resource_group.anand_three_tier.location
  resource_group_name = data.azurerm_resource_group.anand_three_tier.name

  os_type  = "Linux"
  sku_name = "B1"
}

# ---------------------------------------------------
# Backend App Service
# ---------------------------------------------------
resource "azurerm_linux_web_app" "backend" {
  name                = var.backend_app_name
  location            = data.azurerm_resource_group.anand_three_tier.location
  resource_group_name = data.azurerm_resource_group.anand_three_tier.name
  service_plan_id     = azurerm_service_plan.asp.id

  site_config {
    application_stack {
      node_version = "18-lts"
    }
  }
}

# ---------------------------------------------------
# VNet Integration for Backend App Service
# ---------------------------------------------------
resource "azurerm_app_service_virtual_network_swift_connection" "backend_vnet" {
  app_service_id = azurerm_linux_web_app.backend.id
  subnet_id      = azurerm_subnet.appsvc.id
}
