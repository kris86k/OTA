# Robomower GitHub Runner

Home Assistant add-on providing an organization-level GitHub Actions self-hosted runner for trusted OTA jobs and synchronization of allow-listed project files into Home Assistant.

## Configuration

- Organization URL: `https://github.com/Krisgk86`
- Runner name: `haos-robomower`
- Labels: `ha-ota`
- Registration token: generate a short-lived token in the GitHub organization under Settings → Actions → Runners → New self-hosted runner. Enter it only in the Home Assistant add-on options; never commit it.
- `sync_repositories`: comma-separated names of repositories allowed by the synchronizer manifest. Default: `RobomowerRTK`.

## Home Assistant file synchronization

The add-on maps the Home Assistant configuration directory into the runner container as `/config` with read/write access. The workflow `.github/workflows/ha-config-sync.yml` in the RobomowerRTK repository uses this mount to copy only files explicitly listed in `sync-repos.json` into their configured destinations (currently `/config/esphome`).

The repository selection in `sync_repositories` must match names in `sync-repos.json`. The workflow rejects unknown repository names and paths outside `/config/`. Do not add secrets or unrestricted directories to the sync manifest.

After updating the add-on, verify that the runner can write to `/config/esphome` by running the HA config-sync workflow. A failed writable-directory check means the mount permissions need attention; do not work around it by making the whole HA configuration world-writable.

## Runner storage and security

The organization runner is stored under `/data/actions-runner-org`. Any previous repository-scoped runner under `/data/actions-runner` is left untouched during migration.

Only use this runner for trusted workflows. It has host network access to reach devices on the local network and write access to the mapped Home Assistant configuration directory. Do not run workflows from untrusted pull requests on this runner.
