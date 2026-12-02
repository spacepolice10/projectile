module Recordable::ActivityCapture
  extend ActiveSupport::Concern

  included do
    before_update :remember_body_change
    after_update :capture_body_change
  end

  private
    def remember_body_change
      @body_changed = rich_text_body&.will_save_change_to_body?
    end

    def capture_body_change
      record&.capture_activity(:updated, fields: [ "body" ]) if @body_changed
    end
end
