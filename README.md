# aws-get-secret

Fetches a JSON secret from AWS Secrets Manager and outputs it in your chosen format.

```sh
# Inject into the current shell
eval "$(aws-get-secret --secret-name my/secret --region eu-west-3 --format export)"

# Write a .env file
aws-get-secret --secret-name my/secret --region eu-west-3 --format env > .env

# Use as JSON
aws-get-secret --secret-name my/secret --region eu-west-3 --format json | jq
```

The secret must be a flat JSON object with string values:

```json
{ "DB_URL": "postgres://...", "API_KEY": "abc123" }
```

## Usage

AWS credentials are resolved via the standard credential chain (env vars, `~/.aws/credentials`, IAM role, etc.).

```
aws-get-secret --secret-name <name-or-arn> --region <aws-region> --format <format>
```

| Flag | Description |
|---|---|
| `--secret-name` | Name or ARN of the secret (required) |
| `--region` | AWS region (required) |
| `--format` | Output format: `export`, `env`, or `json` (required) |

| Format | Output |
|---|---|
| `export` | `export KEY='value'` — ready to `eval` in a shell |
| `env` | `KEY='value'` — compatible with `.env` files |
| `json` | Pretty-printed JSON object |


## Install

### In Docker Image

The binary is published as a minimal multi-arch Docker image (`FROM scratch`). Copy it into your own image and use it in your entrypoint or init scripts to inject secrets at container startup.

```dockerfile
FROM ghcr.io/tofran/aws-get-secret:latest AS aws-get-secret

FROM your-base-image
COPY --from=aws-get-secret /aws-get-secret /usr/local/bin/aws-get-secret

# Now you can use aws-get-secret to load secrets.
```

The container must have AWS credentials available — typically via an IAM role attached to the task or pod (ECS task role, EKS IRSA, etc.), alternatively with traditional AWS access and secret key environment variables.

### Use via docker on your host

```sh
docker run --rm \
  -e AWS_ACCESS_KEY_ID \
  -e AWS_SECRET_ACCESS_KEY \
  ghcr.io/tofran/aws-get-secret --secret-name my/secret --region eu-west-3 --format json \
  | jq
```

AWS credentials are forwarded from your host environment variables.

### From source

```sh
go install github.com/tofran/aws-get-secret@latest
```

## Development

**Requirements:** Go 1.21+, AWS credentials with Secrets Manager access.

```sh
# Build
go build -o aws-get-secret .

# Run
./aws-get-secret --secret-name my/secret --region eu-west-3 --format export
```

See `./test-scripts` for full end-to-end integration tests.

## License

MIT
