// Tệp: main.tf
// Cấu hình chính của các providers

provider "aws" {
  region = var.aws_region
}

provider "azurerm" {
  features {}
}

# Tạo một hậu tố ngẫu nhiên để đảm bảo tên tài nguyên là duy nhất toàn cầu
resource "random_id" "suffix" {
  byte_length = 4
}

locals {
  project_suffix = lower(random_id.suffix.hex)
  project_name   = "${var.project_name}-${local.project_suffix}"
}
