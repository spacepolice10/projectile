class Tasklist < ApplicationRecord
  belongs_to :task
  has_many :subtasks, -> { order(:id) }, dependent: :destroy
end
