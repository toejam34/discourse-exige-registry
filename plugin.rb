# frozen_string_literal: true

# name: discourse-exige-registry
# about: A simple build-number registry (build #, LHD/RHD, notes, owner) for exiges.com
# version: 0.1.0
# authors: Andy
# url: https://github.com/toejam34/discourse-exige-registry

enabled_site_setting :exige_registry_enabled

register_asset "stylesheets/exige-registry.scss"

module ::ExigeRegistry
  PLUGIN_NAME = "discourse-exige-registry"
end

Discourse::Application.routes.append do
  get "/registry" => "exige_registry/entries#index"
  post "/registry" => "exige_registry/entries#create"
  put "/registry/:id" => "exige_registry/entries#update"
  delete "/registry/:id" => "exige_registry/entries#destroy"
  post "/registry/:id/claim" => "exige_registry/entries#claim"
  put "/registry/:id/reassign" => "exige_registry/entries#reassign"
  post "/registry/:id/release" => "exige_registry/entries#release"
end

after_initialize do
  ::ActionController::Base.prepend_view_path File.expand_path("../app/views", __FILE__)

  require_relative "app/models/exige_registry_entry"
  require_relative "app/serializers/exige_registry_entry_serializer"
  require_relative "app/controllers/exige_registry/entries_controller"
end
