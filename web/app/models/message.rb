class Message < ApplicationRecord
  belongs_to :discussable, polymorphic: true
  belongs_to :user

  has_rich_text :body

  validates :body, presence: true
end
