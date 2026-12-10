class Task < ApplicationRecord
  include Recordable

  has_rich_text :body
  has_rich_text :note

  has_one :tasklist, dependent: :destroy
  has_many :subtasks, through: :tasklist

  validate :deadline_is_a_date

  def add_subtask(attributes)
    with_lock do
      Subtask.new(attributes.merge(tasklist: tasklist || build_tasklist)).tap(&:save)
    end
  end

  private
    def deadline_is_a_date
      errors.add(:deadline, :invalid) if deadline_before_type_cast.present? && deadline.nil?
    end
end
