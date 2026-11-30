# @summary Keeps the mdatp service running and enabled at boot.
#
# @api private
class mde_linux::service {
  service { 'mdatp':
    ensure => running,
    enable => true,
  }
}
