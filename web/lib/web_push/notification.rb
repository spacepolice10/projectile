require "json"

module WebPush
  class Notification
    def initialize(title:, body:, path:, url: nil, badge: 0, endpoint:, endpoint_ip_resolver:, p256dh_key:, auth_key:, urgency: "high")
      @title = title
      @body = body
      @path = path
      @url = url || path
      @badge = badge
      @endpoint = endpoint
      @endpoint_ip_resolver = endpoint_ip_resolver
      @p256dh_key = p256dh_key
      @auth_key = auth_key
      @urgency = urgency
    end

    def deliver(connection: nil)
      return unless vapid_configured?

      if (endpoint_ip = @endpoint_ip_resolver.call)
        WebPush.payload_send(
          message: encoded_message,
          endpoint: @endpoint,
          endpoint_ip: endpoint_ip,
          p256dh: @p256dh_key,
          auth: @auth_key,
          vapid: vapid_identification,
          connection: connection,
          urgency: @urgency
        )
      end
    end

    private
      def vapid_configured?
        Rails.configuration.x.vapid.public_key.present? && Rails.configuration.x.vapid.private_key.present?
      end

      def vapid_identification
        {
          subject: Rails.configuration.x.vapid.subject,
          public_key: Rails.configuration.x.vapid.public_key,
          private_key: Rails.configuration.x.vapid.private_key
        }
      end

      def encoded_message
        JSON.generate(
          title: @title,
          options: {
            body: @body,
            icon: "/icon.png",
            data: { path: @path, url: @url, badge: @badge }
          }
        )
      end
  end
end
