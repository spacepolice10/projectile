class Webhook < ApplicationRecord
  PREFIX = "wh_"
  CODE_LENGTH = 24
  PREFIX_DISPLAY_LENGTH = 8
  RECORDABLE_TYPES = { "task" => Task, "note" => Note }.freeze

  belongs_to :user
  belongs_to :project

  attr_reader :code

  scope :active, -> { where(active: true) }

  validates :name, presence: true, length: { maximum: 255 }
  validates :code_digest, :code_prefix, presence: true
  validates :code_digest, uniqueness: true
  validate :allowed_project, on: :create

  before_validation :generate_code, on: :create

  def self.authenticate(code)
    return unless code&.match?(/\A#{PREFIX}[1-9A-HJ-NP-Za-km-z]{#{CODE_LENGTH}}\z/)

    active.find_by(code_digest: digest(code))
  end

  def self.digest(code)
    Digest::SHA256.hexdigest(code)
  end

  def allowed_create_record?
    project.membership_of(user)&.allowed_create_record?
  end

  def create_record!(type:, body:)
    recordable_class = RECORDABLE_TYPES[type]
    unless recordable_class && body.is_a?(String) && body.present?
      errors.add(:base, "A task or note type and a non-empty body are required")
      raise ActiveRecord::RecordInvalid, self
    end

    record = project.records.create!(user: user, recordable: recordable_class.new(body: ERB::Util.html_escape(body).to_s.gsub("\n", "<br>")))
    record.record_activity(:created, creator: user)
    record
  end

  private
    def allowed_project
      errors.add(:project, "does not allow record creation") unless project && user && allowed_create_record?
    end

    def generate_code
      return if code_digest.present?

      @code = "#{PREFIX}#{SecureRandom.base58(CODE_LENGTH)}"
      self.code_digest = self.class.digest(code)
      self.code_prefix = code.first(PREFIX_DISPLAY_LENGTH)
    end
end
