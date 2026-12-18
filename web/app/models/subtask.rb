class Subtask < ApplicationRecord
  belongs_to :tasklist

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true
  validates :completed, inclusion: { in: [ true, false ] }

  after_save :sync_task_search_index
  after_destroy :sync_task_search_index

  private
    def sync_task_search_index
      return if destroyed_by_association

      tasklist&.task&.record&.sync_search_index!
    end
end
