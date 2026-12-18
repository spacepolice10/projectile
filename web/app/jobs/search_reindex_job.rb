class SearchReindexJob < ApplicationJob
  def self.searchable_models
    Rails.application.eager_load! if Searchable.searchable_models.empty?
    Searchable.searchable_models
  end

  def perform
    self.class.searchable_models.each do |model|
      model.find_each(&:reindex)
    end
  end
end
