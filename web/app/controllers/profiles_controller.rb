class ProfilesController < ApplicationController
  before_action :set_user

  def show
    respond_to do |format|
      format.html { redirect_to edit_profile_path }
      format.json
    end
  end

  def edit
  end

  def update
    @user.assign_attributes(params.expect(user: [ :name, :avatar, :wallpaper ]))
    if @user.save(context: :profile)
      respond_to do |format|
        format.html { redirect_to edit_profile_path, notice: "Profile updated.", status: :see_other }
        format.json { render :show }
      end
    else
      respond_to do |format|
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @user.errors, status: :unprocessable_entity }
      end
    end
  end

  private
    def set_user
      @user = Current.user
    end
end
