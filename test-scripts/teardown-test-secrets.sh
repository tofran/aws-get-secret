#!/usr/bin/env bash
# Deletes ephemeral test secrets created by create-test-secrets.sh.
#
# Usage: teardown-test-secrets.sh <test-env-name> [region]
#   test-env-name  Same value used in create-test-secrets.sh
#   region         AWS region (default: eu-west-3)
set -euo pipefail

if [ "${1:-}" = "" ]; then
  echo "Usage: $0 <test-env-name> [region]" >&2
  exit 1
fi

TEST_ENV_NAME="$1"
REGION="${2:-eu-west-3}"
SECRET_PREFIX="aws-get-secret/integration-tests/${TEST_ENV_NAME}"

echo "==> Deleting test secrets"
echo "    Prefix: ${SECRET_PREFIX}"
echo "    Region: ${REGION}"

for secret in json plain nested; do
  NAME="${SECRET_PREFIX}/${secret}"
  if aws secretsmanager describe-secret --region "$REGION" --secret-id "$NAME" > /dev/null 2>&1; then
    aws secretsmanager delete-secret \
      --region "$REGION" \
      --secret-id "$NAME" \
      --force-delete-without-recovery > /dev/null
    echo "    Deleted: $NAME"
  else
    echo "    Skipped (not found): $NAME"
  fi
done

echo "==> Done"
