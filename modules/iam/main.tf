data "aws_iam_policy_document" "assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test        = "StringEquals"
      variable    = "${var.oidc_issuer_url}:sub"
      values      = ["system:serviceaccount:${var.namespace}:${var.service_account}"]
    }

    condition {
      test        = "StringEquals"
      variable    = "${var.oidc_issuer_url}:aud"
      values      = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  name                  = "${var.cluster_name}-alb-controller"
  assume_role_policy    = data.aws_iam_policy_document.assume.json
  tags                  = var.tags
}

resource "aws_iam_policy" "this" {
  name                  = "${var.cluster_name}-alb-controller"
  policy                = file("${path.module}/policies/alb-controller.json")
  tags                  = var.tags
}

resource "aws_iam_role_policy_attachment" "this" {
  role                  = aws_iam_role.this.name
  policy_arn            = aws_iam_policy.this.arn
}
