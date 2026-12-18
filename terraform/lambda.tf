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