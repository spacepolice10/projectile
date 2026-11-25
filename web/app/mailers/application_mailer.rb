class ApplicationMailer < ActionMailer::Base
  default from: ENV["MAILER_FROM_ADDRESS"].presence || ("projectile@localhost" unless Rails.env.production?)
  layout "mailer"
end
