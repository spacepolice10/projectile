class AuthCode < ApplicationRecord
  EXPIRY = 15.minutes
  CODE_LENGTH = 6
  MAX_ATTEMPTS = 5
  ALPHABET = (("A".."Z").to_a + ("0".."9").to_a).freeze

  belongs_to :user

  def self.create_for(user)
    code = Array.new(CODE_LENGTH) { ALPHABET[SecureRandom.random_number(ALPHABET.length)] }.join
    challenge = SecureRandom.hex(16)
    upsert({ user_id: user.id, challenge: challenge, code_digest: BCrypt::Password.create(code).to_s,
             expires_at: EXPIRY.from_now, attempts: 0 }, unique_by: :user_id)
    [ challenge, code ]
  end

  def self.consume!(challenge:, code:)
    return if challenge.blank?

    pending = where(challenge: challenge)
    reserved = pending.where(expires_at: Time.current..).where(attempts: ...MAX_ATTEMPTS)
      .update_all("attempts = attempts + 1")
    return unless reserved == 1

    auth_code = pending.first
    return unless auth_code&.code_matches?(code)

    user = auth_code.user
    user if pending.where(expires_at: Time.current..).delete_all == 1
  end

  def code_matches?(submitted)
    code = submitted.to_s.strip.upcase
    code.match?(/\A[A-Z0-9]{#{CODE_LENGTH}}\z/) && BCrypt::Password.new(code_digest).is_password?(code)
  end
end
