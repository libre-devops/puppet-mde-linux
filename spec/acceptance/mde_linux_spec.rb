# frozen_string_literal: true

require 'spec_helper_acceptance'

# RSpec runs a group's own examples before its nested groups, and 'an idempotent resource' is a
# nested group, so every check after it is in a describe block of its own, to run after the
# manifest is applied.
#
# The containers cannot be onboarded for real: the onboarding package is the Ansible role's test
# fixture, Microsoft's layout with a made-up organisation, so the checks after onboarding are off.
# Onboarding, health and offboarding are for a test device in a test tenant.
describe 'mde_linux' do
  before(:all) do
    scp_to(default, File.join(__dir__, '..', 'fixtures', 'files', 'mdatp_onboard.json'), '/root/mdatp_onboard.json')
  end

  # A fact from this module, which `puppet facts` loads from the module path.
  def module_fact(name)
    JSON.parse(shell("puppet facts show #{name} --render-as json").stdout)[name]
  end

  def managed_profile
    JSON.parse(shell('cat /etc/opt/microsoft/mdatp/managed/mdatp_managed.json').stdout)
  end

  context 'installed, configured and given an onboarding package' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          class { 'mde_linux':
            onboarding_source => '/root/mdatp_onboard.json',
            verify            => false,
            managed_config    => {
              'antivirusEngine' => { 'enforcementLevel' => 'real_time', 'exclusions' => [{ '$type' => 'excludedPath', 'path' => '/var/lib/a' }] },
              'cloudService'    => { 'enabled' => true, 'automaticDefinitionUpdateEnabled' => true },
              'edr'             => { 'tags' => [{ 'key' => 'GROUP', 'value' => 'acceptance' }] },
            },
          }
        PUPPET
      end
    end

    describe package('mdatp') do
      it { is_expected.to be_installed }
    end

    describe service('mdatp') do
      it { is_expected.to be_enabled }
    end

    describe file('/etc/opt/microsoft/mdatp/mdatp_onboard.json') do
      it { is_expected.to be_file }
      it { is_expected.to be_mode 600 }
      it { is_expected.to be_owned_by 'root' }
      its(:content) { is_expected.to include('onboardingInfo') }
    end

    describe 'the managed configuration profile' do
      it 'is as given' do
        expect(managed_profile.dig('antivirusEngine', 'enforcementLevel')).to eq('real_time')
        expect(managed_profile.dig('edr', 'tags')).to eq([{ 'key' => 'GROUP', 'value' => 'acceptance' }])
      end
    end

    describe 'the mde_linux fact' do
      it 'reports the agent, not onboarded' do
        expect(module_fact('mde_linux')).to include('licensed' => false, 'app_version' => match(%r{\A\d+\.}))
      end
    end
  end

  context 'with settings merged into the profile' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          class { 'mde_linux':
            onboard                   => false,
            managed_config            => {
              'antivirusEngine' => { 'exclusions' => [{ '$type' => 'excludedPath', 'path' => '/var/lib/b' }] },
              'edr'             => { 'tags' => [{ 'key' => 'GROUP', 'value' => 'merged' }] },
            },
            managed_config_mode       => 'merge',
            managed_config_list_merge => 'append_rp',
            managed_config_remove     => ['cloudService.automaticDefinitionUpdateEnabled'],
          }
        PUPPET
      end
    end

    describe 'the managed configuration profile' do
      it 'kept, changed, added and deleted the right settings' do
        profile = managed_profile
        expect(profile.dig('antivirusEngine', 'enforcementLevel')).to eq('real_time')
        expect(profile.dig('antivirusEngine', 'exclusions').map { |exclusion| exclusion['path'] }).to eq(['/var/lib/a', '/var/lib/b'])
        expect(profile.dig('edr', 'tags')).to eq([{ 'key' => 'GROUP', 'value' => 'acceptance' }, { 'key' => 'GROUP', 'value' => 'merged' }])
        expect(profile['cloudService']).to eq('enabled' => true)
      end
    end
  end

  context 'removed, with its data' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) { "class { 'mde_linux': ensure => absent, remove_data => true }" }
    end

    describe package('mdatp') do
      it { is_expected.not_to be_installed }
    end

    describe file('/etc/opt/microsoft/mdatp') do
      it { is_expected.not_to exist }
    end
  end
end
