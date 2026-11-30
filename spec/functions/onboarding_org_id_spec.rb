# frozen_string_literal: true

require 'spec_helper'

describe 'mde_linux::onboarding_org_id' do
  let(:package) { File.read(File.join(__dir__, '..', 'fixtures', 'files', 'mdatp_onboard.json')) }

  it { is_expected.to run.with_params(package).and_return('11111111-2222-4333-8444-555555555555') }
  it { is_expected.to run.with_params(sensitive(package)).and_return('11111111-2222-4333-8444-555555555555') }
  it { is_expected.to run.with_params('{"something":"else"}').and_raise_error(%r{No organisation ID could be read}) }
  it { is_expected.to run.with_params('not json').and_raise_error(%r{No organisation ID could be read}) }
end
