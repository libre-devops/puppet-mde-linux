# frozen_string_literal: true

require 'spec_helper'
require 'puppet_x/mde_linux/profile'

describe PuppetX::MdeLinux::Profile do
  let(:current) do
    {
      'antivirusEngine' => { 'enforcementLevel' => 'passive', 'exclusions' => [{ 'path' => '/a' }], 'scanAfterDefinitionUpdate' => true },
      'cloudService' => { 'enabled' => true },
      'edr' => { 'tags' => [{ 'key' => 'GROUP', 'value' => 'old' }] },
    }
  end

  it 'replaces the whole profile by default' do
    expect(described_class.build(current, { 'cloudService' => { 'enabled' => false } })).to eq('cloudService' => { 'enabled' => false })
  end

  it 'deep-merges, keeping the settings the new ones do not mention' do
    profile = described_class.build(current, { 'antivirusEngine' => { 'enforcementLevel' => 'real_time' } }, mode: 'merge')
    expect(profile['antivirusEngine']).to eq('enforcementLevel' => 'real_time', 'exclusions' => [{ 'path' => '/a' }], 'scanAfterDefinitionUpdate' => true)
    expect(profile['cloudService']).to eq('enabled' => true)
  end

  {
    'replace' => %w[b c],
    'keep' => %w[a b],
    'append' => %w[a b b c],
    'prepend' => %w[b c a b],
    'append_rp' => %w[a b c],
    'prepend_rp' => %w[b c a],
  }.each do |list_merge, expected|
    it "merges lists with #{list_merge} as Ansible's combine filter does" do
      profile = described_class.build({ 'x' => %w[a b] }, { 'x' => %w[b c] }, mode: 'merge', list_merge: list_merge)
      expect(profile['x']).to eq(expected)
    end
  end

  it 'deletes dotted paths afterwards, and ignores paths that are not there' do
    profile = described_class.build(current, {}, mode: 'merge', remove: ['antivirusEngine.exclusions', 'no.such.path', 'edr'])
    expect(profile).to eq('antivirusEngine' => { 'enforcementLevel' => 'passive', 'scanAfterDefinitionUpdate' => true }, 'cloudService' => { 'enabled' => true })
  end

  it 'merges into nothing when there is no file yet' do
    expect(described_class.build(nil, { 'a' => 1 }, mode: 'merge')).to eq('a' => 1)
  end

  it 'finds tag keys Microsoft does not support' do
    expect(described_class.unsupported_tag_keys('edr' => { 'tags' => [{ 'key' => 'GROUP' }, { 'key' => 'Owner' }] })).to eq(['Owner'])
    expect(described_class.unsupported_tag_keys(current)).to be_empty
  end
end
