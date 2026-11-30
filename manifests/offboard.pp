# @summary Offboards the device and waits until it is no longer licensed.
#
# Follows Microsoft's JSON method: put mdatp_offboard.json in /etc/opt/microsoft/mdatp and wait for
# "licensed" to turn false. The onboarding package is removed as well, so the device cannot
# onboard itself again by accident. Nothing happens when the `mde_linux` fact says the device is
# not licensed, so later runs change nothing.
#
# @api private
class mde_linux::offboard {
  if $facts.dig('mde_linux', 'licensed') == true {
    file { '/etc/opt/microsoft/mdatp/mdatp_onboard.json':
      ensure => absent,
    }

    file { '/etc/opt/microsoft/mdatp/mdatp_offboard.json':
      ensure    => file,
      owner     => 'root',
      group     => 'root',
      mode      => '0600',
      content   => $mde_linux::offboarding_content,
      source    => $mde_linux::offboarding_source,
      show_diff => false,
      require   => File['/etc/opt/microsoft/mdatp/mdatp_onboard.json'],
    }

    exec { 'mde_linux wait until offboarded':
      command     => 'mdatp health --field licensed | grep -qx false',
      path        => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
      provider    => 'shell',
      refreshonly => true,
      tries       => $mde_linux::health_retries,
      try_sleep   => $mde_linux::health_delay,
      subscribe   => File['/etc/opt/microsoft/mdatp/mdatp_offboard.json'],
    }
  }
}
