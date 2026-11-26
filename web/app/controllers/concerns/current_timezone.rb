module CurrentTimezone
  extend ActiveSupport::Concern

  included do
    around_action :set_current_timezone
    helper_method :timezone_from_cookie

    etag { timezone_from_cookie&.name }
  end

  private
    def set_current_timezone(&)
      Time.use_zone(timezone_from_cookie || Time.zone_default, &)
    end

    def timezone_from_cookie
      return @timezone_from_cookie if defined?(@timezone_from_cookie)

      timezone = cookies[:timezone]
      @timezone_from_cookie = timezone.present? ? ActiveSupport::TimeZone[timezone] : nil
    end
end
