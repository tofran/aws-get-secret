#!/usr/bin/env bash
set -euo pipefail

if [ "${1:-}" = "" ] || [ "${2:-}" = "" ]; then
  echo "Usage: $0 <binary> <test-env-name> [region]" >&2
  exit 1
fi

BINARY="$1"
TEST_ENV_NAME="$2"
REGION="${3:-eu-west-3}"
PREFIX="aws-get-secret/integration-tests/${TEST_ENV_NAME}"

PASS=0
FAIL=0

assert_success() {
  local description="$1"
  local expected="$2"
  local actual="$3"

  if [ "$actual" = "$expected" ]; then
    echo "  PASS: $description"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $description"
    echo "        expected: $expected"
    echo "        actual:   $actual"
    FAIL=$((FAIL + 1))
  fi
}

assert_exit_code() {
  local description="$1"
  local expected="$2"
  local actual="$3"

  if [ "$actual" -eq "$expected" ]; then
    echo "  PASS: $description"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $description"
    echo "        expected exit code: $expected"
    echo "        actual exit code:   $actual"
    FAIL=$((FAIL + 1))
  fi
}

assert_stderr_contains() {
  local description="$1"
  local needle="$2"
  local actual="$3"

  if echo "$actual" | grep -qF -- "$needle"; then
    echo "  PASS: $description"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $description"
    echo "        expected stderr to contain: $needle"
    echo "        actual stderr: $actual"
    FAIL=$((FAIL + 1))
  fi
}

EXPECTED_CERT=$'-----BEGIN PUBLIC KEY-----\nMIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEArRvQQk67KZHm/xVoC0Gl\n4ZK6Q1gw25JQRAOScY8j1NHd+XWpfHT7YUUYnysiChFng+urhi03n+hXWynGpIn/\nyyU2hBmHvmUbHZAV605bSCT7/KSZC6NGwOlByUN0jXFiGmE695t4pI8PQ3jJwLD+\nZ2HDK2u88V5Dnzs5u6eiH4bWEXzsIuT2AjjNg9kZsjVVyD/F230Y7OHIwj960OFk\nJCB27EZ13rXJ8EoZpp6ybtE3QisGh5euf0fD4rUzPyDXKiX6NDwpfSWVzqnW/YBL\nW2CgZD4Lcx9nVQ/xYI64CVOKPV6aJU6P/Oeh5j0BxyUBs1kXKdaDHDsJwO+zhxZE\nDwIDAQAB\n-----END PUBLIC KEY-----'

echo ""
echo "==> JSON secret: happy path (--format export)"
OUTPUT=$("$BINARY" --region "$REGION" --secret-name "$PREFIX/json" --format export)
EXIT=$?
assert_exit_code "exits 0" 0 "$EXIT"
assert_success "exports SAMPLE_DB_URL" "export SAMPLE_DB_URL='postgres://user:pass@localhost/db'" "$(echo "$OUTPUT" | grep SAMPLE_DB_URL)"
assert_success "exports SAMPLE_API_KEY" "export SAMPLE_API_KEY='abc123'" "$(echo "$OUTPUT" | grep SAMPLE_API_KEY)"
if echo "$OUTPUT" | grep -q "BEGIN PUBLIC KEY"; then
  echo "  PASS: export output contains SAMPLE_MULTILINE_CERTIFICATE"
  PASS=$((PASS + 1))
else
  echo "  FAIL: export output missing SAMPLE_MULTILINE_CERTIFICATE"
  FAIL=$((FAIL + 1))
fi

echo ""
echo "==> JSON secret: eval sets env vars"
eval "$OUTPUT"
assert_success "SAMPLE_DB_URL is set" "postgres://user:pass@localhost/db" "${SAMPLE_DB_URL:-}"
assert_success "SAMPLE_API_KEY is set" "abc123" "${SAMPLE_API_KEY:-}"
assert_success "SAMPLE_MULTILINE_CERTIFICATE is set" "$EXPECTED_CERT" "${SAMPLE_MULTILINE_CERTIFICATE:-}"

echo ""
echo "==> JSON secret: --format env"
OUTPUT=$("$BINARY" --region "$REGION" --secret-name "$PREFIX/json" --format env)
assert_success "env SAMPLE_API_KEY has no export prefix" "SAMPLE_API_KEY='abc123'" "$(echo "$OUTPUT" | grep "^SAMPLE_API_KEY=")"
if echo "$OUTPUT" | grep -q "^export "; then
  echo "  FAIL: env format should not contain 'export'"
  FAIL=$((FAIL + 1))
else
  echo "  PASS: env format contains no 'export' prefix"
  PASS=$((PASS + 1))
fi
if echo "$OUTPUT" | grep -q "BEGIN PUBLIC KEY"; then
  echo "  PASS: env output contains SAMPLE_MULTILINE_CERTIFICATE"
  PASS=$((PASS + 1))
else
  echo "  FAIL: env output missing SAMPLE_MULTILINE_CERTIFICATE"
  FAIL=$((FAIL + 1))
fi

echo ""
echo "==> JSON secret: --format json"
OUTPUT=$("$BINARY" --region "$REGION" --secret-name "$PREFIX/json" --format json)
if echo "$OUTPUT" | python3 -c "import json,sys; d=json.load(sys.stdin); assert d['SAMPLE_API_KEY']=='abc123'" 2>/dev/null; then
  echo "  PASS: json output is valid JSON with SAMPLE_API_KEY"
  PASS=$((PASS + 1))
else
  echo "  FAIL: json output invalid or missing SAMPLE_API_KEY"
  FAIL=$((FAIL + 1))
fi
if echo "$OUTPUT" | python3 -c "import json,sys; d=json.load(sys.stdin); assert 'BEGIN PUBLIC KEY' in d['SAMPLE_MULTILINE_CERTIFICATE']" 2>/dev/null; then
  echo "  PASS: json output contains SAMPLE_MULTILINE_CERTIFICATE"
  PASS=$((PASS + 1))
else
  echo "  FAIL: json output missing or malformed SAMPLE_MULTILINE_CERTIFICATE"
  FAIL=$((FAIL + 1))
fi

echo ""
echo "==> Plain string secret: should fail"
STDERR=$("$BINARY" --region "$REGION" --secret-name "$PREFIX/plain" --format export 2>&1 >/dev/null || true)
EXIT=$("$BINARY" --region "$REGION" --secret-name "$PREFIX/plain" --format export > /dev/null 2>&1; echo $?) || EXIT=$?
assert_exit_code "exits non-zero" 1 "$EXIT"
assert_stderr_contains "error mentions JSON" "not a JSON object" "$STDERR"

echo ""
echo "==> Nested/non-string secret: should fail"
STDERR=$("$BINARY" --region "$REGION" --secret-name "$PREFIX/nested" --format export 2>&1 >/dev/null || true)
EXIT=$("$BINARY" --region "$REGION" --secret-name "$PREFIX/nested" --format export > /dev/null 2>&1; echo $?) || EXIT=$?
assert_exit_code "exits non-zero" 1 "$EXIT"
assert_stderr_contains "error mentions key name" "SAMPLE_KEY" "$STDERR"
assert_stderr_contains "error mentions not a string" "not a string" "$STDERR"

echo ""
echo "==> Missing flags: should fail"
STDERR=$("$BINARY" 2>&1 || true)
EXIT=$("$BINARY" > /dev/null 2>&1; echo $?) || EXIT=$?
assert_exit_code "exits non-zero when no flags" 1 "$EXIT"

echo ""
echo "==> Missing --format flag: should fail"
STDERR=$("$BINARY" --region "$REGION" --secret-name "$PREFIX/json" 2>&1 || true)
EXIT=$("$BINARY" --region "$REGION" --secret-name "$PREFIX/json" > /dev/null 2>&1; echo $?) || EXIT=$?
assert_exit_code "exits non-zero when --format missing" 1 "$EXIT"
assert_stderr_contains "error mentions --format" "--format is required" "$STDERR"

echo ""
echo "========================================"
echo "  Results: $PASS passed, $FAIL failed"
echo "========================================"
echo ""

[ "$FAIL" -eq 0 ]
