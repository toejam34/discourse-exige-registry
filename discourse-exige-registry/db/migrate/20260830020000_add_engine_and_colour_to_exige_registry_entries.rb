# frozen_string_literal: true

class AddEngineAndColourToExigeRegistryEntries < ActiveRecord::Migration[7.0]
  def change
    add_column :exige_registry_entries, :engine, :string
    add_column :exige_registry_entries, :colour, :string
  end
end
