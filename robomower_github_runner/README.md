# Robomower GitHub Runner

Home Assistant add-on providing an organization-level GitHub Actions self-hosted runner for controlled OTA jobs.

## Configuration

- Organization URL: `https://github.com/Krisgk86`
- Runner name: `haos-robomower`
- Labels: `ha-ota`
- Registration token: generate a short-lived token in the GitHub organization under Settings → Actions → Runners → New self-hosted runner. Enter it only in the Home Assistant add-on options; never commit it.

The add-on stores the organization runner under `/data/actions-runner-org` and deliberately leaves any previous repository-scoped runner under `/data/actions-runner` untouched during migration.

Only use this runner for trusted workflows. It has host network access to reach the mower's local OTA endpoint.
