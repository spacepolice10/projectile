require "web-push"
require "web_push/endpoint_resolver"
require "web_push/connections"
require "web_push/pool"
require "web_push/notification"

Rails.application.configure do
  config.x.web_push_pool = WebPush::Pool.new(
    invalid_subscription_handler: ->(subscription_id) do
      Rails.application.executor.wrap do
        Rails.logger.info "Destroying push subscription: #{subscription_id}"
        Push::Subscription.find_by(id: subscription_id)&.destroy
      end
    end
  )

  at_exit { config.x.web_push_pool.shutdown }
end

module WebPush::PersistentRequest
  def perform
    # Require a pre-resolved public IP and disable proxy discovery (nil) so
    # delivery cannot be rebound to a private network address.
    endpoint_ip = @options[:endpoint_ip] or raise ArgumentError, "Push deliveries must be pinned to a resolved endpoint IP"

    http = (@options[:connection] ? WebPush::Connections::HTTP : Net::HTTP).new(uri.host, uri.port, nil)
    http.ipaddr = endpoint_ip
    http.use_ssl = true
    http.ssl_timeout = @options[:ssl_timeout] unless @options[:ssl_timeout].nil?
    http.open_timeout = @options[:open_timeout] unless @options[:open_timeout].nil?
    http.read_timeout = @options[:read_timeout] unless @options[:read_timeout].nil?

    req = Net::HTTP::Post.new(uri.request_uri, headers)
    req.body = body

    resp = @options[:connection] ? @options[:connection].request(http, req) : http.request(req)
    verify_response(resp)

    resp
  end
end

WebPush::Request.prepend WebPush::PersistentRequest
