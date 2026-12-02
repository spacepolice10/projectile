class Task < ApplicationRecord
  include Recordable

  has_rich_text :body

  include Recordable::ActivityTracking
end
