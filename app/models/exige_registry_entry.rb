# frozen_string_literal: true

module ::ExigeRegistry
  class ExigeRegistryEntry < ::ActiveRecord::Base
    self.table_name = "exige_registry_entries"

    belongs_to :user, class_name: "::User", optional: true

    validates :username, presence: true
    validates :side, inclusion: { in: %w[LHD RHD] }, allow_blank: true
    # Only checked when the value changes, so an entry keeps an option that an
    # admin has since removed from the list and can still be edited.
    validates :engine,
              inclusion: {
                in: ->(_) { engine_options },
              },
              allow_blank: true,
              if: :engine_changed?
    validates :colour,
              inclusion: {
                in: ->(_) { colour_options },
              },
              allow_blank: true,
              if: :colour_changed?

    before_save :sync_username_from_user
    before_save :backfill_colour_from_notes, if: -> { colour.blank? && notes.present? }

    # Ignores case, surrounding spaces and leading zeros, so "79" finds "079".
    def self.with_build_number(build_number)
      normalized = build_number.to_s.strip.downcase.sub(/\A0+/, "")
      return none if normalized.blank?

      where("LTRIM(LOWER(TRIM(build_number)), '0') = ?", normalized)
    end

    def self.engine_options
      SiteSetting.exige_registry_engine_options.split("|")
    end

    def self.colour_options
      SiteSetting.exige_registry_colour_options.split("|")
    end

    # Applies the details a member gave without losing the ones already listed.
    def fill_in(attributes)
      details = attributes.to_h.symbolize_keys.compact_blank
      new_notes = details[:notes]
      if new_notes && notes.present? && new_notes.exclude?(notes)
        details[:notes] = "#{new_notes}\n#{notes}"
      end
      assign_attributes(details)
    end

    def sync_username_from_user
      self.username = user.username if user.present?
    end

    def backfill_colour_from_notes
      matches = self.class.colour_options.select { |c| notes.match?(/#{Regexp.escape(c)}/i) }
      # Skip a name that is part of a longer match ("Black" in "Midnight Black").
      match =
        matches.find do |c|
          matches.none? { |other| other != c && other.downcase.include?(c.downcase) }
        end
      self.colour = match if match
    end
  end
end

ExigeRegistryEntry = ::ExigeRegistry::ExigeRegistryEntry unless defined?(ExigeRegistryEntry)
