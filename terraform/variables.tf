// Tệp: variables.tf
// Định nghĩa các biến đầu vào cho dự án

variable "project_name" {
  description = "Tên dự án, dùng làm tiền tố cho các tài nguyên (ví dụ: 'verba-sentiment')."
  type        = string
  default     = "verba-sentiment"
}

variable "aws_region" {
  description = "Region AWS. 'ap-southeast-1' (Singapore) được chọn vì gần Việt Nam."
  type        = string
  default     = "ap-southeast-1"
}

variable "azure_location" {
  description = "Region Azure. 'Southeast Asia' (Singapore) được chọn vì gần Việt Nam."
  type        = string
  default     = "Southeast Asia"
}

variable "github_repo_url" {
  description = "URL của kho lưu trữ GitHub cho ứng dụng Amplify (ví dụ: 'https://github.com/user/repo')."
  type        = string
  default     = ""
}

variable "github_pat_secret_name" {
  description = "Tên của Secret trong AWS Secrets Manager chứa GitHub Personal Access Token."
  type        = string
  default     = "verba-sentiment/github-pat"
}

variable "pgp_public_key" {
  description = "Optional PGP public key (ASCII-armored) to encrypt initial IAM console passwords. If empty, Terraform won't return plaintext passwords."
  type        = string
  default     = ""
}
