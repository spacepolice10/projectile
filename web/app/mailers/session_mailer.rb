class SessionMailer < ApplicationMailer
  after_deliver :print_development_code, if: -> { Rails.env.development? }

  def login_code(email_address, code)
    @code = code
    @expires_in = AuthCode::EXPIRY.in_minutes.to_i
    mail to: email_address, subject: "Your Projectile sign-in code"
  end

  private
    def print_development_code
      $stdout.puts "[Projectile] Sign-in code #{@code}"
      $stdout.flush
    end
end
