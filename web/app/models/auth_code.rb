class AuthCode < ApplicationRecord
  EXPIRY = 15.minutes
  CODE_LENGTH = 6
  MAXIMUM_ATTEMPTS = 5
  ALPHABET = (("A".."Z").to_a + ("0".."9").to_a).freeze

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }

  def self.create_of(email_address)
    email_address = normalize_value_for(:email_address, email_address)
    code = Array.new(CODE_LENGTH) { ALPHABET[SecureRandom.random_number(ALPHABET.length)] }.join
    challenge = SecureRandom.hex(16)
    upsert({ email_address: email_address, challenge: challenge, code_digest: BCrypt::Password.create(code).to_s,
             expires_at: EXPIRY.from_now, attempts: 0 }, unique_by: :email_address)
    [ challenge, code ]
  end

  def self.consume!(challenge:, code:)
    return if challenge.blank?

    pending = where(challenge: challenge)
    reserved = pending.where(expires_at: Time.current..).where(attempts: ...MAXIMUM_ATTEMPTS)
      .update_all("attempts = attempts + 1")
    return unless reserved == 1

    auth_code = pending.first
    return unless auth_code&.code_matches?(code)

    auth_code.email_address if pending.where(expires_at: Time.current..).delete_all == 1
  end

  def code_matches?(submitted)
    code = submitted.to_s.strip.upcase
    code.match?(/\A[A-Z0-9]{#{CODE_LENGTH}}\z/) && BCrypt::Password.new(code_digest).is_password?(code)
  end
end
