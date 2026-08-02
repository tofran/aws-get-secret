#!/usr/bin/env bash
# Creates ephemeral test secrets in AWS Secrets Manager.
# Run before integration tests; tear down with teardown-test-secrets.sh.
#
# Usage: create-test-secrets.sh <test-env-name> [region]
#   test-env-name  Unique name for this test run (e.g. pr-123, local-fran)
#   region         AWS region (default: eu-west-3)
set -euo pipefail

if [ "${1:-}" = "" ]; then
  echo "Usage: $0 <test-env-name> [region]" >&2
  exit 1
fi

TEST_ENV_NAME="$1"
REGION="${2:-eu-west-3}"
SECRET_PREFIX="aws-get-secret/integration-tests/${TEST_ENV_NAME}"

echo "==> Creating test secrets"
echo "    Prefix: ${SECRET_PREFIX}"
echo "    Region: ${REGION}"

# Valid JSON secret
aws secretsmanager create-secret \
  --region "$REGION" \
  --name "${SECRET_PREFIX}/json" \
  --secret-string '{"SAMPLE_DB_URL":"postgres://user:pass@localhost/db","SAMPLE_API_KEY":"abc123","SAMPLE_MULTILINE_CERTIFICATE":"-----BEGIN PUBLIC KEY-----\nMIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEArRvQQk67KZHm/xVoC0Gl\n4ZK6Q1gw25JQRAOScY8j1NHd+XWpfHT7YUUYnysiChFng+urhi03n+hXWynGpIn/\nyyU2hBmHvmUbHZAV605bSCT7/KSZC6NGwOlByUN0jXFiGmE695t4pI8PQ3jJwLD+\nZ2HDK2u88V5Dnzs5u6eiH4bWEXzsIuT2AjjNg9kZsjVVyD/F230Y7OHIwj960OFk\nJCB27EZ13rXJ8EoZpp6ybtE3QisGh5euf0fD4rUzPyDXKiX6NDwpfSWVzqnW/YBL\nW2CgZD4Lcx9nVQ/xYI64CVOKPV6aJU6P/Oeh5j0BxyUBs1kXKdaDHDsJwO+zhxZE\nDwIDAQAB\n-----END PUBLIC KEY-----"}' > /dev/null
echo "    Created: ${SECRET_PREFIX}/json"

# Plain string (not a JSON object) - should cause the binary to error
aws secretsmanager create-secret \
  --region "$REGION" \
  --name "${SECRET_PREFIX}/plain" \
  --secret-string 'not-a-json-object' > /dev/null
echo "    Created: ${SECRET_PREFIX}/plain"

# JSON with non-string values - should cause the binary to error
aws secretsmanager create-secret \
  --region "$REGION" \
  --name "${SECRET_PREFIX}/nested" \
  --secret-string '{"SAMPLE_KEY":{"nested":true},"SAMPLE_COUNT":42}' > /dev/null
echo "    Created: ${SECRET_PREFIX}/nested"

echo "==> Done"
