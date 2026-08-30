# frozen_string_literal: true

module ::ExigeRegistry
  class ExigeRegistryEntrySerializer < ::ApplicationSerializer
    attributes :id,
               :user_id,
               :username,
               :avatar_url,
               :build_number,
               :side,
               :engine,
               :colour,
               :notes,
               :created_at,
               :updated_at,
               :can_edit,
               :claimable

    def avatar_url
      template = object.user&.avatar_template
      return nil if template.blank?

      template.sub("{size}", "45")
    end

    def can_edit
      return false unless scope&.user

      scope.user.admin? || (object.user_id.present? && object.user_id == scope.user.id)
    end

    def claimable
      scope&.user.present? && object.user_id.nil?
    end
  end
end

ExigeRegistryEntrySerializer = ::ExigeRegistry::ExigeRegistryEntrySerializer unless defined?(ExigeRegistryEntrySerializer)
