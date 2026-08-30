# frozen_string_literal: true

class CreateExigeRegistryEntries < ActiveRecord::Migration[7.0]
  def change
    create_table :exige_registry_entries do |t|
      t.integer :user_id, index: true
      t.string :username, null: false, default: ""
      t.string :build_number
      t.string :side, limit: 3 # "LHD" or "RHD"
      t.text :notes
      t.timestamps
    end

    add_index :exige_registry_entries, :username
    add_index :exige_registry_entries, :build_number
  end
end
