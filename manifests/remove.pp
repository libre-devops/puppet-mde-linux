# @summary Removes Defender for Endpoint.
#
# Microsoft's manual uninstall: apt purge on Debian and Ubuntu, a package removal elsewhere, which
# Puppet does with rpm alone, so no repository needs to be reachable.
#
# @api private
class mde_linux::remove {
  $package_ensure = $facts['os']['family'] ? {
    'Debian' => purged,
    default  => absent,
  }
  package { 'mdatp':
    ensure => $package_ensure,
  }

  if $mde_linux::remove_data {
    file { ['/etc/opt/microsoft/mdatp', '/var/opt/microsoft/mdatp', '/var/log/microsoft/mdatp']:
      ensure  => absent,
      recurse => true,
      force   => true,
      require => Package['mdatp'],
    }
  }

  if $mde_linux::manage_repository and $mde_linux::remove_repository {
    include packages_microsoft_com
    Packages_microsoft_com::Repository <| title == $mde_linux::channel |> { ensure => absent }
  }
}
