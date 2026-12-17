class Activity < ApplicationRecord
  belongs_to :project
  belongs_to :creator, class_name: "User"
  belongs_to :activityable, polymorphic: true

  validates :action, presence: true

  scope :reverse_chronologically, -> { order(created_at: :desc, id: :desc) }
  scope :visible_to, ->(user) { where(project_id: Project.joined_by(user).select(:id)) }
  scope :preloaded, -> {
    preload(
      :project,
      creator: :avatar_attachment,
      activityable: [ :project, { recordable: :rich_text_body } ]
    )
  }

  def action
    super&.inquiry
  end

  def description
    Activity::Description.new(self)
  end
end
