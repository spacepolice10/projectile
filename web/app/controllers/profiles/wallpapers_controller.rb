class Profiles::WallpapersController < ApplicationController
  def update
    @user = Current.user
    @user.wallpaper = params[:wallpaper]

    if @user.save
      redirect_back fallback_location: edit_profile_path, status: :see_other
    else
      @user.restore_attributes
      render "profiles/edit", status: :unprocessable_entity
    end
  end
end
