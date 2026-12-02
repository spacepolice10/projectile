class Record < ApplicationRecord
  include Discussable
  include Favoritable
  include Activityable

  belongs_to :project
  belongs_to :user

  delegated_type :recordable, types: %w[ Task Note Post ], dependent: :destroy

  after_create :capture_creation
  before_destroy :capture_deletion, prepend: true

  private
    def should_capture_activity?
      task? || note?
    end

    def activityable_prefix
      recordable_name
    end

    def activity_name
      recordable.body.to_plain_text.lines.map(&:strip).find(&:present?)&.truncate(160) ||
        "Untitled #{recordable_name}"
    end

    def capture_creation
      capture_activity :created, creator: Current.user || user
    end

    def capture_deletion
      capture_activity :deleted unless destroyed_by_association
    end
end
