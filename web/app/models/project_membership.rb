class ProjectMembership < ApplicationRecord
  ASSIGNABLE_ROLE_LIST = %w[ viewer follower contributor ].freeze

  belongs_to :project
  belongs_to :user

  enum :role, { viewer: 0, follower: 1, contributor: 2, creator: 3 }, default: :follower, validate: true

  scope :unowned, -> { where.not(role: :creator) }

  validates :user_id, uniqueness: { scope: :project_id }
  validate :personal_project_membership
  validate :creator_role_matches_author
  validate :preserve_creator_membership, on: :update

  before_destroy :protect_creator_membership
  after_update :clear_task_assignments_if_unassignable
  after_destroy :clear_task_assignments_on_removal

  def self.assignable_role?(role)
    ASSIGNABLE_ROLE_LIST.include?(role.to_s)
  end

  def allowed_update_project?
    creator?
  end

  def allowed_destroy_project?
    creator? && project.deletable?
  end

  def allowed_manage_members?
    creator? && project.shareable?
  end

  def allowed_create_record?
    creator? || contributor?
  end

  def allowed_update_record?(record)
    record.project_id == project_id && allowed_create_record?
  end

  def allowed_destroy_record?(record)
    record.project_id == project_id &&
      (creator? || (contributor? && record.user_id == user_id))
  end

  def allowed_create_message?(discussable)
    discussable.is_a?(Record) && discussable.project_id == project_id && !viewer?
  end

  def allowed_update_message?(message)
    allowed_create_message?(message.discussable) && message.user_id == user_id
  end

  def allowed_destroy_message?(message)
    allowed_create_message?(message.discussable) && (creator? || message.user_id == user_id)
  end

  private
    def personal_project_membership
      if project && !project.shareable? && user_id != project.user_id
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

    def clear_task_assignments_if_unassignable
      clear_project_task_assignments if saved_change_to_role? && !allowed_create_record?
    end

    def clear_task_assignments_on_removal
      clear_project_task_assignments unless destroyed_by_association&.active_record == Project
    end

    def clear_project_task_assignments
      Task.joins(:record)
          .where(assignee_id: user_id, records: { project_id: project_id })
          .update_all(assignee_id: nil)
    end
end
