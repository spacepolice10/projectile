class List < ApplicationRecord
  belongs_to :project
  has_many :records

  attr_readonly :project_id

  normalizes :name, with: ->(name) { name.strip }
  validates :name, presence: true

  def remove!
    transaction do
      records.find_each(&:destroy!)
      destroy!
    end
  end
end
