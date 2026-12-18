class Record < ApplicationRecord
  include Activityable
  include Discussable
  include Favoritable
  include Record::Searchable

  belongs_to :project
  belongs_to :user
  belongs_to :list, optional: true

  delegated_type :recordable, types: %w[ Task Note Post ], dependent: :destroy, inverse_of: :record

  validates_associated :recordable, if: -> { task? || note? }
  validate :list_matches_record, if: :list_id?

  after_create_commit :broadcast_record_creation

  private
    def activityable_prefix
      recordable_name
    end

    def list_matches_record
      unless list && list.project_id == project_id && list.content_type == recordable_name
        errors.add(:list_id, "must be a #{recordable_name} list in this project")
      end
    end

    def broadcast_record_creation
      if task? || note?
        broadcast_refresh_later_to project, recordable_type.underscore.pluralize
      end
    end
end
