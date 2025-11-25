// Tệp: outputs.tf

output "cognito_pool_id" {
  description = "ID của Cognito User Pool"
  value       = aws_cognito_user_pool.main.id
}

output "cognito_client_id" {
  description = "ID của Cognito App Client"
  value       = aws_cognito_user_pool_client.main.id
}

output "amplify_app_url" {
  description = "URL của ứng dụng Amplify đã triển khai (nhánh main)"
  # return empty if no app created
  value = length(aws_amplify_app.main) > 0 ? aws_amplify_app.main[0].default_domain : ""
}

output "api_gateway_invoke_url" {
  description = "URL gốc để gọi API Gateway (giai đoạn 'prod')"
  value       = aws_api_gateway_stage.production.invoke_url
}

output "fn_start_transcription_name" {
  description = "Tên hàm Lambda fn_StartTranscription"
  value       = aws_lambda_function.fn_start_transcription.function_name
}

output "fn_analyze_sentiment_name" {
  description = "Tên hàm Lambda fn_AnalyzeSentiment"
  value       = aws_lambda_function.fn_analyze_sentiment.function_name
}

output "fn_get_results_name" {
  description = "Tên hàm Lambda fn_GetResults"
  value       = aws_lambda_function.fn_get_results.function_name
}

output "sqs_queue_url" {
  description = "URL của hàng đợi SQS"
  value       = aws_sqs_queue.transcription_queue.id
}

output "dynamodb_table_name" {
  description = "Tên của bảng DynamoDB"
  value       = aws_dynamodb_table.results_table.name
}

output "aws_secret_arn_for_azure_key" {
  description = "ARN của Secret (AWS) chứa Khóa API (Azure)"
  value       = aws_secretsmanager_secret.azure_key.arn
}

output "s3_transcripts_bucket_name" {
  description = "Tên bucket S3 chứa các tệp transcript"
  value       = aws_s3_bucket.transcripts_bucket.bucket
}

output "azure_text_analytics_endpoint" {
  description = "Endpoint của Azure Text Analytics API"
  value       = azurerm_cognitive_account.text_analytics_service.endpoint
  sensitive   = true
}

output "azure_text_analytics_key" {
  description = "Khóa API chính của Azure Text Analytics (Cần cập nhật vào AWS Secret)"
  value       = azurerm_cognitive_account.text_analytics_service.primary_access_key
  sensitive   = true
}

output "azure_speech_service_endpoint" {
  description = "Endpoint của Azure Speech Service API"
  value       = azurerm_cognitive_account.speech_service.endpoint
  sensitive   = true
}

output "azure_resource_group_name" {
  description = "Tên của Azure Resource Group"
  value       = azurerm_resource_group.main.name
}

output "s3_uploads_bucket_name" {
  description = "Tên bucket S3 chứa các tệp tải lên"
  value       = aws_s3_bucket.uploads_bucket.bucket
}

# --- IAM users & groups outputs (requested by user) ---
output "be_user_1_name" {
  description = "IAM username for backend developer 1"
  value       = aws_iam_user.be_user_1.name
}

output "be_user_1_arn" {
  description = "IAM user ARN for backend developer 1"
  value       = aws_iam_user.be_user_1.arn
}

output "fe_user_1_name" {
  description = "IAM username for frontend developer 1"
  value       = aws_iam_user.fe_user_1.name
}

output "fe_user_1_arn" {
  description = "IAM user ARN for frontend developer 1"
  value       = aws_iam_user.fe_user_1.arn
}

output "ai_user_1_name" {
  description = "IAM username for AI engineer 1"
  value       = aws_iam_user.ai_user_1.name
}

output "ai_user_1_arn" {
  description = "IAM user ARN for AI engineer 1"
  value       = aws_iam_user.ai_user_1.arn
}

output "qa_user_1_name" {
  description = "IAM username for QA engineer 1"
  value       = aws_iam_user.qa_user_1.name
}

output "qa_user_1_arn" {
  description = "IAM user ARN for QA engineer 1"
  value       = aws_iam_user.qa_user_1.arn
}

output "backend_group_name" {
  description = "IAM group name for backend devs"
  value       = aws_iam_group.backend_devs.name
}

output "backend_group_members" {
  description = "List of users in Backend group (by username)"
  value       = aws_iam_group_membership.be_membership.users
}

output "frontend_group_name" {
  description = "IAM group name for frontend devs"
  value       = aws_iam_group.frontend_devs.name
}

output "frontend_group_members" {
  description = "List of users in Frontend group (by username)"
  value       = aws_iam_group_membership.fe_membership.users
}

output "ai_group_name" {
  description = "IAM group name for AI engineers"
  value       = aws_iam_group.ai_engineers.name
}

output "ai_group_members" {
  description = "List of users in AI group (by username)"
  value       = aws_iam_group_membership.ai_membership.users
}

output "qa_group_name" {
  description = "IAM group name for QA engineers"
  value       = aws_iam_group.qa_engineers.name
}

output "qa_group_members" {
  description = "List of users in QA group (by username)"
  value       = aws_iam_group_membership.qa_membership.users
}

# --- Initial console passwords (sensitive) ---
output "be_user_1_initial_password" {
  description = "Encrypted initial console password for be.developer.1 (sensitive). Decrypt with your PGP private key."
  value       = length(var.pgp_public_key) > 0 ? aws_iam_user_login_profile.be_user_1_login.encrypted_password : ""
  sensitive   = true
}

output "fe_user_1_initial_password" {
  description = "Encrypted initial console password for fe.developer.1 (sensitive). Decrypt with your PGP private key."
  value       = length(var.pgp_public_key) > 0 ? aws_iam_user_login_profile.fe_user_1_login.encrypted_password : ""
  sensitive   = true
}

output "ai_user_1_initial_password" {
  description = "Encrypted initial console password for ai.engineer.1 (sensitive). Decrypt with your PGP private key."
  value       = length(var.pgp_public_key) > 0 ? aws_iam_user_login_profile.ai_user_1_login.encrypted_password : ""
  sensitive   = true
}

output "qa_user_1_initial_password" {
  description = "Encrypted initial console password for qa.engineer.1 (sensitive). Decrypt with your PGP private key."
  value       = length(var.pgp_public_key) > 0 ? aws_iam_user_login_profile.qa_user_1_login.encrypted_password : ""
  sensitive   = true
}

output "aws_console_signin_url" {
  description = "Account-specific AWS console sign-in URL"
  value       = "https://${data.aws_caller_identity.current.account_id}.signin.aws.amazon.com/console"
}
