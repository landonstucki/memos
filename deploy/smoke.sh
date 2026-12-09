#!/usr/bin/env bash
# Usage: smoke.sh <base-url> [expected-commit]
set -euo pipefail

BASE_URL="${1:?usage: smoke.sh <base-url> [expected-commit]}"
EXPECTED_COMMIT="${2:-}"
ATTEMPTS="${SMOKE_ATTEMPTS:-30}"
DELAY="${SMOKE_DELAY:-5}"
BASE_URL="${BASE_URL%/}"

for tool in curl jq; do
  command -v "$tool" >/dev/null 2>&1 || { echo "FAILED: $tool is required"; exit 1; }
done

fail() {
  echo "FAILED: $*"
  exit 1
}

echo "Smoke test against ${BASE_URL}"

ready=false
for attempt in $(seq 1 "${ATTEMPTS}"); do
  if curl -fsS --max-time 5 "${BASE_URL}/healthz" >/dev/null 2>&1; then
    profile="$(curl -fsS --max-time 5 "${BASE_URL}/api/instance/profile" 2>/dev/null || true)"
    commit="$(jq -r '.commit // empty' <<<"${profile}" 2>/dev/null || true)"
    version="$(jq -r '.version // empty' <<<"${profile}" 2>/dev/null || true)"
    if [ -z "${EXPECTED_COMMIT}" ] || [ "${commit}" = "${EXPECTED_COMMIT}" ]; then
      echo "  healthy: version ${version:-unknown}, commit ${commit:-unknown}"
      ready=true
      break
    fi
    echo "  attempt ${attempt}/${ATTEMPTS}: healthy, but still commit ${commit:-unknown}"
  else
    echo "  attempt ${attempt}/${ATTEMPTS}: not answering yet"
  fi
  sleep "${DELAY}"
done

if [ "${ready}" != true ]; then
  fail "${BASE_URL} never became healthy${EXPECTED_COMMIT:+ on commit ${EXPECTED_COMMIT}}"
fi

page="$(curl -fsS --max-time 10 "${BASE_URL}/")"
grep -q 'id="root"' <<<"${page}" || fail "the web app page did not load"
asset="$(grep -o 'src="[^"]*\.js"' <<<"${page}" | sed -n '1{s/^src="//;s/"$//;p;}' || true)"
[ -n "${asset}" ] || fail "the web app page does not load any script"
case "${asset}" in
  http://* | https://*) asset_url="${asset}" ;;
  /*) asset_url="${BASE_URL}${asset}" ;;
  *) asset_url="${BASE_URL}/${asset}" ;;
esac
curl -fsS --max-time 20 -o /dev/null "${asset_url}" || fail "could not fetch ${asset_url}"
echo "  web app ok"

if [ "${SMOKE_WRITE:-0}" = "1" ]; then
  api="${BASE_URL}/api"
  username="smoke-admin"
  password="smoke-$(date +%s)-${RANDOM}"

  created="$(curl -fsS --max-time 10 -H 'Content-Type: application/json' \
    --data "$(jq -nc --arg u "${username}" --arg p "${password}" '{username:$u,password:$p,email:"smoke@example.test"}')" \
    "${api}/users")"
  jq -e --arg u "${username}" '.username == $u and .role == "ADMIN"' <<<"${created}" >/dev/null ||
    fail "the first account was not created as an admin"
  echo "  account created"

  token="$(curl -fsS --max-time 10 -H 'Content-Type: application/json' \
    --data "$(jq -nc --arg u "${username}" --arg p "${password}" '{passwordCredentials:{username:$u,password:$p}}')" \
    "${api}/auth/signin" | jq -er '.accessToken')" || fail "sign-in did not return an access token"
  echo "  signed in"

  content="smoke test memo"
  curl -fsS --max-time 10 -H "Authorization: Bearer ${token}" -H 'Content-Type: application/json' \
    --data "$(jq -nc --arg c "${content}" '{content:$c,visibility:"PRIVATE"}')" \
    "${api}/memos?memoId=smoke-test" |
    jq -e --arg c "${content}" '.name == "memos/smoke-test" and .content == $c' >/dev/null ||
    fail "the memo was not saved"

  curl -fsS --max-time 10 -H "Authorization: Bearer ${token}" "${api}/memos/smoke-test" |
    jq -e --arg c "${content}" '.content == $c' >/dev/null || fail "the memo could not be read back"
  echo "  memo saved and read back"
fi

echo "Smoke test passed"
