class Profiles::WallpapersController < ApplicationController
  def update
    @user = Current.user
    @user.wallpaper = params[:wallpaper]

    if @user.save
      if turbo_frame_request_id == "workspace_dialog_frame"
        redirect_to edit_profile_path, status: :see_other
      else
        redirect_back fallback_location: edit_profile_path, status: :see_other
      end
    else
      @user.restore_attributes
      render "profiles/edit", status: :unprocessable_entity
    end
  end
end
