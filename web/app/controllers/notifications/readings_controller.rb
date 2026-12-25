class Notifications::ReadingsController < ApplicationController
  before_action :set_notification

  def create
    @notification.read
    @unread_count = Notification.visible_to(Current.user).unread.count

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back fallback_location: incoming_path, status: :see_other }
      format.json { render "notifications/show", status: :created }
    end
  end

  def destroy
    @notification.unread
    @unread_count = Notification.visible_to(Current.user).unread.count

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back fallback_location: incoming_path, status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_notification
      @notification = Notification.visible_to(Current.user).find(params[:notification_id])
      Notification.preload_for_display([ @notification ])
    end
end
