module WallpaperPreference
  extend ActiveSupport::Concern

  COOKIE = :wallpaper

  included do
    helper_method :current_wallpaper
    before_action :remember_wallpaper_preference
    etag { current_wallpaper.id }
  end

  private
    def current_wallpaper
      @current_wallpaper ||= Wallpaper.resolve(Current.user ? Current.user.wallpaper : cookies[COOKIE])
    end

    def remember_wallpaper_preference
      return if cookies[COOKIE] == current_wallpaper.id

      cookies[COOKIE] = { value: current_wallpaper.id, same_site: :lax, expires: 1.year.from_now }
    end
end
