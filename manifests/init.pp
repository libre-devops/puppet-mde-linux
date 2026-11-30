# @summary Install, configure, onboard and offboard Microsoft Defender for Endpoint on Linux.
#
# With `ensure => present` (the default) it adds Microsoft's packages.microsoft.com repository and
# signing keys for the channel (through `libredevops-packages_microsoft_com`), installs `mdatp`,
# starts it, writes the managed configuration profile you give, and onboards the device with the
# onboarding package from the Defender portal. `offboarded` offboards the device and keeps the
# agent. `absent` offboards it (when an offboarding package is given) and removes the agent.
#
# Onboarding follows Microsoft's own installer: the package goes into
# /etc/opt/microsoft/mdatp, readable by root only, while the device is not licensed, so later runs
# change nothing. What the device reports comes from the `mde_linux` fact, so a device onboarded to
# another organisation fails the catalogue before anything changes.
#
# @example Onboard with the package from Hiera eyaml, checking it is for your organisation
#   class { 'mde_linux':
#     onboarding_content      => Sensitive(lookup('mde_onboarding_package')),
#     expected_org_id         => '11111111-2222-4333-8444-555555555555',
#     check_onboarding_org_id => true,
#   }
#
# @example Install and configure without onboarding, as in a golden image
#   class { 'mde_linux':
#     onboard        => false,
#     managed_config => { 'antivirusEngine' => { 'enforcementLevel' => 'real_time' } },
#   }
#
# @param ensure
#   `present` installs, configures and onboards. `offboarded` offboards and keeps the agent.
#   `absent` offboards (when an offboarding package is given) and removes the agent.
# @param channel
#   Release channel: `prod`, `insiders-slow` or `insiders-fast`. Microsoft does not support
#   switching channel in place: remove the agent (`ensure => absent`) before changing it.
# @param package_ensure
#   `installed`, `latest`, or an exact version as the package manager lists it.
# @param manage_repository
#   Add the packages.microsoft.com repository and keys. Set `false` when the node already gets
#   `mdatp` from somewhere else, such as Red Hat Satellite or an internal mirror. To use a mirror
#   with the same layout as packages.microsoft.com, set `packages_microsoft_com::url`.
# @param remove_repository
#   With `absent`, also remove the channel's repository definition. Off by default because other
#   Microsoft agents, such as the Azure Arc agent, use the same one.
# @param onboard
#   Onboard the device. `false` installs and configures the agent only.
# @param onboarding_content
#   The onboarding package from the Defender portal (Settings, Endpoints, Onboarding, Linux
#   Server, "Your preferred Linux configuration management tool"), the content of
#   `mdatp_onboard.json`. Set this or `onboarding_source`.
# @param onboarding_source
#   Where Puppet's file server has the onboarding package, such as
#   `puppet:///modules/profile/mdatp_onboard.json`.
# @param expected_org_id
#   The organisation the device must be onboarded to. A device onboarded to another one fails the
#   catalogue, unless `force_onboarding` is true, and the checks after onboarding compare it too.
# @param check_onboarding_org_id
#   Before anything is installed, check the onboarding package is for `expected_org_id`, by
#   reading the organisation inside it. Needs `onboarding_content`.
# @param force_onboarding
#   Write the onboarding package even when the device is already licensed, for another
#   organisation too.
# @param offboarding_content
#   The offboarding package from the Defender portal, the content of `mdatp_offboard.json`, for
#   `offboarded` and `absent`. Microsoft's offboarding packages expire after 30 days.
# @param offboarding_source
#   Where Puppet's file server has the offboarding package.
# @param managed_config
#   The managed configuration profile, `mdatp_managed.json`, in Microsoft's schema. Unset (`{}`)
#   leaves the file alone, for example when Security Settings Management in the Defender portal
#   applies the policy.
# @param managed_config_mode
#   `replace` writes `managed_config` as the whole file. `merge` deep-merges it into the file
#   already on the node, keeping other settings.
# @param managed_config_list_merge
#   With `merge`, how a list in `managed_config` meets the same list in the file: `replace`,
#   `keep`, `append`, `prepend`, `append_rp` or `prepend_rp`, as Ansible's `combine` filter does.
# @param managed_config_remove
#   Dotted paths to delete from the profile afterwards, such as `antivirusEngine.exclusions`.
# @param restart_on_managed_config_change
#   Restart `mdatp` when the profile changes. Most settings apply without a restart; Microsoft
#   lists the diagnostic level and log rotation settings as the exceptions.
# @param verify
#   After onboarding, wait for the device to be licensed and healthy, and check its organisation.
# @param verify_connectivity
#   With `verify`, also run Microsoft's cloud connectivity test.
# @param health_retries
#   How many times the checks ask `mdatp health` before they fail.
# @param health_delay
#   Seconds between those tries.
# @param remove_data
#   With `absent`, also delete /etc/opt/microsoft/mdatp, /var/opt/microsoft/mdatp and
#   /var/log/microsoft/mdatp after the package is removed.
class mde_linux (
  Enum['present', 'offboarded', 'absent'] $ensure = 'present',
  Enum['prod', 'insiders-slow', 'insiders-fast'] $channel = 'prod',
  String[1] $package_ensure = 'installed',
  Boolean $manage_repository = true,
  Boolean $remove_repository = false,
  Boolean $onboard = true,
  Optional[Sensitive[String[1]]] $onboarding_content = undef,
  Optional[String[1]] $onboarding_source = undef,
  Optional[Pattern[/\A[0-9a-fA-F-]{36}\z/]] $expected_org_id = undef,
  Boolean $check_onboarding_org_id = false,
  Boolean $force_onboarding = false,
  Optional[Sensitive[String[1]]] $offboarding_content = undef,
  Optional[String[1]] $offboarding_source = undef,
  Hash[String[1], Any] $managed_config = {},
  Enum['replace', 'merge'] $managed_config_mode = 'replace',
  Enum['replace', 'keep', 'append', 'prepend', 'append_rp', 'prepend_rp'] $managed_config_list_merge = 'replace',
  Array[String[1]] $managed_config_remove = [],
  Boolean $restart_on_managed_config_change = false,
  Boolean $verify = true,
  Boolean $verify_connectivity = true,
  Integer[1] $health_retries = 18,
  Integer[1] $health_delay = 10,
  Boolean $remove_data = false,
) {
  $os = $facts['os']
  unless $os['family'] in ['RedHat', 'Debian', 'Suse'] and $os['architecture'] in ['x86_64', 'amd64', 'aarch64', 'arm64'] {
    fail("Defender for Endpoint needs a supported RHEL, Debian or SUSE family system on x86-64 or Arm64. This node is ${os['name']} ${os['release']['full']} on ${os['architecture']}.")
  }

  $onboarding_given = [$onboarding_content, $onboarding_source].filter |$value| { $value =~ NotUndef }.length
  $offboarding_given = [$offboarding_content, $offboarding_source].filter |$value| { $value =~ NotUndef }.length

  if $ensure == 'present' and $onboard {
    unless $onboarding_given == 1 {
      fail('Set exactly one of onboarding_content or onboarding_source, or set onboard to false to install the agent without onboarding it.')
    }

    # Read the organisation inside the package when the catalogue compiles, so a package for the
    # wrong tenant never reaches the node.
    if $check_onboarding_org_id {
      if $expected_org_id =~ Undef {
        fail('check_onboarding_org_id needs expected_org_id, the organisation the onboarding package must be for.')
      }
      if $onboarding_content =~ Undef {
        fail('check_onboarding_org_id reads the onboarding package in the catalogue, so it needs onboarding_content rather than onboarding_source.')
      }
      $package_org_id = mde_linux::onboarding_org_id($onboarding_content)
      unless downcase($package_org_id) == downcase($expected_org_id) {
        fail("The onboarding package is for organisation ${package_org_id}, not ${expected_org_id}. Download the package for the right tenant from the Defender portal.")
      }
    }

    # What the device reported at the start of the run.
    $licensed = $facts.dig('mde_linux', 'licensed') == true
    $current_org_id = $facts.dig('mde_linux', 'org_id')
    if $licensed and $expected_org_id =~ NotUndef and $current_org_id =~ String[1] and downcase($current_org_id) != downcase($expected_org_id) and !$force_onboarding {
      fail("This device is onboarded to organisation ${current_org_id}, not ${expected_org_id}. Offboard it first (ensure => offboarded, with that organisation's offboarding package), then apply the class again.")
    }
  }

  if $ensure == 'offboarded' and $offboarding_given != 1 {
    fail('Set exactly one of offboarding_content or offboarding_source.')
  }

  case $ensure {
    'present': {
      contain mde_linux::install
      contain mde_linux::service
      Class['mde_linux::install'] -> Class['mde_linux::service']

      # mdatp reads the profile when it starts, so it is written before the service.
      unless $managed_config.empty and $managed_config_remove.empty {
        contain mde_linux::managed_config
        Class['mde_linux::install'] -> Class['mde_linux::managed_config'] -> Class['mde_linux::service']
      }

      if $onboard {
        contain mde_linux::onboard
        Class['mde_linux::service'] -> Class['mde_linux::onboard']
      }
    }
    'offboarded': {
      contain mde_linux::offboard
    }
    default: {
      if $offboarding_given == 1 {
        contain mde_linux::offboard
        Class['mde_linux::offboard'] -> Class['mde_linux::remove']
      } elsif $facts['mde_linux'] =~ NotUndef {
        # A warning rather than a notify resource, which would report a change on every run.
        warning('No offboarding package was given, so Defender for Endpoint is removed without offboarding. The device stays in the Defender portal, and its sensor health turns inactive after seven days.')
      }
      contain mde_linux::remove
    }
  }
}
