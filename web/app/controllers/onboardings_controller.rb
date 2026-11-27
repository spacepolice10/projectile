class OnboardingsController < ApplicationController
  skip_before_action :require_finished_onboarding
  before_action :set_user
  before_action :redirect_finished_onboarding

  def show
  end

  def update
    @user.assign_attributes(params.expect(user: %i[ name avatar ]))
    @user.onboarding_finished_at = Time.current

    if @user.save(context: :profile)
      redirect_to destination, status: :see_other
    else
      render :show, status: :unprocessable_entity
    end
  end

  private
    def set_user
      @user = Current.user
    end

    def redirect_finished_onboarding
      redirect_to destination, status: :see_other if @user.onboarding_finished?
    end

    def destination
      url_from(session.delete(:onboarding_return_to)) || root_path
    end
end
