module Onboarding
  extend ActiveSupport::Concern
  include Authentication

  included do
    before_action :require_finished_onboarding
  end

  class_methods do
    def allow_incomplete_onboarding(**options)
      skip_before_action :require_finished_onboarding, **options
    end
  end

  private
    def require_finished_onboarding
      return unless Current.user && !Current.user.onboarding_finished?

      respond_to do |format|
        format.html { redirect_to onboarding_path }
        format.json { render json: { error: "Onboarding required" }, status: :forbidden }
      end
    end
end
