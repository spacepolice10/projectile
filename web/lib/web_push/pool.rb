require "concurrent"

module WebPush
  class Pool
    attr_reader :delivery_pool, :invalidation_pool, :connection, :invalid_subscription_handler

    def initialize(invalid_subscription_handler:)
      @delivery_pool = Concurrent::ThreadPoolExecutor.new(max_threads: 50, max_queue: 10000)
      @invalidation_pool = Concurrent::FixedThreadPool.new(1)
      @connection = WebPush::Connections.new
      @invalid_subscription_handler = invalid_subscription_handler
    end

    def queue(payload, subscriptions)
      subscriptions.find_each do |subscription|
        deliver_later(payload, subscription)
      end
    end

    def shutdown
      connection.shutdown
      shutdown_pool(delivery_pool)
      shutdown_pool(invalidation_pool)
    end

    private
      def deliver_later(payload, subscription)
        notification = subscription.notification(**payload)
        subscription_id = subscription.id

        delivery_pool.post do
          deliver(notification, subscription_id)
        rescue Exception => error
          Rails.logger.error "Error in WebPush::Pool.deliver: #{error.class} #{error.message}"
        end
      rescue Concurrent::RejectedExecutionError
      end

      def deliver(notification, id)
        notification.deliver(connection: connection)
      rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription, OpenSSL::OpenSSLError
        invalidate_subscription_later(id) if invalid_subscription_handler
      end

      def invalidate_subscription_later(id)
        invalidation_pool.post do
          invalid_subscription_handler.call(id)
        rescue Exception => error
          Rails.logger.error "Error in WebPush::Pool.invalid_subscription_handler: #{error.class} #{error.message}"
        end
      end

      def shutdown_pool(pool)
        pool.shutdown
        pool.kill unless pool.wait_for_termination(1)
      end
  end
end
