class User < ApplicationRecord
  include ActionText::Attachable
  include Avatarable

  WALLPAPERS = Human::WALLPAPERS
  DEFAULT_WALLPAPER = Human::DEFAULT_WALLPAPER

  delegated_type :identity, types: %w[ Human Agent ], dependent: :destroy, inverse_of: :user, autosave: true

  has_many :sessions, dependent: :destroy
  has_many :access_codes, dependent: :destroy
  has_many :webhooks, dependent: :destroy

  has_many :projects, dependent: :restrict_with_error
  has_one :personal_project, -> { personal }, class_name: "Project", dependent: :destroy
  has_many :records, dependent: :restrict_with_error
  has_many :activities, foreign_key: :creator_id, dependent: :restrict_with_error, inverse_of: :creator
  has_many :mentions, foreign_key: :mentionee_id, dependent: :destroy, inverse_of: :mentionee
  has_many :sent_mentions, class_name: "Mention", foreign_key: :mentioner_id, dependent: :destroy, inverse_of: :mentioner
  has_many :messages, dependent: :restrict_with_error
  has_many :favorites, dependent: :destroy
  has_many :project_memberships, dependent: :destroy
  has_many :sent_project_invitations, class_name: "ProjectInvitation", foreign_key: :inviter_id, dependent: :destroy, inverse_of: :inviter
  has_many :joined_projects, through: :project_memberships, source: :project
  has_many :spawned_agents, class_name: "Agent", foreign_key: :spawned_by_id, dependent: :nullify, inverse_of: :spawned_by

  delegate :email_address, :onboarding_finished_at, :onboarding_finished_at=, :wallpaper, :wallpaper=, to: :human, allow_nil: true

  normalizes :name, with: ->(name) { name.strip }
  validates :name, length: { maximum: 240 }
  validates :name, presence: true, on: :profile
  validates :name, presence: true, if: :agent?
  validates_associated :identity, if: :human?

  def wallpaper_id
    human? ? human.wallpaper_id : DEFAULT_WALLPAPER
  end

  def onboarding_finished?
    human? ? human.onboarding_finished? : true
  end

  def self.authenticate_by_code(challenge:, code:)
    Human.authenticate_by_code(challenge: challenge, code: code)&.user
  end

  def ensure_personal_project!
    with_lock do
      personal_project || projects.create!(personal: true)
    end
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
