class Record < ApplicationRecord
  include Discussable
  include Favoritable

  belongs_to :project
  belongs_to :user

  delegated_type :recordable, types: %w[ Task Note Post ], dependent: :destroy, inverse_of: :record

  validates_associated :recordable, if: -> { task? || note? }

  after_create_commit :broadcast_record_creation

  private
    def broadcast_record_creation
      if task? || note?
        broadcast_refresh_later_to project, recordable_type.underscore.pluralize
      end
    end
end
