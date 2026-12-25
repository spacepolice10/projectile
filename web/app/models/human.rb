class Human < ApplicationRecord
  WALLPAPERS = %w[ cutting-mat spalted-wood green-blur ].freeze
  DEFAULT_WALLPAPER = "cutting-mat"

  has_one :user, as: :identity, dependent: :destroy, inverse_of: :identity

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :wallpaper, with: ->(wallpaper) { wallpaper.presence }

  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, length: { maximum: 254 }
  validates :wallpaper, inclusion: { in: WALLPAPERS }, allow_nil: true

  def wallpaper_id
    WALLPAPERS.include?(wallpaper) ? wallpaper : DEFAULT_WALLPAPER
  end

  def onboarding_finished?
    onboarding_finished_at.present?
  end

  def self.authenticate_by_code(challenge:, code:)
    transaction do
      if (email_address = AuthCode.consume!(challenge: challenge, code: code))
        human = find_or_create_by!(email_address: email_address)
        user = human.user || User.create!(identity: human)
        user.ensure_personal_project!
        human
      end
    end
  end
end
