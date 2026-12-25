class NotificationsController < ApplicationController
  MAX_NOTIFICATIONS = 100

  def index
    visible = Notification.visible_to(Current.user)
    @unread_notifications = Notification.preload_for_display(visible.unread.reverse_chronologically.limit(MAX_NOTIFICATIONS))
    @read_notifications = Notification.preload_for_display(visible.read.ordered_by_read.limit(MAX_NOTIFICATIONS))
    @notifications = @unread_notifications + @read_notifications

    respond_to do |format|
      format.html { render "incoming/show" }
      format.json
    end
  end
end
