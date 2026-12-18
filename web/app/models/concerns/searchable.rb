module Searchable
  extend ActiveSupport::Concern

  @searchable_models = []

  class << self
    attr_reader :searchable_models

    def register(model)
      return unless model.is_a?(Class) && model < ApplicationRecord
      return if model.name.blank? || model.base_class != model

      searchable_models << model unless searchable_models.include?(model)
    end
  end

  included do
    class_attribute :search_preload, default: [], instance_accessor: false

    Searchable.register(self)

    after_save :write_search_index!
    after_touch :write_search_index!
    after_destroy :remove_from_search_index
    after_destroy :forget_search_selections!
  end

  def reindex
    with_lock { write_search_index! }
  end

  def sync_search_index!
    write_search_index! if persisted?
  end

  def forget_search_selections!
    Search::Selection.where(searchable_type: self.class.name, searchable_id: id).delete_all
  end

  def search_project_id
    project_id
  end

  private
    def write_search_index!
      if searchable?
        Search::Record.upsert!(search_record_attributes)
      else
        remove_from_search_index
      end
    end

    def remove_from_search_index
      Search::Record.where(
        searchable_type: self.class.name,
        searchable_id: id
      ).delete_all
    end

    def search_record_attributes
      {
        project_id: search_project_id,
        searchable_type: self.class.name,
        searchable_id: id,
        search_name: search_name,
        search_body: search_record_body
      }
    end

    def search_record_body
      search_body&.truncate_bytes(Search::Record::SEARCH_CONTENT_SIZE, omission: "")
    end

    def searchable?
      true
    end

    def search_name
      respond_to?(:name) ? name : "#{self.class.name} ##{id}"
    end

    def search_body
      [ try(:name), try(:description), try(:body) ].compact.join(" ")
    end
end
