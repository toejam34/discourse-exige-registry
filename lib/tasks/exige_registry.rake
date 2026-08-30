# frozen_string_literal: true

desc "Import a CSV of build_number,side,notes into the Exige Registry as unclaimed entries"
task "exige_registry:import", [:file] => :environment do |_, args|
  file = args[:file]
  raise "Usage: rake exige_registry:import[/path/to/file.csv]" if file.blank?
  raise "File not found: #{file}" unless File.exist?(file)

  require "csv"

  created = 0
  skipped = 0

  CSV.foreach(file, headers: true) do |row|
    build_number = row["build_number"]&.strip
    side = row["side"]&.strip
    notes = row["notes"]&.strip

    next if build_number.blank?

    if ::ExigeRegistry::ExigeRegistryEntry.exists?(build_number: build_number)
      skipped += 1
      next
    end

    ::ExigeRegistry::ExigeRegistryEntry.create!(
      username: "Unclaimed",
      build_number: build_number,
      side: side.presence,
      notes: notes,
    )
    created += 1
  end

  puts "Imported #{created} entries, skipped #{skipped} existing build numbers."
end
