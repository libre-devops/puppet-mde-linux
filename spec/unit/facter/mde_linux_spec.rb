# frozen_string_literal: true

require 'spec_helper'

describe 'mde_linux fact' do
  before do
    Facter.clear
    allow(Facter.fact(:kernel)).to receive(:value).and_return('Linux')
    allow(File).to receive(:executable?).and_call_original
    allow(File).to receive(:executable?).with('/opt/microsoft/mdatp/sbin/wdavdaemonclient').and_return(true)
  end

  after { Facter.clear }

  def health(text)
    allow(Facter::Core::Execution).to receive(:execute).with('mdatp health', on_fail: nil, timeout: 60).and_return(text)
  end

  it 'reports an onboarded, healthy device' do
    health(<<~HEALTH)
      healthy                                     : true
      health_issues                               : []
      licensed                                    : true
      org_id                                      : "11111111-2222-4333-8444-555555555555"
      app_version                                 : "101.25092.0003"
      release_ring                                : "Production"
      real_time_protection_enabled                : true
      edr_machine_id                              : "abc123"
    HEALTH
    expect(Facter.value(:mde_linux)).to eq(
      'licensed' => true, 'healthy' => true, 'org_id' => '11111111-2222-4333-8444-555555555555', 'app_version' => '101.25092.0003',
      'release_ring' => 'Production', 'real_time_protection_enabled' => true, 'edr_machine_id' => 'abc123'
    )
  end

  it 'reports a device that is not onboarded, with its health issues' do
    health(%(healthy : false\nhealth_issues : ["no license found"]\nlicensed : false\norg_id : ""\napp_version : "101.25092.0003"\n))
    expect(Facter.value(:mde_linux)).to eq('licensed' => false, 'healthy' => false, 'health_issues' => '["no license found"]', 'app_version' => '101.25092.0003')
  end

  it 'is unset when mdatp cannot answer' do
    health('')
    expect(Facter.value(:mde_linux)).to be_nil
  end
end
