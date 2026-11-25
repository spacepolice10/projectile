class SessionMailer < ApplicationMailer
  def login_code(user, code)
    @code = code
    @expires_in = AuthCode::EXPIRY.in_minutes.to_i
    mail to: user.email_address, subject: "Your Projectile sign-in code"
  end
end
