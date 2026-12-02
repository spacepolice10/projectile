class Activity < ApplicationRecord
  ACTIONS = %w[
    task_created task_updated task_completed task_reopened task_deleted
    note_created note_updated note_deleted
  ].freeze

  belongs_to :project
  belongs_to :creator, class_name: "User", optional: true
  belongs_to :activityable, polymorphic: true, optional: true

  validates :action, inclusion: { in: ACTIONS }
  validates :activityable_name, :creator_name, presence: true

  scope :reverse_chronologically, -> { order(id: :desc) }
  scope :visible_to, ->(user) { where(project_id: Project.joined_by(user).select(:id)) }

  def description
    Activity::Description.new(self)
  end
end
