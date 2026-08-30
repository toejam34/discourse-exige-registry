# frozen_string_literal: true

module ::ExigeRegistry
  class ExigeRegistryEntry < ::ActiveRecord::Base
    self.table_name = "exige_registry_entries"

    belongs_to :user, class_name: "::User", optional: true

    validates :username, presence: true
    validates :side, inclusion: { in: %w[LHD RHD] }, allow_blank: true

    before_save :sync_username_from_user

    def sync_username_from_user
      self.username = user.username if user.present?
    end
  end
end

ExigeRegistryEntry = ::ExigeRegistry::ExigeRegistryEntry unless defined?(ExigeRegistryEntry)
