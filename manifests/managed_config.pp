# @summary Writes the managed configuration profile, mdatp_managed.json.
#
# @api private
class mde_linux::managed_config {
  file { '/etc/opt/microsoft/mdatp/managed':
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  mde_linux_managed_config { '/etc/opt/microsoft/mdatp/managed/mdatp_managed.json':
    settings   => $mde_linux::managed_config,
    mode       => $mde_linux::managed_config_mode,
    list_merge => $mde_linux::managed_config_list_merge,
    remove     => $mde_linux::managed_config_remove,
    require    => File['/etc/opt/microsoft/mdatp/managed'],
  }

  if $mde_linux::restart_on_managed_config_change {
    Mde_linux_managed_config['/etc/opt/microsoft/mdatp/managed/mdatp_managed.json'] ~> Service['mdatp']
  }
}
