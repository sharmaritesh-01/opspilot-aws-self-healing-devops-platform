variable "project" { type = string }
variable "region" { type = string }
variable "account_id" { type = string }
variable "token" {
  type      = string
  sensitive = true
}
variable "source_file" { type = string }

data "archive_file" "fn" {
  type        = "zip"
  source_file = var.source_file
  output_path = "${path.root}/.build/auto_remediate.zip"
}

resource "aws_dynamodb_table" "actions" {
  name         = "${var.project}-actions"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"
  attribute {
    name = "id"
    type = "S"
  }
}

resource "aws_iam_role" "fn" {
  name = "${var.project}-remediate-${var.region}"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "lambda.amazonaws.com" } }]
  })
}

resource "aws_iam_role_policy_attachment" "logs" {
  role       = aws_iam_role.fn.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "fn" {
  name = "remediate"
  role = aws_iam_role.fn.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ssm:SendCommand"
        Resource = "arn:aws:ssm:${var.region}::document/AWS-RunShellScript"
      },
      {
        Effect    = "Allow"
        Action    = "ssm:SendCommand"
        Resource  = "arn:aws:ec2:${var.region}:${var.account_id}:instance/*"
        Condition = { StringEquals = { "ssm:resourceTag/Project" = var.project } }
      },
      { Effect = "Allow", Action = "dynamodb:PutItem", Resource = aws_dynamodb_table.actions.arn },
    ]
  })
}

resource "aws_lambda_function" "fn" {
  function_name    = "${var.project}-auto-remediate"
  role             = aws_iam_role.fn.arn
  runtime          = "python3.13"
  handler          = "auto_remediate.handler"
  filename         = data.archive_file.fn.output_path
  source_code_hash = data.archive_file.fn.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      TABLE = aws_dynamodb_table.actions.name
      TOKEN = var.token
    }
  }
}

resource "aws_lambda_function_url" "fn" {
  function_name      = aws_lambda_function.fn.function_name
  authorization_type = "NONE"
}

# New function URLs need both permissions. The code checks the shared token.
resource "aws_lambda_permission" "url" {
  statement_id           = "PublicInvokeUrl"
  action                 = "lambda:InvokeFunctionUrl"
  function_name          = aws_lambda_function.fn.function_name
  principal              = "*"
  function_url_auth_type = "NONE"
}

resource "aws_lambda_permission" "invoke" {
  statement_id             = "PublicInvokeViaUrl"
  action                   = "lambda:InvokeFunction"
  function_name            = aws_lambda_function.fn.function_name
  principal                = "*"
  invoked_via_function_url = true
}

output "function_url" { value = aws_lambda_function_url.fn.function_url }
