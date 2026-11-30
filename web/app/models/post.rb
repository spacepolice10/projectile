class Post < ApplicationRecord
  include Recordable

  has_rich_text :body
end
