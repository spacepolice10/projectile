class Notifications::BulkReadingsController < ApplicationController
  def create
    Notification.visible_to(Current.user).unread.read_all(user: Current.user)

    respond_to do |format|
      format.turbo_stream do
        visible = Notification.visible_to(Current.user)
        @unread_notifications = []
        @read_notifications = Notification.preload_for_display(visible.read.ordered_by_read.limit(IncomingController::MAX_NOTIFICATIONS))
      end
      format.html { redirect_back fallback_location: incoming_path, status: :see_other }
      format.json { head :no_content }
    end
  end
end
