# frozen_string_literal: true

module Jobs
  class ExigeInstagramImport < ::Jobs::Scheduled
    every 30.minutes
    cluster_concurrency 1

    def execute(_args)
      ::ExigeRegistry::Instagram::Importer.new.run
    end
  end
end
