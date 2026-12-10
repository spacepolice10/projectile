class List < ApplicationRecord
  belongs_to :project
  has_many :tasks
  has_many :notes

  enum :content_type, { task: "task", note: "note" }, validate: true

  attr_readonly :project_id, :content_type

  normalizes :name, with: ->(name) { name.strip }
  validates :name, presence: true

  def item_records
    items = task? ? tasks : notes
    project.records.where(recordable_type: content_type.classify, recordable_id: items.select(:id))
  end

  def remove!
    transaction do
      item_records.find_each(&:destroy!)
      destroy!
    end
  end
end
