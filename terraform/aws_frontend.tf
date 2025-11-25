// Tệp: aws_frontend.tf

// ---------------------------------------------------------------
// 1. Cognito User Pool (Xác thực)
// ---------------------------------------------------------------
resource "aws_cognito_user_pool" "main" {
  name                     = "${local.project_name}-user-pool"
  auto_verified_attributes = ["email"]

  tags = {
    Project = var.project_name
  }
}

resource "aws_cognito_user_pool_client" "main" {
  name         = "${local.project_name}-app-client"
  user_pool_id = aws_cognito_user_pool.main.id

  # Cần thiết cho các ứng dụng web không có secret phía client
  generate_secret = false

  # Cho phép các luồng xác thực tiêu chuẩn
  explicit_auth_flows = [
    "ALLOW_USER_PASSWORD_AUTH",
    "ALLOW_REFRESH_TOKEN_AUTH",
    "ALLOW_USER_SRP_AUTH",
    "ALLOW_CUSTOM_AUTH"
  ]
}

// ---------------------------------------------------------------
// 2. Amplify App (Hosting & CI/CD)
// ---------------------------------------------------------------

// Đọc PAT từ Secrets Manager một cách an toàn (chỉ nếu tên secret được cung cấp)
data "aws_secretsmanager_secret_version" "github_pat" {
  count     = var.github_pat_secret_name != "" ? 1 : 0
  secret_id = var.github_pat_secret_name
}

// Tạo Amplify app chỉ khi `var.github_repo_url` có giá trị
resource "aws_amplify_app" "main" {
  count      = var.github_repo_url != "" ? 1 : 0
  name       = local.project_name
  repository = var.github_repo_url

  access_token = var.github_pat_secret_name != "" ? data.aws_secretsmanager_secret_version.github_pat[0].secret_string : null

  build_spec = <<-EOT
    version: 1
    frontend:
      phases:
        preBuild:
          commands:
            - npm ci
        build:
          commands:
            - npm run build
      artifacts:
        baseDirectory: build
        files:
          - '**/*'
      cache:
        paths:
          - node_modules/**/*
  EOT

  tags = {
    Project = var.project_name
  }
}

// Tạo branch chỉ khi Amplify app được tạo
resource "aws_amplify_branch" "main" {
  count       = length(aws_amplify_app.main) > 0 ? 1 : 0
  app_id      = aws_amplify_app.main[0].id
  branch_name = "main"
  framework   = "React"
  stage       = "PRODUCTION"
}
