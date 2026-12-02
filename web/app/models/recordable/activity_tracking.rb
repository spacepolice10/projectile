module Recordable::ActivityTracking
  extend ActiveSupport::Concern

  included do
    before_update :capture_activity_changes
    after_update :track_update
  end

  private
    def capture_activity_changes
      @activity_changes = changes_to_save.except("updated_at").keys
      @activity_changes << "body" if rich_text_body&.will_save_change_to_body?
    end

    def track_update
      if @activity_changes.present?
        record&.track_activity :updated, fields: @activity_changes
      end
    end
end
