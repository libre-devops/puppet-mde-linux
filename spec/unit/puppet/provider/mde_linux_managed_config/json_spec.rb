# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

describe Puppet::Type.type(:mde_linux_managed_config).provider(:json) do
  let(:dir) { Dir.mktmpdir }
  let(:path) { File.join(dir, 'mdatp_managed.json') }

  after { FileUtils.rm_rf(dir) }

  def resource_for(**params)
    Puppet::Type.type(:mde_linux_managed_config).new({ path: path, settings: { 'cloudService' => { 'enabled' => true } } }.merge(params))
  end

  def sync(resource)
    property = resource.property(:settings)
    current = resource.provider.settings
    property.sync unless property.insync?(current)
  end

  it 'reads nothing when there is no file' do
    expect(resource_for.provider.settings).to eq({})
  end

  it 'writes the profile as JSON readable by everyone' do
    sync(resource_for)
    expect(JSON.parse(File.read(path))).to eq('cloudService' => { 'enabled' => true })
    expect(File.stat(path).mode & 0o777).to eq(0o644)
    expect(File.read(path)).to end_with("}\n")
  end

  it 'is in sync once written, so a second run changes nothing' do
    sync(resource_for)
    resource = resource_for
    expect(resource.property(:settings)).to be_insync(resource.provider.settings)
  end

  it 'merges into the file, keeping other settings' do
    File.write(path, JSON.generate('antivirusEngine' => { 'enforcementLevel' => 'passive' }, 'cloudService' => { 'enabled' => false }))
    sync(resource_for(mode: 'merge'))
    expect(JSON.parse(File.read(path))).to eq('antivirusEngine' => { 'enforcementLevel' => 'passive' }, 'cloudService' => { 'enabled' => true })
  end

  it 'refuses to merge into a file that is not a JSON object' do
    File.write(path, '[1, 2]')
    expect { resource_for(mode: 'merge').provider.settings }.to raise_error(Puppet::Error, %r{does not hold a JSON object})
  end

  it 'refuses a tag key Microsoft does not support' do
    resource = resource_for(settings: { 'edr' => { 'tags' => [{ 'key' => 'Owner', 'value' => 'x' }] } })
    expect { sync(resource) }.to raise_error(Puppet::Error, %r{edr\.tags .* has the key Owner\. Microsoft supports only GROUP})
    expect(File).not_to exist(path)
  end
end
