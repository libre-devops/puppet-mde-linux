# frozen_string_literal: true

# What Defender for Endpoint reports, from `mdatp health`: whether the device is licensed
# (onboarded) and healthy, its organisation, version and release ring. Unset when mdatp is not
# installed or cannot answer.
Facter.add(:mde_linux) do
  confine kernel: 'Linux'
  confine { File.executable?('/opt/microsoft/mdatp/sbin/wdavdaemonclient') || File.executable?('/usr/bin/mdatp') }

  setcode do
    output = Facter::Core::Execution.execute('mdatp health', on_fail: nil, timeout: 60)
    next nil if output.to_s.empty?

    # Each line is "name : value", strings in double quotes.
    health = output.to_s.lines.each_with_object({}) do |line, fields|
      name, value = line.split(%r{\s+:\s+}, 2)
      next if value.nil?

      fields[name.strip] = value.strip.delete_prefix('"').delete_suffix('"')
    end
    next nil unless health.key?('licensed')

    boolean = ->(value) { (value.nil? || value.empty?) ? nil : (value == 'true') }
    {
      'licensed' => boolean.call(health['licensed']),
      'healthy' => boolean.call(health['healthy']),
      'org_id' => health['org_id'],
      'app_version' => health['app_version'],
      'release_ring' => health['release_ring'],
      'real_time_protection_enabled' => boolean.call(health['real_time_protection_enabled']),
      'health_issues' => health['health_issues'],
      'edr_machine_id' => health['edr_machine_id'],
    }.reject { |_name, value| value.nil? || value.to_s.empty? || value == '[]' }
  end
end
