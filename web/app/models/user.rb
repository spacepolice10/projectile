class User < ApplicationRecord
  include Avatarable

  has_many :sessions, dependent: :destroy
  has_many :access_codes, dependent: :destroy

  has_many :projects, dependent: :restrict_with_error
  has_one :personal_project, dependent: :destroy
  has_many :records, dependent: :restrict_with_error
  has_many :messages, dependent: :restrict_with_error
  has_many :project_memberships, dependent: :destroy
  has_many :sent_project_invitations, class_name: "ProjectInvitation", foreign_key: :inviter_id, dependent: :destroy, inverse_of: :inviter
  has_many :joined_projects, through: :project_memberships, source: :project

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :name, with: ->(name) { name.strip }
  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, length: { maximum: 254 }
  validates :name, length: { maximum: 240 }
  validates :name, presence: true, on: :profile

  def ensure_personal_project!
    with_lock do
      personal_project || PersonalProject.create!(user: self)
    end
  end

  def onboarding_finished?
    onboarding_finished_at.present?
  end
end
