class Subtask < ApplicationRecord
  belongs_to :tasklist

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true
  validates :completed, inclusion: { in: [ true, false ] }
end
