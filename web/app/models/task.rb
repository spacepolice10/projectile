class Task < ApplicationRecord
  include Recordable

  has_rich_text :body

  include Recordable::ActivityCapture

  after_update :capture_completion_change, if: :saved_change_to_completed?

  private
    def capture_completion_change
      record&.capture_activity(completed? ? :completed : :reopened)
    end
end
