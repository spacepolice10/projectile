class AuthenticationController < ApplicationController
  skip_before_action :require_finished_onboarding
  allow_unauthenticated_access only: %i[ new create ]

  rate_limit to: 5, within: 2.minutes, only: :create, name: "ip", with: -> { rate_limited }
  rate_limit to: 3, within: AuthCode::EXPIRY, only: :create, name: "email",
    by: -> { Digest::SHA256.hexdigest(email_address) }, with: -> { rate_limited }

  def new
  end

  def create
    unless SessionMailer.perform_deliveries
      flash.now[:alert] = "Email sign-in is unavailable. Ask your administrator to configure outgoing mail."
      return render :new, status: :service_unavailable
    end

    session.delete(:login_challenge)
    @auth_code = AuthCode.new(email_address: email_address)
    if @auth_code.valid?
      challenge, code = AuthCode.create_for(@auth_code.email_address)
      SendAuthCodeJob.deliver(challenge, code)
      session[:login_challenge] = challenge
      redirect_to new_authentication_confirmation_path, status: :see_other
    else
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    terminate_session
    reset_session
    redirect_to new_authentication_path, status: :see_other
  end

  private
    def email_address
      AuthCode.normalize_value_for(:email_address, params[:email_address].to_s)
    end

    def rate_limited
      redirect_to new_authentication_path, alert: "Try again in a few minutes.", status: :see_other
    end
end
