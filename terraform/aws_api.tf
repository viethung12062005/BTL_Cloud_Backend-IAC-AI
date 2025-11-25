// Tệp: aws_api.tf

// ---------------------------------------------------------------
// 1. Định nghĩa REST API
// ---------------------------------------------------------------
resource "aws_api_gateway_rest_api" "main" {
  name        = "${local.project_name}-api"
  description = "API để truy xuất kết quả phân tích"
  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

// ---------------------------------------------------------------
// 2. Bộ ủy quyền Cognito (Authorizer)
// ---------------------------------------------------------------
resource "aws_api_gateway_authorizer" "cognito_auth" {
  name            = "CognitoAuthorizer"
  rest_api_id     = aws_api_gateway_rest_api.main.id
  type            = "COGNITO_USER_POOLS"
  provider_arns   = [aws_cognito_user_pool.main.arn]
  identity_source = "method.request.header.Authorization"
}

// ---------------------------------------------------------------
// 3. Tài nguyên (Resource) & Phương thức (Method)
// ---------------------------------------------------------------
resource "aws_api_gateway_resource" "results_resource" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "results"
}

resource "aws_api_gateway_resource" "proxy_resource" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_resource.results_resource.id
  path_part   = "{job_id}"
}

resource "aws_api_gateway_method" "proxy_method" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = aws_api_gateway_resource.proxy_resource.id
  http_method   = "GET"
  authorization = "COGNITO_USER_POOLS"
  authorizer_id = aws_api_gateway_authorizer.cognito_auth.id
}

// ---------------------------------------------------------------
// 4. Tích hợp (Integration) với Lambda
// ---------------------------------------------------------------
resource "aws_api_gateway_integration" "lambda_integration" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.proxy_resource.id
  http_method = aws_api_gateway_method.proxy_method.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.fn_get_results.invoke_arn
}

resource "aws_lambda_permission" "api_gw_to_lambda" {
  statement_id  = "AllowAPIGatewayToInvokeLambda"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.fn_get_results.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/${aws_api_gateway_method.proxy_method.http_method}${aws_api_gateway_resource.proxy_resource.path}"
}

// ---------------------------------------------------------------
// 5. Triển khai (Deployment)
// ---------------------------------------------------------------
resource "aws_api_gateway_deployment" "main" {
  rest_api_id = aws_api_gateway_rest_api.main.id

  triggers = {
    redeployment = sha1(jsonencode({
      integration = aws_api_gateway_integration.lambda_integration.id
      method      = aws_api_gateway_method.proxy_method.id
      resource    = aws_api_gateway_resource.proxy_resource.id
    }))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "production" {
  deployment_id = aws_api_gateway_deployment.main.id
  rest_api_id   = aws_api_gateway_rest_api.main.id
  stage_name    = "prod"
}
