class FavoritesController < ApplicationController
  def index
    @records = Record.joins(:favorites)
      .where(favorites: { user_id: Current.user.id })
      .where(project_id: Project.joined_by(Current.user).select(:id))
      .order("favorites.created_at DESC", "favorites.id DESC")
      .preload(:project, :favorites, user: :avatar_attachment, recordable: :rich_text_body)

    unless request.format.json?
      records = @records.to_a
      @memberships = Current.user.project_memberships
        .where(project_id: records.map(&:project_id).uniq)
        .index_by(&:project_id)
      posts = records.select(&:post?)
      @post_message_counts = posts.any? ? Message.where(discussable: posts).group(:discussable_id).count : {}
    end
  end
end
