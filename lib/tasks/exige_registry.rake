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

desc "Backfill the colour field from notes text for entries that don't have one set"
task "exige_registry:backfill_colours", [] => :environment do
  updated = 0
  unmatched = 0

  ::ExigeRegistry::ExigeRegistryEntry.where(colour: [nil, ""]).find_each do |entry|
    next if entry.notes.blank?

    entry.save! # triggers the before_save colour-matching callback
    if entry.colour.present?
      updated += 1
    else
      unmatched += 1
    end
  end

  puts "Backfilled colour on #{updated} entries. #{unmatched} entries had notes but no colour match."
end
