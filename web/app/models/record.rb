class Record < ApplicationRecord
  include Activityable
  include Discussable
  include Favoritable
  include Record::Searchable

  belongs_to :project
  belongs_to :user
  belongs_to :list, optional: true

  delegated_type :recordable, types: %w[ Task Note Post ], dependent: :destroy, inverse_of: :record

  scope :open_tasks, -> { tasks.joins("INNER JOIN tasks ON tasks.id = records.recordable_id").where(tasks: { completed: false }) }
  scope :completed_tasks, -> { tasks.joins("INNER JOIN tasks ON tasks.id = records.recordable_id").where(tasks: { completed: true }) }
  scope :unlisted, -> { where(list_id: nil) }

  validates_associated :recordable, if: -> { task? || note? }
  validate :list_matches_record, if: :list_id?

  after_create_commit :broadcast_record_creation

  private
    def activityable_prefix
      recordable_name
    end

    def list_matches_record
      unless task? && list && list.project_id == project_id
        errors.add(:list_id, "must be a task list in this project")
      end
    end

    def broadcast_record_creation
      if task? || note?
        broadcast_refresh_later_to project, recordable_type.underscore.pluralize
      end
    end
end
