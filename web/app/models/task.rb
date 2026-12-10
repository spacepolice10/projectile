class Task < ApplicationRecord
  include Recordable
  include Listable

  has_rich_text :body
  has_rich_text :note

  has_one :tasklist, dependent: :destroy
  has_many :subtasks, through: :tasklist
end
