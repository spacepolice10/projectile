class FavoritesController < ApplicationController
  def index
    @records = Record.joins(:favorites)
      .where(favorites: { user_id: Current.user.id })
      .where(project_id: Project.joined_by(Current.user).select(:id))
      .order("favorites.created_at DESC", "favorites.id DESC")
      .preload(:project, :favorites, user: :avatar_attachment, recordable: :rich_text_body)
  end
end
