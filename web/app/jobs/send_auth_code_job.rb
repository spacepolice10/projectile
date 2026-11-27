class SendAuthCodeJob < ApplicationJob
  self.log_arguments = false
  discard_on ActiveSupport::MessageEncryptor::InvalidMessage

  def self.deliver(challenge, code)
    payload = encryptor.encrypt_and_sign([ challenge, code ], expires_in: AuthCode::EXPIRY)
    perform_later(payload)
  end

  def self.encryptor
    key = Rails.application.key_generator.generate_key("auth code email", ActiveSupport::MessageEncryptor.key_len)
    ActiveSupport::MessageEncryptor.new(key)
  end

  def perform(payload)
    challenge, code = self.class.encryptor.decrypt_and_verify(payload)
    auth_code = AuthCode.find_by(challenge: challenge, expires_at: Time.current..) if challenge
    SessionMailer.login_code(auth_code.email_address, code).deliver_now if auth_code
  end
end
