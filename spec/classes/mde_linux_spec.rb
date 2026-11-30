# frozen_string_literal: true

require 'spec_helper'

# Microsoft's layout with made-up values, the same fixtures as the Ansible role's tests.
ONBOARDING = File.read(File.join(__dir__, '..', 'fixtures', 'files', 'mdatp_onboard.json')).freeze
OFFBOARDING = File.read(File.join(__dir__, '..', 'fixtures', 'files', 'mdatp_offboard.json')).freeze
ORG_ID = '11111111-2222-4333-8444-555555555555'

# RHEL 9's facts for a device the mde_linux fact reports onboarded.
def licensed_facts
  on_supported_os['redhat-9-x86_64'].merge(mde_linux: { 'licensed' => true, 'org_id' => ORG_ID })
end

describe 'mde_linux' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      context 'with an onboarding package' do
        let(:params) { { onboarding_content: sensitive(ONBOARDING) } }

        it { is_expected.to compile.with_all_deps }

        it "installs mdatp from Microsoft's production channel and runs it" do
          is_expected.to contain_packages_microsoft_com__repository('prod')
          is_expected.to contain_package('mdatp').with_ensure('installed').that_requires('Class[packages_microsoft_com]')
          is_expected.to contain_service('mdatp').with(ensure: 'running', enable: true)
          is_expected.to contain_class('mde_linux::service').that_requires('Class[mde_linux::install]')
        end

        it 'writes the onboarding package readable by root only, without a diff, then checks the device' do
          is_expected.to contain_file('/etc/opt/microsoft/mdatp/mdatp_onboard.json').with(
            ensure: 'file', owner: 'root', group: 'root', mode: '0600', show_diff: false, content: sensitive(ONBOARDING),
          )
          is_expected.to contain_file('/etc/opt/microsoft/mdatp/mdatp_offboard.json').with_ensure('absent')
          is_expected.to contain_exec('mde_linux wait until licensed').with(refreshonly: true, tries: 18, try_sleep: 10)
                                                                      .that_subscribes_to('File[/etc/opt/microsoft/mdatp/mdatp_onboard.json]')
          is_expected.to contain_exec('mde_linux wait until healthy').that_subscribes_to('Exec[mde_linux wait until licensed]')
          is_expected.to contain_exec('mde_linux cloud connectivity test').with_command('mdatp connectivity test')
        end

        it { is_expected.not_to contain_mde_linux_managed_config('/etc/opt/microsoft/mdatp/managed/mdatp_managed.json') }
      end

      context 'with ensure absent' do
        let(:params) { { ensure: 'absent' } }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.to contain_package('mdatp').with_ensure((os_facts[:os]['family'] == 'Debian') ? 'purged' : 'absent') }
        it { is_expected.not_to contain_class('packages_microsoft_com') }
      end
    end
  end

  context 'on RHEL 9' do
    let(:facts) { on_supported_os['redhat-9-x86_64'] }

    context 'without onboarding' do
      let(:params) { { onboard: false } }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.not_to contain_file('/etc/opt/microsoft/mdatp/mdatp_onboard.json') }
    end

    context 'with no onboarding package' do
      it { is_expected.to compile.and_raise_error(%r{Set exactly one of onboarding_content or onboarding_source}) }
    end

    context 'with both onboarding package parameters' do
      let(:params) { { onboarding_content: sensitive(ONBOARDING), onboarding_source: 'puppet:///modules/profile/mdatp_onboard.json' } }

      it { is_expected.to compile.and_raise_error(%r{Set exactly one of onboarding_content or onboarding_source}) }
    end

    context 'with the onboarding package from the file server' do
      let(:params) { { onboarding_source: 'puppet:///modules/profile/mdatp_onboard.json' } }

      it { is_expected.to contain_file('/etc/opt/microsoft/mdatp/mdatp_onboard.json').with_source('puppet:///modules/profile/mdatp_onboard.json') }
    end

    context 'checking the package is for the expected organisation' do
      let(:params) { { onboarding_content: sensitive(ONBOARDING), check_onboarding_org_id: true, expected_org_id: ORG_ID } }

      it { is_expected.to compile.with_all_deps }

      it 'checks the organisation after onboarding too' do
        is_expected.to contain_exec('mde_linux check the organisation').with_command(%r{= '11111111-2222-4333-8444-555555555555'$})
      end
    end

    context 'with a package for another organisation' do
      let(:params) { { onboarding_content: sensitive(ONBOARDING), check_onboarding_org_id: true, expected_org_id: '99999999-8888-4777-8666-555555555555' } }

      it { is_expected.to compile.and_raise_error(%r{The onboarding package is for organisation 11111111-2222-4333-8444-555555555555, not 99999999}) }
    end

    context 'checking the organisation of a package from the file server' do
      let(:params) { { onboarding_source: 'puppet:///x', check_onboarding_org_id: true, expected_org_id: ORG_ID } }

      it { is_expected.to compile.and_raise_error(%r{needs onboarding_content rather than onboarding_source}) }
    end

    context 'on a device already onboarded' do
      let(:facts) { licensed_facts }
      let(:params) { { onboarding_content: sensitive(ONBOARDING), expected_org_id: ORG_ID } }

      it 'leaves the onboarding package and the checks alone' do
        is_expected.not_to contain_file('/etc/opt/microsoft/mdatp/mdatp_onboard.json')
        is_expected.not_to contain_exec('mde_linux wait until licensed')
      end
    end

    context 'on a device onboarded to another organisation' do
      let(:facts) { licensed_facts }
      let(:params) { { onboarding_content: sensitive(ONBOARDING), expected_org_id: '99999999-8888-4777-8666-555555555555' } }

      it { is_expected.to compile.and_raise_error(%r{onboarded to organisation 11111111-2222-4333-8444-555555555555, not 99999999.*Offboard it first}) }
    end

    context 'forcing onboarding on a device onboarded to another organisation' do
      let(:facts) { licensed_facts }
      let(:params) { { onboarding_content: sensitive(ONBOARDING), expected_org_id: '99999999-8888-4777-8666-555555555555', force_onboarding: true } }

      it { is_expected.to contain_file('/etc/opt/microsoft/mdatp/mdatp_onboard.json') }
    end

    context 'without the checks' do
      let(:params) { { onboarding_content: sensitive(ONBOARDING), verify: false } }

      it { is_expected.not_to contain_exec('mde_linux wait until licensed') }
    end

    context 'with a managed configuration profile' do
      let(:params) do
        {
          onboard: false,
          managed_config: { 'antivirusEngine' => { 'enforcementLevel' => 'real_time' } },
          managed_config_mode: 'merge',
          managed_config_list_merge: 'append_rp',
          managed_config_remove: ['antivirusEngine.exclusions'],
          restart_on_managed_config_change: true,
        }
      end

      it { is_expected.to compile.with_all_deps }

      it 'writes it before the service starts, and restarts the service when it changes' do
        is_expected.to contain_mde_linux_managed_config('/etc/opt/microsoft/mdatp/managed/mdatp_managed.json').with(
          settings: { 'antivirusEngine' => { 'enforcementLevel' => 'real_time' } },
          mode: 'merge', list_merge: 'append_rp', remove: ['antivirusEngine.exclusions']
        ).that_notifies('Service[mdatp]')
        is_expected.to contain_class('mde_linux::managed_config').that_requires('Class[mde_linux::install]').that_comes_before('Class[mde_linux::service]')
      end
    end

    context 'with an insiders channel' do
      let(:params) { { onboard: false, channel: 'insiders-fast' } }

      it { is_expected.to contain_file('/etc/yum.repos.d/microsoft-insiders-fast.repo') }
      it { is_expected.not_to contain_file('/etc/yum.repos.d/microsoft-prod.repo') }
    end

    context 'offboarding an onboarded device' do
      let(:facts) { licensed_facts }
      let(:params) { { ensure: 'offboarded', offboarding_content: sensitive(OFFBOARDING) } }

      it { is_expected.to compile.with_all_deps }

      it 'swaps the onboarding package for the offboarding one, then waits' do
        is_expected.to contain_file('/etc/opt/microsoft/mdatp/mdatp_onboard.json').with_ensure('absent')
        is_expected.to contain_file('/etc/opt/microsoft/mdatp/mdatp_offboard.json').with(mode: '0600', show_diff: false, content: sensitive(OFFBOARDING))
        is_expected.to contain_exec('mde_linux wait until offboarded').that_subscribes_to('File[/etc/opt/microsoft/mdatp/mdatp_offboard.json]')
        is_expected.not_to contain_package('mdatp')
      end
    end

    context 'offboarding a device that is not onboarded' do
      let(:params) { { ensure: 'offboarded', offboarding_content: sensitive(OFFBOARDING) } }

      it { is_expected.not_to contain_file('/etc/opt/microsoft/mdatp/mdatp_offboard.json') }
    end

    context 'offboarding without a package' do
      let(:params) { { ensure: 'offboarded' } }

      it { is_expected.to compile.and_raise_error(%r{Set exactly one of offboarding_content or offboarding_source}) }
    end

    context 'removing an onboarded device, offboarding it first, with its data and the repository' do
      let(:facts) { licensed_facts }
      let(:params) { { ensure: 'absent', offboarding_content: sensitive(OFFBOARDING), remove_data: true, remove_repository: true } }

      it { is_expected.to contain_class('mde_linux::remove').that_requires('Class[mde_linux::offboard]') }
      it { is_expected.to contain_file('/var/opt/microsoft/mdatp').with(ensure: 'absent', force: true).that_requires('Package[mdatp]') }
      it { is_expected.to contain_file('/etc/yum.repos.d/microsoft-prod.repo').with_ensure('absent') }
    end
  end

  context 'on an unsupported architecture' do
    let(:facts) { on_supported_os['redhat-9-x86_64'].merge(os: on_supported_os['redhat-9-x86_64'][:os].merge('architecture' => 'ppc64le')) }
    let(:params) { { onboard: false } }

    it { is_expected.to compile.and_raise_error(%r{on x86-64 or Arm64}) }
  end
end
