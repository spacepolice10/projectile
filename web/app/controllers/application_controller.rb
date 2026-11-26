class ApplicationController < ActionController::Base
  include RequestForgeryProtection, CurrentTimezone, RequestVariant, Authentication

  before_action :require_finished_onboarding

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  etag { Current.user&.id }
  etag { request.variant.to_a }

  private
    def require_finished_onboarding
      redirect_to onboarding_path if Current.user && !Current.user.onboarding_finished?
    end
end
