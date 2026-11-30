module Favoritable
  extend ActiveSupport::Concern

  included do
    has_many :favorites, as: :favoritable, dependent: :destroy
  end

  def favorited_by?(user)
    return false unless user

    if favorites.loaded?
      favorites.any? { |favorite| favorite.user_id == user.id }
    else
      favorites.exists?(user: user)
    end
  end
end
