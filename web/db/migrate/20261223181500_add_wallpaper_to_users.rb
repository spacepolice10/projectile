class AddWallpaperToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :wallpaper, :string
  end
end
