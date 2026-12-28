#!/usr/bin/env bash
set -Eeuo pipefail

CONFIG_PATH=/data
RUNNER_DIR="${CONFIG_PATH}/actions-runner-org"
OPTIONS=/data/options.json

if [[ ! -f "$OPTIONS" ]]; then
  echo "Brak /data/options.json"
  exit 1
fi

REPOSITORY_URL="$(jq -r '.repository_url' "$OPTIONS")"
RUNNER_NAME="$(jq -r '.runner_name' "$OPTIONS")"
RUNNER_LABELS="$(jq -r '.runner_labels' "$OPTIONS")"
REGISTRATION_TOKEN="$(jq -r '.registration_token' "$OPTIONS")"

if [[ -z "$REPOSITORY_URL" || "$REPOSITORY_URL" == "null" ]]; then
  echo "Ustaw URL organizacji w konfiguracji dodatku."
  exit 1
fi

mkdir -p "$RUNNER_DIR"

if [[ ! -x "$RUNNER_DIR/run.sh" ]]; then
  echo "Pobieranie aktualnego GitHub Actions Runner..."
  RELEASE_JSON="$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest)"
  VERSION="$(echo "$RELEASE_JSON" | jq -r '.tag_name | ltrimstr("v")')"
  ASSET_URL="https://github.com/actions/runner/releases/download/v${VERSION}/actions-runner-linux-x64-${VERSION}.tar.gz"
  curl -fL "$ASSET_URL" -o /tmp/actions-runner.tar.gz
  tar -xzf /tmp/actions-runner.tar.gz -C "$RUNNER_DIR"
  rm -f /tmp/actions-runner.tar.gz
fi

if [[ ! -f "$RUNNER_DIR/.runner" ]]; then
  if [[ -z "$REGISTRATION_TOKEN" || "$REGISTRATION_TOKEN" == "null" ]]; then
    echo "Brak tokenu rejestracyjnego. Wygeneruj go w organizacji GitHub > Settings > Actions > Runners > New self-hosted runner i wklej w konfiguracji dodatku."
    exit 1
  fi
  echo "Rejestrowanie runnera na poziomie organizacji..."
  "$RUNNER_DIR/config.sh" \
    --url "$REPOSITORY_URL" \
    --token "$REGISTRATION_TOKEN" \
    --name "$RUNNER_NAME" \
    --labels "$RUNNER_LABELS" \
    --work "_work" \
    --unattended \
    --replace
fi

echo "Runner organizacyjny aktywny: $RUNNER_NAME"
cd "$RUNNER_DIR"
exec ./run.sh
