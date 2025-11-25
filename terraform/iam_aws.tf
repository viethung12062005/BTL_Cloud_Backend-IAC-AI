# Tệp: iam_aws.tf

# ---------------------------------------------------------------
# 1. Định nghĩa các Nhóm (Groups) theo vai trò
# ---------------------------------------------------------------
resource "aws_iam_group" "backend_devs" {
  name = "BackendDevsGroup"
  path = "/users/"
}

resource "aws_iam_group" "frontend_devs" {
  name = "FrontendDevsGroup"
  path = "/users/"
}

resource "aws_iam_group" "ai_engineers" {
  name = "AIEngineersGroup"
  path = "/users/"
}

resource "aws_iam_group" "qa_engineers" {
  name = "QAEngineersGroup"
  path = "/users/"
}

# ---------------------------------------------------------------
# 2. Tạo Người dùng (Users) cho nhóm 6 người
# ---------------------------------------------------------------
# 2x Cloud Architects (sẽ sử dụng quyền admin, không cần user/group ở đây)

# 1x Backend
resource "aws_iam_user" "be_user_1" {
  name = "be.developer.1"
  path = "/users/"
}

# 1x Frontend
resource "aws_iam_user" "fe_user_1" {
  name = "fe.developer.1"
  path = "/users/"
}

# 1x AI
resource "aws_iam_user" "ai_user_1" {
  name = "ai.engineer.1"
  path = "/users/"
}

# 1x QA
resource "aws_iam_user" "qa_user_1" {
  name = "qa.engineer.1"
  path = "/users/"
}

# --- Generate initial random passwords for console login (sensitive) ---

# Create console login profiles. Terraform/AWS provider will generate the
# initial password automatically. If you provide a PGP public key via
# `var.pgp_public_key` (ASCII-armored), the provider will return
# `encrypted_password` which you can decrypt locally with the corresponding
# private key to obtain the plaintext initial password.
resource "aws_iam_user_login_profile" "be_user_1_login" {
  user                    = aws_iam_user.be_user_1.name
  pgp_key                 = length(var.pgp_public_key) > 0 ? var.pgp_public_key : null
  password_reset_required = true
}

resource "aws_iam_user_login_profile" "fe_user_1_login" {
  user                    = aws_iam_user.fe_user_1.name
  pgp_key                 = length(var.pgp_public_key) > 0 ? var.pgp_public_key : null
  password_reset_required = true
}

resource "aws_iam_user_login_profile" "ai_user_1_login" {
  user                    = aws_iam_user.ai_user_1.name
  pgp_key                 = length(var.pgp_public_key) > 0 ? var.pgp_public_key : null
  password_reset_required = true
}

resource "aws_iam_user_login_profile" "qa_user_1_login" {
  user                    = aws_iam_user.qa_user_1.name
  pgp_key                 = length(var.pgp_public_key) > 0 ? var.pgp_public_key : null
  password_reset_required = true
}

data "aws_caller_identity" "current" {}

# Per-user policy documents allowing the user to change their own password
data "aws_iam_policy_document" "be_change_pw" {
  statement {
    actions   = ["iam:ChangePassword"]
    effect    = "Allow"
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/${aws_iam_user.be_user_1.name}"]
  }
}

data "aws_iam_policy_document" "fe_change_pw" {
  statement {
    actions   = ["iam:ChangePassword"]
    effect    = "Allow"
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/${aws_iam_user.fe_user_1.name}"]
  }
}

data "aws_iam_policy_document" "ai_change_pw" {
  statement {
    actions   = ["iam:ChangePassword"]
    effect    = "Allow"
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/${aws_iam_user.ai_user_1.name}"]
  }
}

data "aws_iam_policy_document" "qa_change_pw" {
  statement {
    actions   = ["iam:ChangePassword"]
    effect    = "Allow"
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/${aws_iam_user.qa_user_1.name}"]
  }
}

resource "aws_iam_user_policy" "be_user_change_pw" {
  name   = "BeUserChangePassword"
  user   = aws_iam_user.be_user_1.name
  policy = data.aws_iam_policy_document.be_change_pw.json
}

resource "aws_iam_user_policy" "fe_user_change_pw" {
  name   = "FeUserChangePassword"
  user   = aws_iam_user.fe_user_1.name
  policy = data.aws_iam_policy_document.fe_change_pw.json
}

resource "aws_iam_user_policy" "ai_user_change_pw" {
  name   = "AiUserChangePassword"
  user   = aws_iam_user.ai_user_1.name
  policy = data.aws_iam_policy_document.ai_change_pw.json
}

resource "aws_iam_user_policy" "qa_user_change_pw" {
  name   = "QaUserChangePassword"
  user   = aws_iam_user.qa_user_1.name
  policy = data.aws_iam_policy_document.qa_change_pw.json
}

# ---------------------------------------------------------------
# 3. Gán Người dùng vào Nhóm
# ---------------------------------------------------------------

# Backend developers membership
resource "aws_iam_group_membership" "be_membership" {
  name = "be-membership"

  users = [
    aws_iam_user.be_user_1.name,
  ]

  group = aws_iam_group.backend_devs.name
}

# Frontend developers membership
resource "aws_iam_group_membership" "fe_membership" {
  name = "fe-membership"

  users = [
    aws_iam_user.fe_user_1.name,
  ]

  group = aws_iam_group.frontend_devs.name
}

# AI engineers membership
resource "aws_iam_group_membership" "ai_membership" {
  name = "ai-membership"

  users = [
    aws_iam_user.ai_user_1.name,
  ]

  group = aws_iam_group.ai_engineers.name
}

# QA engineers membership
resource "aws_iam_group_membership" "qa_membership" {
  name = "qa-membership"

  users = [
    aws_iam_user.qa_user_1.name,
  ]

  group = aws_iam_group.qa_engineers.name
}
