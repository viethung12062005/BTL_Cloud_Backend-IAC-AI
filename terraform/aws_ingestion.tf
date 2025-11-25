// Tệp: aws_ingestion.tf

// ---------------------------------------------------------------
// 1. S3 Buckets
// ---------------------------------------------------------------
resource "aws_s3_bucket" "uploads_bucket" {
  bucket = "${local.project_name}-uploads"

  tags = {
    Project = var.project_name
    Type    = "Uploads"
  }
}

resource "aws_s3_bucket" "transcripts_bucket" {
  bucket = "${local.project_name}-transcripts"

  tags = {
    Project = var.project_name
    Type    = "Transcripts"
  }
}

// ---------------------------------------------------------------
// 2. SQS Queue (Bộ đệm)
// ---------------------------------------------------------------
resource "aws_sqs_queue" "transcription_queue" {
  name                       = "${local.project_name}-transcription-queue"
  visibility_timeout_seconds = 300
}

// ---------------------------------------------------------------
// 3. Kết nối S3 -> SQS
// ---------------------------------------------------------------

data "aws_iam_policy_document" "sqs_policy_doc" {
  statement {
    sid    = "AllowS3ToSendMessage"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }
    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.transcription_queue.arn]
    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.uploads_bucket.arn]
    }
  }
}

resource "aws_sqs_queue_policy" "main" {
  queue_url = aws_sqs_queue.transcription_queue.id
  policy    = data.aws_iam_policy_document.sqs_policy_doc.json
}

resource "aws_s3_bucket_notification" "uploads_notification" {
  bucket = aws_s3_bucket.uploads_bucket.id

  queue {
    queue_arn     = aws_sqs_queue.transcription_queue.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "uploads/"
  }

  depends_on = [aws_sqs_queue_policy.main]
}
