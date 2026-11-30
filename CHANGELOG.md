# Changelog

Notable changes to this module. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## Unreleased

## 1.0.0 - 2026-11-30

### Added

- The `mde_linux` class, doing what the Ansible role `libre_devops.mde_linux` does: `present`, `offboarded` and `absent`, `onboard => false` to install and configure without onboarding, and the `prod`, `insiders-slow` and `insiders-fast` channels.
- The repository and Microsoft's signing keys through `libredevops-packages_microsoft_com`, so this module and `libredevops-azure_arc` share one definition on a node.
- Onboarding and offboarding as Microsoft's installer does them, decided from the `mde_linux` fact so later runs change nothing, with the packages readable by root only and written without a diff; a catalogue that fails for a device onboarded to another organisation; and checks after onboarding for the licence, health, organisation and cloud connectivity.
- `check_onboarding_org_id`, which reads the organisation inside the onboarding package when the catalogue compiles, with the `mde_linux::onboarding_org_id` function.
- The `mde_linux_managed_config` type for `mdatp_managed.json`: replace or deep-merge, list merges as Ansible's `combine` filter does them, dotted paths removed, and only Microsoft's `GROUP` tag key allowed.
- The `mde_linux` fact, from `mdatp health`.
- Onboarding and offboarding packages from Hiera converted to `Sensitive` by the module's own data, whatever the backend.
- Unit tests of the class on every supported system with OpenVox 8 and 9 and Puppet 8, and of the type, provider, profile builder, function and fact; acceptance tests in containers with OpenVox 8 and 9 agents on AlmaLinux 9, Rocky 10, Debian 13, Ubuntu 24.04 and SLES 15.
