class User < ApplicationRecord
  include Avatarable

  has_many :sessions, dependent: :destroy
  has_many :auth_codes, dependent: :destroy
  has_many :access_codes, dependent: :destroy

  has_many :projects, dependent: :restrict_with_error
  has_many :records, dependent: :restrict_with_error
  has_many :messages, dependent: :restrict_with_error
  has_many :project_memberships, dependent: :destroy
  has_many :joined_projects, through: :project_memberships, source: :project

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, length: { maximum: 254 }
end
