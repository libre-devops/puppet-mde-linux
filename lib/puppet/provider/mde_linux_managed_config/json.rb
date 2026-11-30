# frozen_string_literal: true

require 'json'
require_relative '../../../puppet_x/mde_linux/profile'

Puppet::Type.type(:mde_linux_managed_config).provide(:json) do
  desc 'Reads and writes mdatp_managed.json as JSON, readable by everyone and writable by root, as Microsoft installs it.'

  confine kernel: 'Linux'
  defaultfor kernel: 'Linux'

  # What the file holds, or nothing when it does not exist yet.
  def settings
    return {} unless File.exist?(resource[:path])

    data = JSON.parse(File.read(resource[:path]))
    raise Puppet::Error, "#{resource[:path]} does not hold a JSON object, so it cannot be merged. Fix the file, or use mode replace." if !data.is_a?(Hash) && resource[:mode].to_s == 'merge'

    data.is_a?(Hash) ? data : {}
  rescue JSON::ParserError
    raise Puppet::Error, "#{resource[:path]} is not valid JSON, so it cannot be merged. Fix the file, or use mode replace." if resource[:mode].to_s == 'merge'

    {}
  end

  def settings=(_should)
    profile = resource.property(:settings).desired(settings)
    unsupported = PuppetX::MdeLinux::Profile.unsupported_tag_keys(profile)
    raise Puppet::Error, "edr.tags in mdatp_managed.json has the key #{unsupported.join(', ')}. Microsoft supports only #{PuppetX::MdeLinux::Profile::SUPPORTED_TAG_KEYS.join(', ')}." unless unsupported.empty?

    Puppet::Util.replace_file(resource[:path], 0o644) { |file| file.write("#{JSON.pretty_generate(profile)}\n") }
  end
end
