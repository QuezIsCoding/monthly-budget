data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vin_decoder" {
  name               = "vin-decoder-tf-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role_policy_attachment" "vin_decoder_logs" {
  role       = aws_iam_role.vin_decoder.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

data "archive_file" "vin_decoder" {
  type        = "zip"
  source_file = "${path.module}/../lambda/vin_decoder/lambda_function.py"
  output_path = "${path.module}/vin_decoder.zip"
}

resource "aws_lambda_function" "vin_decoder" {
  function_name    = "vin-decoder-tf"
  role             = aws_iam_role.vin_decoder.arn
  runtime          = "python3.13"
  architectures    = ["arm64"]
  handler          = "lambda_function.lambda_handler"
  timeout          = 15
  filename         = data.archive_file.vin_decoder.output_path
  source_code_hash = data.archive_file.vin_decoder.output_base64sha256

  depends_on = [aws_iam_role_policy_attachment.vin_decoder_logs]
}

resource "aws_lambda_permission" "apigw_invoke" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.vin_decoder.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*/*"
}