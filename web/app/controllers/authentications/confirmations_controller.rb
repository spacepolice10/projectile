module Authentications
  class ConfirmationsController < ApplicationController
    skip_before_action :require_finished_onboarding
    allow_unauthenticated_access
    before_action :require_pending_authentication

    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      redirect_to new_authentication_confirmation_path, alert: "Try again in a few minutes.", status: :see_other
    }

    def new
    end

    def create
      if (user = confirm_user)
        path = stashed_authentication_path
        reset_session
        create_session_of(user)
        if user.onboarding_finished?
          redirect_to path, status: :see_other
        else
          session[:onboarding_return_to] = path
          redirect_to onboarding_path, status: :see_other
        end
      else
        redirect_to new_authentication_confirmation_path, alert: "Invalid or expired code.", status: :see_other
      end
    end

    private
      def confirm_user
        User.transaction do
          if (email_address = AuthCode.consume!(challenge: session[:login_challenge], code: params[:code]))
            User.find_or_create_by!(email_address: email_address).tap(&:ensure_personal_project!)
          end
        end
      end

      def require_pending_authentication
        redirect_to new_authentication_path unless session[:login_challenge].present?
      end
  end
end
