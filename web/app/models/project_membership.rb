class ProjectMembership < ApplicationRecord
  belongs_to :project
  belongs_to :user

  enum :role, { viewer: 0, follower: 1, contributor: 2, creator: 3 }, default: :follower, validate: true

  validates :user_id, uniqueness: { scope: :project_id }
  validate :personal_project_membership
  validate :creator_role_matches_author
  validate :preserve_creator_membership, on: :update

  before_destroy :protect_creator_membership

  private
    def personal_project_membership
      if project&.default? && user_id != project.user_id
        errors.add(:base, "Personal projects cannot have collaborators")
      end
    end

    def creator_role_matches_author
      return unless project && user_id
      return if creator? == (project.user_id == user_id)

      errors.add(:role, "must match the project creator")
    end

    def preserve_creator_membership
      if role_in_database == "creator" && (will_save_change_to_role? || will_save_change_to_user_id? || will_save_change_to_project_id?)
        errors.add(:role, "cannot change the creator membership")
      end
    end

    def protect_creator_membership
      if creator? && destroyed_by_association&.active_record != Project
        errors.add(:base, "Cannot remove the project creator")
        throw :abort
      end
    end
end
