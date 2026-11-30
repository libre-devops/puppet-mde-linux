# frozen_string_literal: true

module PuppetX
  module MdeLinux
    # Builds the managed configuration profile, mdatp_managed.json, the way the Ansible role
    # libre_devops.mde_linux does with Ansible's combine filter, so both write the same file.
    module Profile
      LIST_MERGES = %w[replace keep append prepend append_rp prepend_rp].freeze

      # The only tag key Microsoft supports in the profile's edr.tags.
      SUPPORTED_TAG_KEYS = ['GROUP'].freeze

      # The profile: `settings` alone with `replace`, or deep-merged into `current` with `merge`,
      # then without the dotted paths in `remove`.
      def self.build(current, settings, mode: 'replace', list_merge: 'replace', remove: [])
        profile = (mode.to_s == 'merge') ? deep_merge(current || {}, settings, list_merge.to_s) : settings
        remove.reduce(profile) { |acc, elem| without(acc, elem.split('.')) }
      end

      # Hashes merge key by key; for anything else the new value wins, except lists, which follow
      # list_merge.
      def self.deep_merge(base, other, list_merge)
        base.merge(other) do |_key, old, new|
          if old.is_a?(Hash) && new.is_a?(Hash)
            deep_merge(old, new, list_merge)
          elsif old.is_a?(Array) && new.is_a?(Array)
            merge_lists(old, new, list_merge)
          else
            new
          end
        end
      end

      def self.merge_lists(old, new, list_merge)
        case list_merge
        when 'keep' then old
        when 'append' then old + new
        when 'prepend' then new + old
        when 'append_rp' then (old - new) + new
        when 'prepend_rp' then new + (old - new)
        else new
        end
      end

      # The data without the value at the path, if there is one.
      def self.without(data, path)
        head, *rest = path
        return data unless data.is_a?(Hash) && data.key?(head)
        return data.reject { |key, _value| key == head } if rest.empty?

        data.merge(head => without(data[head], rest))
      end

      # The tag keys in edr.tags that Microsoft does not support.
      def self.unsupported_tag_keys(profile)
        tags = profile.is_a?(Hash) ? profile.dig('edr', 'tags') : nil
        Array(tags).map { |tag| tag.is_a?(Hash) ? tag['key'].to_s : '' }.reject { |key| SUPPORTED_TAG_KEYS.include?(key) }
      end
    end
  end
end
