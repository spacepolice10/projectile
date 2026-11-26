class OnboardingsController < ApplicationController
  include AvatarUpload

  before_action :set_user
  before_action :redirect_finished_onboarding

  def show
  end

  def update
    attributes = params.expect(user: %i[ name avatar ])
    upload = attributes.delete(:avatar)
    @user.assign_attributes(attributes)
    @user.onboarding_finished_at = Time.current

    if upload.present? ? save_avatar(@user, upload, context: :profile) : @user.save(context: :profile)
      redirect_to destination, status: :see_other
    else
      render :show, status: :unprocessable_entity
    end
  end

  def skip
    @user.update!(onboarding_finished_at: Time.current)
    redirect_to destination, status: :see_other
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
