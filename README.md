# Monthly Budget

A car affordability calculator with a VIN lookup, deployed on AWS and managed entirely with Terraform.

Enter your income, living costs, and a car's price and loan terms, and the page shows your real monthly cash flow: loan payment, insurance, gas, and maintenance, plus a 60 vs. 72-month loan comparison. Paste a VIN and it decodes the vehicle (year, make, model, trim) through a small serverless API.

**Live demo:** https://d19ferx33ycq2k.cloudfront.net/

## Architecture

```mermaid
flowchart LR
    U[Browser] --> CF[CloudFront]
    CF -- "/*" --> S3[(S3 bucket<br/>private, OAC)]
    CF -- "/api/*" --> APIGW[API Gateway<br/>HTTP API]
    APIGW --> L[Lambda<br/>Python 3.13]
    L --> NHTSA[NHTSA vPIC API]
```

One CloudFront domain serves both the static site and the API. Requests to `/api/*` are forwarded to API Gateway, and everything else comes from a private S3 bucket. Because the page and the API share an origin, there is no CORS configuration and no hardcoded API URL in the frontend.

## Tech stack

| Layer | Choice |
|---|---|
| Frontend | Single-page HTML + vanilla JavaScript, Tailwind CSS compiled at build time |
| Hosting | S3 (private) behind CloudFront with Origin Access Control |
| API | API Gateway HTTP API, one route: `GET /api/vin/{vin}` |
| Compute | AWS Lambda (Python 3.13, arm64), standard library only |
| Data source | [NHTSA vPIC](https://vpic.nhtsa.dot.gov/api/) (free, no API key) |
| Infrastructure | Terraform |

## API

```
GET /api/vin/{vin}
```

Example response:

```json
{
  "vin": "1FADP3J23FL324698",
  "year": "2015",
  "make": "FORD",
  "model": "Focus",
  "trim": "Titanium",
  "body": "Sedan/Saloon",
  "fuel": "Gasoline",
  "cylinders": "4",
  "displacement_l": "2.0"
}
```

| Status | Meaning |
|---|---|
| 200 | VIN decoded |
| 400 | VIN is not 17 valid characters (letters and digits, no I, O, or Q) |
| 404 | VIN is well-formed but could not be decoded |
| 502 | NHTSA could not be reached |

The Lambda validates the VIN before calling NHTSA, so malformed input never costs an upstream request. The frontend also checks the length before calling the API at all.

## Repository layout

```
.
├── site/                       # Static site (index.html, styles.css)
├── lambda/vin_decoder/         # Lambda source (lambda_function.py)
└── terraform/
    ├── providers.tf            # AWS provider, version constraints
    ├── variables.tf            # Input variables
    ├── s3.tf                   # Private bucket, public access block, bucket policy
    ├── cloudfront.tf           # Origin access control, distribution, /api/* behavior
    ├── lambda.tf               # IAM role, logging permission, packaging, function, invoke permission
    ├── apigw.tf                # HTTP API, integration, route, $default stage with throttling
    └── outputs.tf              # Site URL, API URL
```

## Deploying it yourself

**Prerequisites:** Terraform 1.5+, AWS CLI v2, and AWS credentials with permission to create the resources above.

1. Create `terraform/terraform.tfvars` (it is git-ignored) and choose a globally unique bucket name:

   ```hcl
   bucket_name = "your-unique-bucket-name"
   ```

2. Build the infrastructure:

   ```
   cd terraform
   terraform init
   terraform plan
   terraform apply
   ```

3. Upload the site and clear CloudFront's cache (run from the repo root):

   ```
   aws s3 sync site/ s3://<your-bucket-name>
   aws cloudfront create-invalidation --distribution-id <distribution-id> --paths "/*"
   ```

   `terraform output site_url` prints the site address.

To tear everything down, empty the bucket and run `terraform destroy`.

## Design decisions

- **Private bucket with Origin Access Control.** The bucket blocks all public access. Its policy allows `s3:GetObject` only to the CloudFront service, and only when the request comes from this specific distribution (an `AWS:SourceArn` condition).
- **HTTP API instead of REST API.** Cheaper and simpler, and this project does not need REST-only features such as usage plans or request validation.
- **No third-party Lambda dependencies.** The function uses `urllib` from the standard library, so there is nothing to package or patch, and the deployment zip is a single file.
- **Throttling as code.** The `$default` stage sets a steady rate of 5 requests/second with a burst of 10, which limits the damage from a runaway client. These limits are best-effort, not a hard guarantee.
- **Least-privilege IAM.** The Lambda role can assume only from the Lambda service and has only the managed basic-execution permission (write logs). API Gateway may invoke the function only from this API.
- **Tailwind compiled at build time.** The CDN script is meant for development. The deployed site ships a small minified stylesheet instead.
- **Lambda timeout of 15 seconds.** The default of 3 seconds is shorter than the 8-second timeout the code allows for NHTSA, so Lambda would kill the function first.

## Problems hit along the way

- **Terraform drift from the CloudFront Free plan.** Switching the distribution to a flat-rate plan in the console attached a web ACL and changed the price class, and `terraform plan` then wanted to undo both. Those two attributes are managed outside Terraform and excluded with `lifecycle { ignore_changes }`.
- **Billing plan vs. infrastructure code.** Terraform creates the distribution on standard pay-as-you-go billing. The Free plan was attached manually in the console afterwards.
- **A missing Lambda permission looks like a server error.** The console adds the API Gateway invoke permission silently, and Terraform does not. Without `aws_lambda_permission`, the API returns a 500.
- **Route prefix must match CloudFront.** CloudFront forwards `/api/*` without stripping the prefix, so the API route includes `/api` and the stage is named `$default` (any other name adds a path prefix).

## Cost

The stack is built to run at or near $0/month at portfolio traffic: no WAF of my own, no custom domain, no database, and a Lambda and API Gateway usage level well inside their free allowances. A zero-spend AWS Budget alert emails me if anything is ever charged. Pricing and free-tier terms change, so check the AWS pricing pages before relying on this.

## Limitations

- The VIN lookup returns vehicle identity only. NHTSA does not provide prices, fuel economy, or insurance rates, so price, MPG, and insurance are still entered by hand.
- Deployment is manual for now (see above).

## Roadmap

- [ ] GitHub Actions deploy pipeline using OIDC (no stored AWS keys)
- [ ] DynamoDB cache for VIN results, with a TTL
- [ ] MPG autofill from fueleconomy.gov data
- [ ] Insurance estimate endpoint
- [ ] Remote Terraform state (S3 backend with locking)
- [ ] Tighten the Lambda invoke permission to the exact route
- [ ] Tests for the Lambda handler
