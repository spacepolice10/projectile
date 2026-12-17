class List < ApplicationRecord
  COLLECTION_PARTIALS = {
    "task" => "projects/tasks/collection",
    "note" => "projects/notes/collection"
  }.freeze

  belongs_to :project
  has_many :records

  enum :content_type, COLLECTION_PARTIALS.keys.index_by(&:itself), validate: true

  attr_readonly :project_id, :content_type

  normalizes :name, with: ->(name) { name.strip }
  validates :name, presence: true

  def remove!
    transaction do
      records.find_each(&:destroy!)
      destroy!
    end
  end
end
