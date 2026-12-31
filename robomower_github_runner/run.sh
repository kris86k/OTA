#!/usr/bin/env bash
set -Eeuo pipefail

CONFIG_PATH=/data
RUNNER_DIR="${CONFIG_PATH}/actions-runner-org"
OPTIONS=/data/options.json
RUNNER_USER=gha-runner
HA_ESPHOME_DIR=/config/esphome

if [[ ! -f "$OPTIONS" ]]; then
  echo "Brak /data/options.json"
  exit 1
fi

REPOSITORY_URL="$(jq -r '.repository_url' "$OPTIONS")"
RUNNER_NAME="$(jq -r '.runner_name' "$OPTIONS")"
RUNNER_LABELS="$(jq -r '.runner_labels' "$OPTIONS")"
REGISTRATION_TOKEN="$(jq -r '.registration_token' "$OPTIONS")"
# Read only the required add-on option while privileged. Pass its value to
# the unprivileged runner process; never grant the runner access to /data.
SYNC_REPOSITORIES="$(jq -r '.sync_repositories // ""' "$OPTIONS")"

if [[ -z "$REPOSITORY_URL" || "$REPOSITORY_URL" == "null" ]]; then
  echo "Ustaw URL organizacji w konfiguracji dodatku."
  exit 1
fi

mkdir -p "$RUNNER_DIR"

if [[ ! -x "$RUNNER_DIR/run.sh" ]]; then
  echo "Pobieranie aktualnego GitHub Actions Runner..."
  RELEASE_JSON="$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest)"
  VERSION="$(echo "$RELEASE_JSON" | jq -r '.tag_name | ltrimstr("v")')"
  if [[ -z "$VERSION" || "$VERSION" == "null" ]]; then
    echo "Nie udało się ustalić wersji GitHub Actions Runner."
    exit 1
  fi
  ASSET_URL="https://github.com/actions/runner/releases/download/v${VERSION}/actions-runner-linux-x64-${VERSION}.tar.gz"
  curl --fail --location --show-error "$ASSET_URL" -o /tmp/actions-runner.tar.gz
  tar -xzf /tmp/actions-runner.tar.gz -C "$RUNNER_DIR"
  rm -f /tmp/actions-runner.tar.gz
fi

# GitHub Actions Runner refuses to run as root. Keep the container's
# entrypoint privileged only for setup; run config.sh and run.sh unprivileged.
if ! id "$RUNNER_USER" >/dev/null 2>&1; then
  useradd --system --home-dir "$RUNNER_DIR" --no-create-home --shell /usr/sbin/nologin "$RUNNER_USER"
fi
chown -R "$RUNNER_USER":"$RUNNER_USER" "$RUNNER_DIR"

# Grant write access only to the ESPHome configuration tree. ACLs preserve
# existing ownership and permissions for Home Assistant and other add-ons.
if [[ -d "$HA_ESPHOME_DIR" ]]; then
  setfacl -R -m "u:${RUNNER_USER}:rwX" "$HA_ESPHOME_DIR"
  find "$HA_ESPHOME_DIR" -type d -exec setfacl -m "d:u:${RUNNER_USER}:rwX" {} +
  echo "Przyznano użytkownikowi ${RUNNER_USER} zapis do ${HA_ESPHOME_DIR} (ACL)."
else
  echo "Uwaga: katalog ${HA_ESPHOME_DIR} jeszcze nie istnieje; synchronizator sprawdzi go przy uruchomieniu."
fi

if [[ ! -f "$RUNNER_DIR/.runner" ]]; then
  if [[ -z "$REGISTRATION_TOKEN" || "$REGISTRATION_TOKEN" == "null" ]]; then
    echo "Brak tokenu rejestracyjnego. Wygeneruj go w organizacji GitHub > Settings > Actions > Runners > New self-hosted runner i wklej w konfiguracji dodatku."
    exit 1
  fi
  echo "Rejestrowanie runnera na poziomie organizacji..."
  (
    cd "$RUNNER_DIR"
    runuser -u "$RUNNER_USER" -- env HOME="$RUNNER_DIR" ./config.sh \
      --url "$REPOSITORY_URL" \
      --token "$REGISTRATION_TOKEN" \
      --name "$RUNNER_NAME" \
      --labels "$RUNNER_LABELS" \
      --work "_work" \
      --unattended \
      --replace
  )
fi

echo "Runner organizacyjny aktywny: $RUNNER_NAME"
cd "$RUNNER_DIR"
exec runuser -u "$RUNNER_USER" -- env HOME="$RUNNER_DIR" SYNC_REPOSITORIES="$SYNC_REPOSITORIES" ./run.sh
