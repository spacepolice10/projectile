class Activity < ApplicationRecord
  ACTIONS = %w[ task_created task_updated task_deleted note_created note_updated note_deleted ].freeze

  belongs_to :project
  belongs_to :creator, class_name: "User", optional: true
  belongs_to :record, optional: true

  validates :action, inclusion: { in: ACTIONS }
  validates :record_name, :creator_name, presence: true

  scope :reverse_chronologically, -> { order(id: :desc) }
  scope :visible_to, ->(user) { where(project_id: Project.joined_by(user).select(:id)) }

  def record_type
    action.split("_", 2).first
  end

  def verb
    action.split("_", 2).last
  end
end
