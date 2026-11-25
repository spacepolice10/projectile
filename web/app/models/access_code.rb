class AccessCode < ApplicationRecord
  PREFIX = "pj_"
  CODE_LENGTH = 24
  PREFIX_DISPLAY_LENGTH = 8

  belongs_to :user

  attr_reader :code

  validates :code_digest, :code_prefix, presence: true
  validates :description, length: { maximum: 255 }
  before_validation :generate_code, on: :create

  def self.authenticate(code)
    return unless code&.match?(/\A#{PREFIX}[1-9A-HJ-NP-Za-km-z]{#{CODE_LENGTH}}\z/)

    find_by(code_digest: digest(code))
  end

  def self.digest(code)
    Digest::SHA256.hexdigest(code)
  end

  private
    def generate_code
      return if code_digest.present?

      @code = "#{PREFIX}#{SecureRandom.base58(CODE_LENGTH)}"
      self.code_digest = self.class.digest(code)
      self.code_prefix = code.first(PREFIX_DISPLAY_LENGTH)
    end
end
