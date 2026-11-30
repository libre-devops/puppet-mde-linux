# Security policy

## Reporting a vulnerability

Report vulnerabilities in this module privately, through [GitHub's private vulnerability reporting](https://github.com/libre-devops/puppet-mde-linux/security/advisories/new). Do not open a public issue.

Vulnerabilities in Defender for Endpoint itself go to the [Microsoft Security Response Center](https://msrc.microsoft.com/report).

## What the module handles that is sensitive

- **Onboarding and offboarding packages.** They tie a device to your organisation. The class takes them as `Sensitive`, the module's Hiera data converts them to `Sensitive` from any backend, and the files are written readable by root only and without a diff, so they never show in reports, logs or catalogue diffs. Offboarding removes the onboarding package, so the device cannot onboard itself again by accident.
- **The organisation.** With `check_onboarding_org_id`, a package for another tenant fails the catalogue before it reaches the node, and a device onboarded to another organisation fails it unless `force_onboarding` is set.
- **Signing keys.** The repository and Microsoft's public keys come from `libredevops-packages_microsoft_com`, which ships them and checks their fingerprints.
- **Releases.** Tags are signed, and the Forge archive is built and published by CI from the tagged commit.
