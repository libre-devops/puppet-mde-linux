# frozen_string_literal: true

require 'spec_helper'

describe Puppet::Type.type(:mde_linux_managed_config) do
  it 'replaces by default, with lists replaced and nothing removed' do
    resource = described_class.new(path: '/etc/opt/microsoft/mdatp/managed/mdatp_managed.json', settings: {})
    expect([resource[:mode], resource[:list_merge], resource[:remove]]).to eq([:replace, :replace, []])
  end

  it 'needs an absolute path' do
    expect { described_class.new(path: 'mdatp_managed.json', settings: {}) }.to raise_error(Puppet::Error, %r{not an absolute path})
  end

  it 'needs the settings as a hash' do
    expect { described_class.new(path: '/x.json', settings: 'real_time') }.to raise_error(Puppet::Error, %r{must be a hash})
  end

  it 'refuses a list merge the Ansible role does not have' do
    expect { described_class.new(path: '/x.json', settings: {}, list_merge: 'union') }.to raise_error(Puppet::Error, %r{Invalid value})
  end
end
