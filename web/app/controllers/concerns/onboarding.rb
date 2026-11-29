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
      redirect_to onboarding_path if Current.user && !Current.user.onboarding_finished?
    end
end
