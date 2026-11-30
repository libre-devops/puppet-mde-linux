# frozen_string_literal: true

require 'json'

# @summary The organisation an onboarding package is for.
#
# Microsoft's mdatp_onboard.json nests JSON in strings: onboardingInfo holds a JSON document whose
# body holds another, and that one has the orgId.
Puppet::Functions.create_function(:'mde_linux::onboarding_org_id') do
  # @param package The content of mdatp_onboard.json.
  # @return [String] The organisation ID inside it.
  dispatch :org_id do
    param 'Variant[String[1], Sensitive[String[1]]]', :package
    return_type 'String[1]'
  end

  def org_id(package)
    text = package.respond_to?(:unwrap) ? package.unwrap : package
    info = JSON.parse(JSON.parse(text).fetch('onboardingInfo'))
    org_id = JSON.parse(info.fetch('body')).fetch('orgId')
    raise ArgumentError, 'orgId is empty' if org_id.to_s.empty?

    org_id
  rescue JSON::ParserError, KeyError, TypeError, ArgumentError
    raise Puppet::ParseError, 'No organisation ID could be read from the onboarding package, so it is not in the layout of ' \
                              "Microsoft's mdatp_onboard.json (onboardingInfo, then body, then orgId). Download it again from the Defender portal."
  end
end
