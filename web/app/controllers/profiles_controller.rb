class ProfilesController < ApplicationController
  before_action :set_user

  def edit
  end

  def update
    @user.assign_attributes(params.expect(user: [ :name, :avatar ]))
    if @user.save(context: :profile)
      redirect_to edit_profile_path, notice: "Profile updated.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def set_user
      @user = Current.user
    end
end
