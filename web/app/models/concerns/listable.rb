module Listable
  extend ActiveSupport::Concern

  included do
    belongs_to :list, optional: true
    validate :list_matches_item, if: :list_id?
  end

  private
    def list_matches_item
      unless list && list.project_id == record&.project_id && list.content_type == model_name.singular
        errors.add(:list_id, "must be a #{model_name.human.downcase} list in this project")
      end
    end
end
