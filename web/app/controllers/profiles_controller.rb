class ProfilesController < ApplicationController
  before_action :set_user

  def show
  end

  def update
    @user.assign_attributes(params.expect(user: [ :name ]))
    if @user.save(context: :profile)
      redirect_to profile_path, notice: "Profile updated.", status: :see_other
    else
      render :show, status: :unprocessable_entity
    end
  end

  private
    def set_user
      @user = Current.user
    end
end
