# frozen_string_literal: true

require_relative '../../puppet_x/mde_linux/profile'

Puppet::Type.newtype(:mde_linux_managed_config) do
  @doc = <<~DOC
    @summary Defender for Endpoint's managed configuration profile, mdatp_managed.json.

    With `mode => replace` the settings are the whole file. With `mode => merge` they are
    deep-merged into the file already on the node, so other settings are kept, and lists follow
    `list_merge`. Either way the dotted paths in `remove` are deleted afterwards. The file is
    written only when the result differs from what is there, as JSON with two-space indents.

    The `mde_linux` class declares this from its `managed_config` parameters.

    @example Real-time protection, merged into what Security Settings Management wrote
      mde_linux_managed_config { '/etc/opt/microsoft/mdatp/managed/mdatp_managed.json':
        settings => { 'antivirusEngine' => { 'enforcementLevel' => 'real_time' } },
        mode     => 'merge',
      }
  DOC

  newparam(:path, namevar: true) do
    desc 'Where the profile is.'

    validate do |value|
      raise ArgumentError, "#{value} is not an absolute path" unless Puppet::Util.absolute_path?(value)
    end
  end

  newparam(:mode) do
    desc '`replace` writes the settings as the whole file. `merge` deep-merges them into it.'
    newvalues('replace', 'merge')
    defaultto 'replace'
  end

  newparam(:list_merge) do
    desc 'With `merge`, how a list in the settings meets the same list in the file.'
    newvalues(*PuppetX::MdeLinux::Profile::LIST_MERGES)
    defaultto 'replace'
  end

  newparam(:remove, array_matching: :all) do
    desc 'Dotted paths to delete from the profile afterwards, such as `antivirusEngine.exclusions`.'
    defaultto []
  end

  newproperty(:settings) do
    desc 'The settings, in the layout of mdatp_managed.json.'

    validate do |value|
      raise ArgumentError, 'settings must be a hash, in the layout of mdatp_managed.json' unless value.is_a?(Hash)
    end

    # The profile the file should hold, built from what it holds now.
    def desired(current)
      PuppetX::MdeLinux::Profile.build(current, should, mode: resource[:mode], list_merge: resource[:list_merge], remove: Array(resource[:remove]))
    end

    def insync?(is)
      is == desired(is)
    end

    def change_to_s(_current, _should)
      "rewrote #{resource[:path]} (#{resource[:mode]})"
    end
  end
end
