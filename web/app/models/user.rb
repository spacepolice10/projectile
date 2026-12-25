class User < ApplicationRecord
  include ActionText::Attachable
  include Avatarable

  has_many :sessions, dependent: :destroy
  has_many :access_codes, dependent: :destroy
  has_many :webhooks, dependent: :destroy

  has_many :projects, dependent: :restrict_with_error
  has_one :personal_project, -> { personal }, class_name: "Project", dependent: :destroy
  has_many :records, dependent: :restrict_with_error
  has_many :activities, foreign_key: :creator_id, dependent: :restrict_with_error, inverse_of: :creator
  has_many :mentions, foreign_key: :mentionee_id, dependent: :destroy, inverse_of: :mentionee
  has_many :sent_mentions, class_name: "Mention", foreign_key: :mentioner_id, dependent: :destroy, inverse_of: :mentioner
  has_many :notifications, dependent: :destroy
  has_many :sent_notifications, class_name: "Notification", foreign_key: :creator_id, dependent: :destroy, inverse_of: :creator
  has_many :push_subscriptions, class_name: "Push::Subscription", dependent: :destroy
  has_many :messages, dependent: :restrict_with_error
  has_many :favorites, dependent: :destroy
  has_many :project_memberships, dependent: :destroy
  has_many :sent_project_invitations, class_name: "ProjectInvitation", foreign_key: :inviter_id, dependent: :destroy, inverse_of: :inviter
  has_many :joined_projects, through: :project_memberships, source: :project

  WALLPAPERS = %w[ cutting-mat spalted-wood green-blur ].freeze
  DEFAULT_WALLPAPER = "cutting-mat"

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :name, with: ->(name) { name.strip }
  normalizes :wallpaper, with: ->(wallpaper) { wallpaper.presence }
  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, length: { maximum: 254 }
  validates :name, length: { maximum: 240 }
  validates :name, presence: true, on: :profile
  validates :wallpaper, inclusion: { in: WALLPAPERS }, allow_nil: true

  def wallpaper_id
    WALLPAPERS.include?(wallpaper) ? wallpaper : DEFAULT_WALLPAPER
  end

  def self.authenticate_by_code(challenge:, code:)
    transaction do
      if (email_address = AuthCode.consume!(challenge: challenge, code: code))
        find_or_create_by!(email_address: email_address).tap(&:ensure_personal_project!)
      end
    end
  end

  def ensure_personal_project!
    with_lock do
      personal_project || projects.create!(personal: true)
    end
  end

  def onboarding_finished?
    onboarding_finished_at.present?
  end

  def mention_name
    name.presence || "Someone"
  end

  def to_attachable_partial_path
    "users/mention"
  end

  def attachable_plain_text_representation(_caption = nil)
    "@#{mention_name}"
  end
end
