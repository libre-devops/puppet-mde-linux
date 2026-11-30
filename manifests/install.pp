# @summary Installs Defender for Endpoint from the channel's repository.
#
# @api private
class mde_linux::install {
  if $mde_linux::manage_repository {
    include packages_microsoft_com
    realize(Packages_microsoft_com::Repository[$mde_linux::channel])
    Class['packages_microsoft_com'] -> Package['mdatp']
  }

  # Puppet reads the RPM or dpkg database first, so with mdatp already installed at the version
  # asked for, the package manager is never called, and a node whose repositories are out of
  # reach still applies cleanly.
  package { 'mdatp':
    ensure => $mde_linux::package_ensure,
  }
}
