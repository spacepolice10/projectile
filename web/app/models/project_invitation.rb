class ProjectInvitation < ApplicationRecord
  belongs_to :project
  belongs_to :inviter, class_name: "User", inverse_of: :sent_project_invitations

  enum :role, { viewer: 0, follower: 1, contributor: 2 }, default: :follower, validate: true

  normalizes :email_address, with: ->(email) { email.strip.downcase }

  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }
  validates :code, presence: true, uniqueness: true
  validates :email_address, uniqueness: {
    scope: :project_id,
    conditions: -> { where(accepted_at: nil) },
    message: "already has a pending invitation"
  }
  validate :project_is_shareable, on: :create
  validate :user_is_already_member, on: :create

  before_validation :generate_invitation_code, on: :create

  scope :pending, -> { where(accepted_at: nil) }

  def accepted?
    accepted_at.present?
  end

  def accept!(user)
    transaction do
      lock!
      if accepted? || user.email_address != email_address
        errors.add(:base, "This invitation cannot be accepted")
        raise ActiveRecord::RecordInvalid, self
      end

      membership = project.project_memberships.find_or_initialize_by(user: user)
      if membership.creator?
        errors.add(:email_address, "is already a member of this project")
        raise ActiveRecord::RecordInvalid, self
      end

      membership.role = role
      membership.save!
      update!(accepted_at: Time.current)
    end
  end

  private
    def generate_invitation_code
      self.code ||= SecureRandom.urlsafe_base64(32)
    end

    def project_is_shareable
      errors.add(:base, "Personal projects cannot have collaborators") if project && !project.shareable?
    end

    def user_is_already_member
      return if email_address.blank? || project.blank?

      member = Human.find_by(email_address: email_address)&.user
      return unless member && project.project_memberships.exists?(user: member)

      errors.add(:email_address, "is already a member of this project")
    end
end
