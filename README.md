<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Puppet module: Microsoft Defender for Endpoint on Linux

Installs, configures, onboards and offboards Microsoft Defender for Endpoint (`mdatp`) on Linux, from Microsoft's signed packages.microsoft.com repository, for OpenVox and Puppet. It does what [`libre_devops.mde_linux`](https://github.com/libre-devops/ansible-role-mde-linux) does for Ansible, and writes the same files.

[![CI](https://github.com/libre-devops/puppet-mde-linux/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/puppet-mde-linux/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/puppet-mde-linux?sort=semver&label=release)](https://github.com/libre-devops/puppet-mde-linux/releases/latest)
[![Forge](https://img.shields.io/puppetforge/v/libredevops/mde_linux?label=forge)](https://forge.puppet.com/modules/libredevops/mde_linux)
[![Licence](https://img.shields.io/github/license/libre-devops/puppet-mde-linux)](./LICENSE)

---

## What it does

| `ensure` | What happens |
|---|---|
| `present` (default) | Adds the repository for the release channel and Microsoft's signing keys, installs `mdatp`, writes the managed configuration profile you give, starts the agent, and onboards the device with the onboarding package from the Defender portal, then checks it is licensed, healthy and in the right organisation. |
| `present` with `onboard => false` | The same, without onboarding, as in a golden image. |
| `offboarded` | Offboards the device with the offboarding package, and keeps the agent. |
| `absent` | Offboards the device when an offboarding package is given, then removes the agent, and with `remove_data` its configuration, data and logs. |

| Part | What it is |
|---|---|
| `mde_linux` | The class you declare. |
| `mde_linux_managed_config` | A type for the managed configuration profile, `mdatp_managed.json`: replaced, or deep-merged into the file on the node. |
| `mde_linux::onboarding_org_id` | A function that reads the organisation inside an onboarding package. |
| `mde_linux` fact | What `mdatp health` reports: `licensed`, `healthy`, `org_id`, `app_version`, `release_ring` and more. |

Onboarding and offboarding follow Microsoft's own installer: the package goes into `/etc/opt/microsoft/mdatp`, readable by root only, and the agent picks it up. The class decides from the `mde_linux` fact: it writes the onboarding package only while the device is not licensed, so later runs change nothing, and a device onboarded to another organisation fails the catalogue before anything changes.

## Requirements

| What | Detail |
|---|---|
| Agent | OpenVox 8 or 9, or Puppet 8. |
| Modules | [`libredevops-packages_microsoft_com`](https://github.com/libre-devops/puppet-packages-microsoft-com), for the repository. |
| Nodes | A [supported system](#supported-systems) with systemd, on x86-64 or Arm64. No Python, unlike Ansible. |
| Network | HTTPS to `packages.microsoft.com` (or your mirror) and to the Defender for Endpoint service ([Microsoft Learn: Network connections](https://learn.microsoft.com/en-us/defender-endpoint/linux-support-connectivity)). |
| Defender | The onboarding package from the Defender portal: Settings, Endpoints, Onboarding, Linux Server, "Your preferred Linux configuration management tool". |

## Supported systems

| Family | Systems | Acceptance tested in CI |
|---|---|---|
| RHEL | RHEL, Rocky, AlmaLinux and Oracle Linux 8, 9 and 10 | AlmaLinux 9, Rocky 10 |
| Amazon | Amazon Linux 2023 | No |
| Debian | Debian 11, 12 and 13 | Debian 13 |
| Ubuntu | Ubuntu 22.04, 24.04 and 26.04 | Ubuntu 24.04 |
| SUSE | SLES 15 | SLES 15 |

Microsoft's own list is at [Microsoft Learn: Defender for Endpoint on Linux, system requirements](https://learn.microsoft.com/en-us/defender-endpoint/microsoft-defender-endpoint-linux#system-requirements). The unit tests cover every system above.

## Installation

```bash
puppet module install libredevops-mde_linux
```

Or in a `Puppetfile`:

```ruby
mod 'libredevops-packages_microsoft_com', '1.0.0'
mod 'libredevops-mde_linux', '1.0.0'
```

## Quick start

The onboarding package in Hiera, encrypted by [hiera-eyaml](https://github.com/voxpupuli/hiera-eyaml) or any other backend, as the whole content of `mdatp_onboard.json`:

```yaml
mde_linux::onboarding_content: ENC[PKCS7,...]
mde_linux::expected_org_id: 11111111-2222-4333-8444-555555555555
mde_linux::check_onboarding_org_id: true
```

```puppet
include mde_linux
```

The module's own Hiera data converts the onboarding and offboarding packages to `Sensitive`, whatever backend they come from, and the files are written without a diff, so they never show in reports or logs. To serve the package from Puppet's file server instead, set `onboarding_source`, such as `puppet:///modules/profile/mdatp_onboard.json`.

With `check_onboarding_org_id`, the catalogue reads the organisation inside the package when it compiles and fails if it is not `expected_org_id`, so a package for the wrong tenant never reaches the node. After onboarding, the checks wait for the device to be licensed and healthy, compare its organisation, and run Microsoft's cloud connectivity test.

## Parameters

Every parameter is in [`REFERENCE.md`](./REFERENCE.md). In short:

| Parameters | What they set |
|---|---|
| `ensure`, `channel` | Present, offboarded or absent, and the release channel: `prod`, `insiders-slow` or `insiders-fast`. Microsoft does not support switching channel in place: remove the agent first. |
| `package_ensure` | `installed`, `latest` or an exact version. |
| `manage_repository`, `remove_repository` | Whether to add the channel's repository, and to remove it with `absent`. A mirror is `packages_microsoft_com::url`. |
| `onboard`, `onboarding_content`, `onboarding_source`, `expected_org_id`, `check_onboarding_org_id`, `force_onboarding` | Onboarding. |
| `offboarding_content`, `offboarding_source` | Offboarding, for `offboarded` and `absent`. Microsoft's offboarding packages expire after 30 days. |
| `managed_config`, `managed_config_mode`, `managed_config_list_merge`, `managed_config_remove`, `restart_on_managed_config_change` | The managed configuration profile. |
| `verify`, `verify_connectivity`, `health_retries`, `health_delay` | The checks after onboarding. |
| `remove_data` | With `absent`, also delete `/etc/opt/microsoft/mdatp`, `/var/opt/microsoft/mdatp` and `/var/log/microsoft/mdatp`. |

## The managed configuration profile

`managed_config` is `mdatp_managed.json` in Microsoft's schema ([Microsoft Learn: Set preferences for Defender for Endpoint on Linux](https://learn.microsoft.com/en-us/defender-endpoint/linux-preferences)). Empty (the default) leaves the file alone, for example when Security Settings Management in the Defender portal applies the policy.

| `managed_config_mode` | What is written |
|---|---|
| `replace` (default) | The settings, as the whole file. |
| `merge` | The settings deep-merged into the file already on the node, so other settings are kept. Lists follow `managed_config_list_merge`: `replace`, `keep`, `append`, `prepend`, `append_rp` or `prepend_rp`, as Ansible's `combine` filter does, so the Puppet module and the Ansible role build the same file. |

Either way, the dotted paths in `managed_config_remove`, such as `antivirusEngine.exclusions`, are deleted afterwards. The file is written only when the result differs from what is there, before the agent starts, and `edr.tags` may only use the `GROUP` key, the one Microsoft supports. Most settings apply without a restart; set `restart_on_managed_config_change` for the diagnostic level and log rotation settings, which Microsoft lists as the exceptions.

```yaml
mde_linux::managed_config:
  antivirusEngine:
    enforcementLevel: real_time
  cloudService:
    enabled: true
    automaticDefinitionUpdateEnabled: true
  edr:
    tags:
      - key: GROUP
        value: production
```

## Examples

### Offboard, then remove

```yaml
mde_linux::ensure: offboarded
mde_linux::offboarding_content: ENC[PKCS7,...]
```

Then, or in one step:

```yaml
mde_linux::ensure: absent
mde_linux::offboarding_content: ENC[PKCS7,...]
mde_linux::remove_data: true
```

Without an offboarding package, `absent` removes the agent without offboarding, with a warning: the device stays in the Defender portal and its sensor health turns inactive after seven days.

### Move a device to another organisation

Offboard it with its current organisation's offboarding package, then apply the class again with the new organisation's onboarding package. Or set `force_onboarding => true` to write the new package over the old onboarding, which Microsoft does not recommend.

### Alongside Azure Arc

[`libredevops-azure_arc`](https://github.com/libre-devops/puppet-azure-arc) uses the same repository module, so both on one server share one definition of the `prod` repository.

## Troubleshooting

| Symptom | What to check |
|---|---|
| `This device is onboarded to organisation ...` | It is onboarded elsewhere. Offboard it with that organisation's package, or set `force_onboarding`. |
| `The onboarding package is for organisation ...` | The package is for another tenant. Download the right one from the Defender portal. |
| `Exec[mde_linux wait until licensed]` fails | The device did not onboard. Run `mdatp health` on it and check `health_issues`, and that it reaches the Defender service. |
| `Exec[mde_linux cloud connectivity test]` fails | Run `mdatp connectivity test` on the device, and compare with [Microsoft Learn: Network connections](https://learn.microsoft.com/en-us/defender-endpoint/linux-support-connectivity). |
| `edr.tags in mdatp_managed.json has the key ...` | Microsoft supports only the `GROUP` tag key. |

## OpenVox and Puppet

The module is written for [OpenVox](https://voxpupuli.org/openvox/), Vox Pupuli's community fork of Puppet, and works the same on Puppet 8, since the two share the language and the type and provider API. CI runs the unit tests on OpenVox 8, OpenVox 9 and Perforce's last public `puppet` gem (8.10), and the acceptance tests with OpenVox agents. Perforce's Puppet Core needs a licence to download, so its packages are not in the acceptance tests.

## Developing

You need Ruby 3.2 or later with its development headers and bundler, [just](https://github.com/casey/just), [uv](https://docs.astral.sh/uv/) for zizmor, and podman or Docker for the acceptance tests. CI runs the same recipes.

| Recipe | What it does |
|---|---|
| `just deps` | Installs the test and release gems into `vendor/bundle`. `PUPPET_GEM_VERSION='~> 8.10'` installs Perforce's puppet gem instead of OpenVox. |
| `just lint` | Syntax, puppet-lint with Vox Pupuli's plugins, the metadata, RuboCop, a check that `REFERENCE.md` is current, and zizmor on the workflows. |
| `just unit` | The unit tests: the class on every supported system, onboarding decided from the fact, the organisation checks, the profile's merges and list merges, the type and provider with a real file, the function and the fact. |
| `just acceptance <system> [collection]` | The acceptance tests in a container with a real OpenVox agent: the agent installed, configured and given the test onboarding package, the profile merged, then removed with its data, each manifest applied twice (the second run must change nothing). |
| `just reference` | Writes `REFERENCE.md`. |
| `just build` | Builds the Forge archive into `pkg/`. |
| `just secrets` | Scans the git history with gitleaks. |

The containers cannot be onboarded for real: the test onboarding package is Microsoft's layout with a made-up organisation. Test onboarding, health and offboarding on a test device in a test tenant. The Ansible role's checks role, [`libre_devops.mde_linux_checks`](https://github.com/libre-devops/ansible-role-mde-linux-checks), tests a device however it was set up, this module's included.

## Releasing

1. Move the Unreleased entries in [`CHANGELOG.md`](./CHANGELOG.md) under the new version, and set the version in `metadata.json`.
2. Run `just release 1.2.3`. It checks both, tags the commit, signed, and pushes the tag.
3. The Release workflow builds the archive, creates the GitHub release with it, and publishes it to the Forge with the `PUPPET_FORGE_API_KEY` secret, which the libre-devops organisation provides. If publishing fails, fix the cause and run the Release workflow by hand with the tag.

## Licence

[MIT](./LICENSE).
