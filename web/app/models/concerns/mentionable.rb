module Mentionable
  extend ActiveSupport::Concern

  included do
    has_many :mentions, as: :mentionable, dependent: :destroy
    has_many :mentionees, through: :mentions

    after_save :sync_mentions
  end

  private
    def sync_mentions
      project = mentionable_project
      mentioner = mentionable_mentioner
      return unless project && mentioner

      candidate_ids = mentioned_users.map(&:id).uniq - [ mentioner.id ]
      allowed_ids = candidate_ids.any? ? project.members.where(id: candidate_ids).pluck(:id) : []
      existing_ids = mentions.pluck(:mentionee_id)

      removed_ids = existing_ids - allowed_ids
      mentions.where(mentionee_id: removed_ids).destroy_all if removed_ids.any?

      added_ids = allowed_ids - existing_ids
      added_ids.each do |mentionee_id|
        mentions.create!(
          project: project,
          mentioner: mentioner,
          mentionee_id: mentionee_id
        )
      end
    end

    def mentioned_users
      body&.body&.attachables&.grep(User) || []
    end

    def mentionable_project
      respond_to?(:project) ? project : discussable&.project
    end

    def mentionable_mentioner
      user
    end
end
