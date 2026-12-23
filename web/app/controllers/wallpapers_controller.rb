class WallpapersController < ApplicationController
  def index
    @wallpapers = Wallpaper.all
  end
end
