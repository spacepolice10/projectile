class User < ApplicationRecord
  include Avatarable

  has_many :sessions, dependent: :destroy
  has_many :auth_codes, dependent: :destroy
  has_many :access_codes, dependent: :destroy

  has_many :projects, dependent: :restrict_with_error
  has_one :default_project, -> { where(default: true) }, class_name: "Project"
  has_many :records, dependent: :restrict_with_error
  has_many :project_memberships, dependent: :destroy
  has_many :joined_projects, through: :project_memberships, source: :project

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :name, with: ->(name) { name.strip }
  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, length: { maximum: 254 }
  validates :name, length: { maximum: 240 }
  validates :name, presence: true, on: :profile

  def self.register(email_address:)
    user = new(email_address: email_address)
    transaction do
      if user.save
        user.projects.create!(name: "Личное", default: true)
      end
    end
    user
  end

  def onboarding_finished?
    onboarding_finished_at.present?
  end
end
