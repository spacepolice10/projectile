class Task < ApplicationRecord
  include Recordable

  has_rich_text :body
  has_rich_text :note

  belongs_to :assignee, class_name: "User", optional: true

  has_one :tasklist, dependent: :destroy
  has_many :subtasks, through: :tasklist

  before_validation :normalize_repeat_rule
  validate :repeat_rule_must_be_valid
  validate :assignee_must_be_assignable_member, if: -> { assignee_id.present? && (new_record? || will_save_change_to_assignee_id?) }

  def repeat
    Task::RepeatRule.parse(repeat_rule)
  end

  def create_next_occurrence!
    rule = repeat
    return nil unless rule

    next_deadline = rule.next_date(from: deadline || Date.current)
    next_task = Task.new(
      body: body.body&.to_html,
      note: note.body&.to_html,
      deadline: next_deadline,
      repeat_rule: rule.to_s,
      assignee_id: assignee_id
    )
    next_record = record.project.records.create!(
      user: record.user,
      list_id: record.list_id,
      recordable: next_task
    )

    if subtasks.any?
      next_tasklist = next_task.create_tasklist!
      subtasks.each do |subtask|
        next_tasklist.subtasks.create!(name: subtask.name, completed: false)
      end
    end

    update_column(:repeat_rule, nil)
    next_record
  end

  private
    def normalize_repeat_rule
      self.repeat_rule = repeat_rule.to_s.strip.downcase.presence
      if repeat_rule.present? && deadline.nil? && (rule = Task::RepeatRule.parse(repeat_rule))
        self.deadline = rule.initial_date(from: Date.current)
      end
    end

    def repeat_rule_must_be_valid
      return if repeat_rule.blank?
      errors.add(:repeat_rule, "is not a supported repeat schedule") unless Task::RepeatRule.parse(repeat_rule)
    end

    def assignee_must_be_assignable_member
      project_id = record&.project_id
      return unless project_id

      unless ProjectMembership.exists?(project_id: project_id, user_id: assignee_id, role: %i[ contributor creator ])
        errors.add(:assignee_id, "must be a contributor or creator in this project")
      end
    end
end
