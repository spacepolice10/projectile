class Tasklist < ApplicationRecord
  MAX_SUBTASKS = 10

  belongs_to :task
  has_many :subtasks, -> { order(:id) }, inverse_of: :tasklist, dependent: :destroy

  def self.create_subtask(task:, attributes:)
    task.with_lock do
      find_or_initialize_by(task:).subtasks.build(attributes).tap(&:save)
    end
  end
end
