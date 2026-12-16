# frozen_string_literal: true

module ::ExigeRegistry
  class ExigeRegistryEntry < ::ActiveRecord::Base
    self.table_name = "exige_registry_entries"

    ENGINE_OPTIONS = ["VHPD 170", "VHPD 190", "Honda NA", "Honda SC", "Duratec", "Other"].freeze
    COLOUR_OPTIONS = [
      "Chrome Orange",
      "Deep Purple",
      "Titanium",
      "Ruby Red",
      "New Aluminium",
      "Lotus Racing Green",
      "Azure Blue",
      "Laser Blue",
      "Nautilus Blue",
      "Mustard Yellow",
      "Black",
      "Monaco White",
      "Calypso Red",
    ].freeze

    belongs_to :user, class_name: "::User", optional: true

    validates :username, presence: true
    validates :side, inclusion: { in: %w[LHD RHD] }, allow_blank: true
    validates :engine, inclusion: { in: ENGINE_OPTIONS }, allow_blank: true
    validates :colour, inclusion: { in: COLOUR_OPTIONS }, allow_blank: true

    before_save :sync_username_from_user
    before_save :backfill_colour_from_notes, if: -> { colour.blank? && notes.present? }

    def sync_username_from_user
      self.username = user.username if user.present?
    end

    def backfill_colour_from_notes
      match = COLOUR_OPTIONS.find { |c| notes.match?(/#{Regexp.escape(c)}/i) }
      self.colour = match if match
    end
  end
end

ExigeRegistryEntry = ::ExigeRegistry::ExigeRegistryEntry unless defined?(ExigeRegistryEntry)
