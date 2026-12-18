resource "aws_apigatewayv2_api" "main" {
  name          = "monthly-budget-api-tf"
  protocol_type = "HTTP"
}

resource "aws_apigatewayv2_integration" "vin_decoder" {
  api_id                 = aws_apigatewayv2_api.main.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.vin_decoder.invoke_arn
  integration_method     = "POST"
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "vin" {
  api_id    = aws_apigatewayv2_api.main.id
  route_key = "GET /api/vin/{vin}"
  target    = "integrations/${aws_apigatewayv2_integration.vin_decoder.id}"
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.main.id
  name        = "$default"
  auto_deploy = true

  default_route_settings {
    throttling_rate_limit  = 5
    throttling_burst_limit = 10
  }
}