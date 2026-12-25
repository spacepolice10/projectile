class Mention < ApplicationRecord
  belongs_to :project
  belongs_to :mentionable, polymorphic: true
  belongs_to :mentioner, class_name: "User"
  belongs_to :mentionee, class_name: "User"

  validates :mentionee_id, uniqueness: { scope: %i[ mentionable_type mentionable_id ] }

  scope :for_user, ->(user) {
    where(mentionee: user, project_id: Project.joined_by(user).select(:id))
  }
  scope :reverse_chronologically, -> { order(created_at: :desc, id: :desc) }
  scope :preloaded, -> {
    preload(
      :project,
      mentioner: [ :avatar_attachment, :identity ],
      mentionee: [ :avatar_attachment, :identity ],
      mentionable: [ :rich_text_body, { discussable: [ :project, { recordable: :rich_text_body } ] } ]
    )
  }
end
