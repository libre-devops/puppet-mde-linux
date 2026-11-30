# @summary Onboards the device, then checks it is licensed, healthy and in the right organisation.
#
# Follows Microsoft's mde_installer.sh: remove any offboarding package, put mdatp_onboard.json in
# /etc/opt/microsoft/mdatp, then wait for "licensed" to turn true. The package is written only
# while the `mde_linux` fact says the device is not licensed (or with force_onboarding), so later
# runs change nothing.
#
# @api private
class mde_linux::onboard {
  $licensed = $facts.dig('mde_linux', 'licensed') == true

  file { '/etc/opt/microsoft/mdatp/mdatp_offboard.json':
    ensure => absent,
  }

  if !$licensed or $mde_linux::force_onboarding {
    file { '/etc/opt/microsoft/mdatp/mdatp_onboard.json':
      ensure    => file,
      owner     => 'root',
      group     => 'root',
      mode      => '0600',
      content   => $mde_linux::onboarding_content,
      source    => $mde_linux::onboarding_source,
      show_diff => false,
      require   => File['/etc/opt/microsoft/mdatp/mdatp_offboard.json'],
    }

    # The same checks as Microsoft's post-installation playbook, without the EICAR download, run
    # once the package is written.
    if $mde_linux::verify {
      $wait = { 'tries' => $mde_linux::health_retries, 'try_sleep' => $mde_linux::health_delay }
      exec { 'mde_linux wait until licensed':
        command     => 'mdatp health --field licensed | grep -qx true',
        path        => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
        provider    => 'shell',
        refreshonly => true,
        subscribe   => File['/etc/opt/microsoft/mdatp/mdatp_onboard.json'],
        *           => $wait,
      }
      exec { 'mde_linux wait until healthy':
        command     => 'mdatp health --field healthy | grep -qx true',
        path        => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
        provider    => 'shell',
        refreshonly => true,
        subscribe   => Exec['mde_linux wait until licensed'],
        *           => $wait,
      }
      if $mde_linux::expected_org_id =~ NotUndef {
        exec { 'mde_linux check the organisation':
          command     => "test \"$(mdatp health --field org_id | tr -d '\"' | tr 'A-F' 'a-f')\" = '${downcase($mde_linux::expected_org_id)}'",
          path        => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
          provider    => 'shell',
          refreshonly => true,
          subscribe   => Exec['mde_linux wait until healthy'],
        }
      }
      if $mde_linux::verify_connectivity {
        exec { 'mde_linux cloud connectivity test':
          command     => 'mdatp connectivity test',
          path        => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
          refreshonly => true,
          subscribe   => Exec['mde_linux wait until healthy'],
        }
      }
    }
  }
}
