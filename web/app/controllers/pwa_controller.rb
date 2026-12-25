class PwaController < ApplicationController
  allow_unauthenticated_access
  allow_incomplete_onboarding
  skip_forgery_protection only: :service_worker

  def manifest
    render "pwa/manifest", formats: :json, layout: false
  end

  def service_worker
    response.headers["Service-Worker-Allowed"] = "/"
    response.headers["Cache-Control"] = "no-cache"
    render "pwa/service_worker", formats: :js, layout: false
  end
end
