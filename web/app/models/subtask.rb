class Subtask < ApplicationRecord
  belongs_to :tasklist

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true
  validates :completed, inclusion: { in: [ true, false ] }
  validate :within_tasklist_limit, on: :create

  after_save :sync_task_search_index
  after_destroy :sync_task_search_index

  private
    def within_tasklist_limit
      return unless tasklist

      if tasklist.subtasks.count >= Tasklist::MAX_SUBTASKS
        errors.add(:base, "A task can have at most #{Tasklist::MAX_SUBTASKS} subtasks")
      end
    end

    def sync_task_search_index
      return if destroyed_by_association

      tasklist&.task&.record&.sync_search_index!
    end
end
