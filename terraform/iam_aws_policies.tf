# Tệp: iam_aws_policies.tf
# Phụ thuộc vào các tài nguyên được định nghĩa trong các tệp.tf khác
# (ví dụ: aws_s3_bucket.uploads_bucket, aws_lambda_function.fn_start_transcription,...)

# ---------------------------------------------------------------
# Chính sách cho Frontend Developer
# ---------------------------------------------------------------
data "aws_iam_policy_document" "frontend_policy_doc" {
  statement {
    sid    = "AllowAmplifyCognitoAndApiGateway"
    effect = "Allow"
    actions = [
      "amplify:GetApp",
      "amplify:ListJobs",
      "cognito-idp:ListUsers",
      "cognito-idp:AdminGetUser",
      "execute-api:Invoke"
    ]
    resources = concat(
      var.github_repo_url != "" ? [aws_amplify_app.main[0].arn] : [],
      [aws_cognito_user_pool.main.arn, aws_api_gateway_rest_api.main.execution_arn]
    )
  }

  statement {
    sid       = "AllowS3Upload"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.uploads_bucket.arn}/*"]
  }
}

resource "aws_iam_policy" "frontend_policy" {
  name        = "FrontendDevPolicy"
  description = "Chính sách cho Kỹ sư Frontend (Amplify, Cognito, S3 Upload, API Invoke)"
  policy      = data.aws_iam_policy_document.frontend_policy_doc.json
}

resource "aws_iam_policy_attachment" "frontend_policy_attach" {
  name       = "frontend-policy-attachment"
  policy_arn = aws_iam_policy.frontend_policy.arn
  groups     = [aws_iam_group.frontend_devs.name]
}

# ---------------------------------------------------------------
# Chính sách cho Backend Developer
# ---------------------------------------------------------------
data "aws_iam_policy_document" "backend_policy_doc" {
  statement {
    sid    = "AllowLambdaDev"
    effect = "Allow"
    actions = [
      "lambda:UpdateFunctionCode",
      "lambda:GetFunctionConfiguration",
      "lambda:GetFunction",
      "lambda:InvokeFunction",
      "lambda:UpdateFunctionConfiguration"
    ]
    resources = [
      aws_lambda_function.fn_start_transcription.arn,
      aws_lambda_function.fn_analyze_sentiment.arn,
      aws_lambda_function.fn_get_results.arn,
    ]
  }

  statement {
    sid    = "AllowSQSReadWrite"
    effect = "Allow"
    actions = [
      "sqs:SendMessage",
      "sqs:ReceiveMessage",
      "sqs:DeleteMessage",
      "sqs:GetQueueAttributes",
      "sqs:GetQueueUrl"
    ]
    resources = [aws_sqs_queue.transcription_queue.arn]
  }

  statement {
    sid    = "AllowDynamoDBReadWrite"
    effect = "Allow"
    actions = [
      "dynamodb:PutItem",
      "dynamodb:GetItem",
      "dynamodb:UpdateItem",
      "dynamodb:Query",
      "dynamodb:Scan"
    ]
    resources = [aws_dynamodb_table.results_table.arn]
  }

  statement {
    sid     = "AllowS3Read"
    effect  = "Allow"
    actions = ["s3:GetObject"]
    resources = [
      "${aws_s3_bucket.uploads_bucket.arn}/*",
      "${aws_s3_bucket.transcripts_bucket.arn}/*",
    ]
  }

  statement {
    sid    = "AllowSecretRead"
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue",
      "secretsmanager:DescribeSecret"
    ]
    resources = [aws_secretsmanager_secret.azure_key.arn]
  }

  statement {
    sid     = "AllowPassRole"
    effect  = "Allow"
    actions = ["iam:PassRole"]
    resources = [
      aws_iam_role.start_transcription_role.arn,
      aws_iam_role.analyze_sentiment_role.arn,
      aws_iam_role.get_results_role.arn,
    ]
  }
}

resource "aws_iam_policy" "backend_policy" {
  name        = "BackendDevPolicy"
  description = "Chính sách cho Kỹ sư Backend (Lambda, SQS, DynamoDB, S3, SecretsManager)"
  policy      = data.aws_iam_policy_document.backend_policy_doc.json
}

resource "aws_iam_policy_attachment" "backend_policy_attach" {
  name       = "backend-policy-attachment"
  policy_arn = aws_iam_policy.backend_policy.arn
  groups     = [aws_iam_group.backend_devs.name]
}

# ---------------------------------------------------------------
# Chính sách cho AI Engineer
# ---------------------------------------------------------------
data "aws_iam_policy_document" "ai_policy_doc" {
  statement {
    sid    = "AllowTranscribeAccess"
    effect = "Allow"
    actions = [
      "transcribe:*"
    ]
    resources = ["*"]
  }

  statement {
    sid       = "AllowTranscriptRead"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.transcripts_bucket.arn}/*"]
  }
}

resource "aws_iam_policy" "ai_policy" {
  name        = "AIEngineerPolicy"
  description = "Chính sách cho Kỹ sư AI (Transcribe, S3 Read)"
  policy      = data.aws_iam_policy_document.ai_policy_doc.json
}

resource "aws_iam_policy_attachment" "ai_policy_attach" {
  name       = "ai-policy-attachment"
  policy_arn = aws_iam_policy.ai_policy.arn
  groups     = [aws_iam_group.ai_engineers.name]
}

# ---------------------------------------------------------------
# Chính sách cho QA Engineer (Read-Only)
# ---------------------------------------------------------------
data "aws_iam_policy_document" "qa_policy_doc" {
  statement {
    sid    = "AllowReadOnlyAccess"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:ListBucket",
      "dynamodb:Scan",
      "dynamodb:Query",
      "execute-api:Invoke",
      "logs:GetLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [
      "arn:aws:logs:*:*:*",
      aws_s3_bucket.uploads_bucket.arn,
      "${aws_s3_bucket.uploads_bucket.arn}/*",
      aws_s3_bucket.transcripts_bucket.arn,
      "${aws_s3_bucket.transcripts_bucket.arn}/*",
      aws_dynamodb_table.results_table.arn,
      aws_api_gateway_rest_api.main.execution_arn,
    ]
  }
}

resource "aws_iam_policy" "qa_policy" {
  name        = "QAEngineerPolicy"
  description = "Chính sách chỉ đọc cho QA (Logs, S3, DynamoDB, API Invoke)"
  policy      = data.aws_iam_policy_document.qa_policy_doc.json
}

resource "aws_iam_policy_attachment" "qa_policy_attach" {
  name       = "qa-policy-attachment"
  policy_arn = aws_iam_policy.qa_policy.arn
  groups     = [aws_iam_group.qa_engineers.name]
}