class Profiles::WallpapersController < ApplicationController
  def update
    @user = Current.user
    @human = @user.human
    @human.wallpaper = params[:wallpaper]

    if @human.save
      if turbo_frame_request_id == "workspace_dialog_frame"
        redirect_to edit_profile_path, status: :see_other
      else
        redirect_back fallback_location: edit_profile_path, status: :see_other
      end
    else
      @human.restore_attributes
      render "profiles/edit", status: :unprocessable_entity
    end
  end
end
