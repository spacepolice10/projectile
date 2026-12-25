class Notification::DefaultPayload
  attr_reader :notification

  def initialize(notification)
    @notification = notification
  end

  def to_h
    {
      title: title,
      body: body,
      path: path,
      url: url,
      urgency: high_priority? ? "high" : "normal"
    }
  end

  def title
    "New notification"
  end

  def body
    "You have a new notification"
  end

  def path
    routes.incoming_path
  end

  def url
    routes.incoming_url(**url_options)
  end

  def high_priority?
    false
  end

  private
    def routes
      Rails.application.routes.url_helpers
    end

    def url_options
      Rails.application.routes.default_url_options.presence ||
        Rails.application.config.action_mailer.default_url_options ||
        {}
    end

    def creator_name
      notification.creator.mention_name
    end

    # Web Push encryption caps payloads at 4 KB, so keep excerpts compact.
    def excerpt(text)
      text.to_s.squish.truncate(200, omission: "…")
    end
end
