// Tệp: aws_compute_storage.tf

// ---------------------------------------------------------------
// 1. DynamoDB Table (Lưu trữ Kết quả)
// ---------------------------------------------------------------
resource "aws_dynamodb_table" "results_table" {
  name     = "${local.project_name}-results"
  hash_key = "job_id"

  attribute {
    name = "job_id"
    type = "S"
  }

  billing_mode = "PAY_PER_REQUEST"

  tags = {
    Project = var.project_name
  }
}

// ---------------------------------------------------------------
// 2. AWS Secrets Manager (Lưu khóa Azure)
// ---------------------------------------------------------------
resource "aws_secretsmanager_secret" "azure_key" {
  name = "${local.project_name}/azure-api-key"
}

resource "aws_secretsmanager_secret_version" "azure_key_version" {
  secret_id = aws_secretsmanager_secret.azure_key.id
  secret_string = jsonencode({
    AZURE_API_KEY = "DUMMY_VALUE_REPLACE_ME_IN_AWS_CONSOLE"
  })
}

// ---------------------------------------------------------------
// 3. Lambda Layer cho thư viện 'requests'
// ---------------------------------------------------------------
resource "aws_lambda_layer_version" "requests_layer" {
  layer_name          = "${local.project_name}-requests-layer"
  filename            = "layers/requests_layer.zip"
  compatible_runtimes = ["python3.11"]
}

// ---------------------------------------------------------------
// 4. IAM Roles & Policies cho Lambdas
// ---------------------------------------------------------------

data "aws_iam_policy_document" "lambda_assume_role_policy" {
  statement {
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

// --- 4a. Vai trò & Chính sách cho fn_StartTranscription ---
resource "aws_iam_role" "start_transcription_role" {
  name               = "${local.project_name}-start-transcription-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role_policy.json
}

data "aws_iam_policy_document" "start_transcription_policy_doc" {
  statement {
    effect    = "Allow"
    actions   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:aws:logs:*:*:*"]
  }
  statement {
    effect    = "Allow"
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"]
    resources = [aws_sqs_queue.transcription_queue.arn]
  }
  statement {
    effect    = "Allow"
    actions   = ["transcribe:StartTranscriptionJob", "transcribe:GetTranscriptionJob"]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "start_transcription_policy" {
  name   = "${local.project_name}-start-transcription-policy"
  policy = data.aws_iam_policy_document.start_transcription_policy_doc.json
}

resource "aws_iam_role_policy_attachment" "start_transcription_attach" {
  role       = aws_iam_role.start_transcription_role.name
  policy_arn = aws_iam_policy.start_transcription_policy.arn
}

// --- 4b. Vai trò & Chính sách cho fn_AnalyzeSentiment ---
resource "aws_iam_role" "analyze_sentiment_role" {
  name               = "${local.project_name}-analyze-sentiment-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role_policy.json
}

data "aws_iam_policy_document" "analyze_sentiment_policy_doc" {
  statement {
    effect    = "Allow"
    actions   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:aws:logs:*:*:*"]
  }
  statement {
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.transcripts_bucket.arn}/*"]
  }
  statement {
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [aws_secretsmanager_secret.azure_key.arn]
  }
  statement {
    effect    = "Allow"
    actions   = ["dynamodb:PutItem"]
    resources = [aws_dynamodb_table.results_table.arn]
  }
}

resource "aws_iam_policy" "analyze_sentiment_policy" {
  name   = "${local.project_name}-analyze-sentiment-policy"
  policy = data.aws_iam_policy_document.analyze_sentiment_policy_doc.json
}

resource "aws_iam_role_policy_attachment" "analyze_sentiment_attach" {
  role       = aws_iam_role.analyze_sentiment_role.name
  policy_arn = aws_iam_policy.analyze_sentiment_policy.arn
}

// --- 4c. Vai trò & Chính sách cho fn_GetResults ---
resource "aws_iam_role" "get_results_role" {
  name               = "${local.project_name}-get-results-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role_policy.json
}

data "aws_iam_policy_document" "get_results_policy_doc" {
  statement {
    effect    = "Allow"
    actions   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:aws:logs:*:*:*"]
  }
  statement {
    effect = "Allow"
    actions = [
      "dynamodb:GetItem",
      "dynamodb:Query"
    ]
    resources = [aws_dynamodb_table.results_table.arn]
  }
}

resource "aws_iam_policy" "get_results_policy" {
  name   = "${local.project_name}-get-results-policy"
  policy = data.aws_iam_policy_document.get_results_policy_doc.json
}

resource "aws_iam_role_policy_attachment" "get_results_attach" {
  role       = aws_iam_role.get_results_role.name
  policy_arn = aws_iam_policy.get_results_policy.arn
}

// ---------------------------------------------------------------
// 5. Định nghĩa các hàm Lambda
// ---------------------------------------------------------------
resource "aws_lambda_function" "fn_start_transcription" {
  function_name = "${local.project_name}-fn-start-transcription"
  role          = aws_iam_role.start_transcription_role.arn
  handler       = "lambda_handler.lambda_handler"
  runtime       = "python3.11"
  filename      = "src/start_transcription/lambda_function.zip"

  environment {
    variables = {
      TRANSCRIPTS_BUCKET_NAME = aws_s3_bucket.transcripts_bucket.bucket
    }
  }
}

resource "aws_lambda_function" "fn_analyze_sentiment" {
  function_name = "${local.project_name}-fn-analyze-sentiment"
  role          = aws_iam_role.analyze_sentiment_role.arn
  handler       = "lambda_handler.lambda_handler"
  runtime       = "python3.11"
  filename      = "src/analyze_sentiment/lambda_function.zip"
  layers        = [aws_lambda_layer_version.requests_layer.arn]

  environment {
    variables = {
      AZURE_SECRET_ARN        = aws_secretsmanager_secret.azure_key.arn
      AZURE_TEXT_API_ENDPOINT = azurerm_cognitive_account.text_analytics_service.endpoint
      DYNAMODB_TABLE_NAME     = aws_dynamodb_table.results_table.name
    }
  }
}

resource "aws_lambda_function" "fn_get_results" {
  function_name = "${local.project_name}-fn-get-results"
  role          = aws_iam_role.get_results_role.arn
  handler       = "lambda_handler.lambda_handler"
  runtime       = "python3.11"
  filename      = "src/get_results/lambda_function.zip"

  environment {
    variables = {
      DYNAMODB_TABLE_NAME = aws_dynamodb_table.results_table.name
    }
  }
}

// ---------------------------------------------------------------
// 6. Nối dây các Trigger (Event Triggers)
// ---------------------------------------------------------------

resource "aws_lambda_event_source_mapping" "sqs_to_lambda" {
  event_source_arn = aws_sqs_queue.transcription_queue.arn
  function_name    = aws_lambda_function.fn_start_transcription.arn
  batch_size       = 5
  enabled          = true
}

resource "aws_s3_bucket_notification" "transcripts_notification" {
  bucket = aws_s3_bucket.transcripts_bucket.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.fn_analyze_sentiment.arn
    events              = ["s3:ObjectCreated:*"]
    filter_suffix       = ".json"
  }
}

resource "aws_lambda_permission" "s3_to_lambda" {
  statement_id  = "AllowS3ToInvokeLambda"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.fn_analyze_sentiment.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.transcripts_bucket.arn
}
