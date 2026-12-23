class Profiles::WallpapersController < ApplicationController
  def update
    @user = Current.user
    @user.wallpaper = params[:wallpaper]

    if @user.save
      cookies[WallpaperPreference::COOKIE] = { value: @user.wallpaper_choice.id, same_site: :lax, expires: 1.year.from_now }
      respond_to do |format|
        format.html { redirect_back fallback_location: edit_profile_path, status: :see_other }
        format.json { render "profiles/show" }
      end
    else
      respond_to do |format|
        format.html { render "profiles/edit", status: :unprocessable_entity }
        format.json { render json: @user.errors, status: :unprocessable_entity }
      end
    end
  end
end
