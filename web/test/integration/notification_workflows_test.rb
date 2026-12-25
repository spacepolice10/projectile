require "test_helper"

class NotificationWorkflowsTest < ActionDispatch::IntegrationTest
  VALID_ENDPOINT = "https://fcm.googleapis.com/fcm/send/device-token-123"
  PUBLIC_IP = "142.250.190.78"
  P256DH_KEY = "BNcRdreALRFXTkOOUHK1EtK2wtaz5Ry4YfYCA_0QTpQtUbVlUls0VJXg7A8u-Ts1XbjhazAkj7I99e8QcYP7DkM"
  AUTH_KEY = "tBHItJI5svbpez7KI4CCXg"

  setup do
    @owner = users(:one)
    @owner.update!(name: "Alex")
    @member = users(:two)
    @member.update!(name: "Sam")
    @outsider = User.create!(email_address: "outsider@example.com", name: "Jordan", onboarding_finished_at: Time.current)
    @project = @owner.projects.create!(name: "Launch")
    @membership = @project.project_memberships.create!(user: @member, role: :contributor)
    @record = @project.records.create!(user: @owner, recordable: Task.new(body: "Ship push notifications"))
    @discussion_path = project_record_messages_path(@project, @record)
  end

  test "notifications cover mentions and discussion replies with read state and authorization boundaries" do
    sign_in_as @owner
    perform_enqueued_jobs(only: NotifyRecipientsJob) do
      post @discussion_path, params: { message: { body: "<p>Ping #{mention_tag(@member)} can you review?</p>" } }
    end
    assert_redirected_to @discussion_path

    # Member replies on owner's task without mentioning owner; owner gets a message notification.
    sign_in_as @member
    perform_enqueued_jobs(only: NotifyRecipientsJob) do
      post @discussion_path, params: { message: { body: "<p>Looks great, shipping now.</p>" } }
    end
    assert_redirected_to @discussion_path

    # Owner posts again mentioning member (who is now also a discussion participant):
    # member should receive only the Mention notification, not a duplicate Message notification.
    sign_in_as @owner
    perform_enqueued_jobs(only: NotifyRecipientsJob) do
      post @discussion_path, params: { message: { body: "<p>Thanks #{mention_tag(@member)}!</p>" } }
    end
    assert_redirected_to @discussion_path

    assert_equal 2, @member.notifications.count
    assert_equal %w[ Mention Mention ], @member.notifications.pluck(:source_type)

    assert_equal 1, @owner.notifications.count
    owner_notification = @owner.notifications.sole
    assert_equal "Message", owner_notification.source_type
    assert_equal @member.id, owner_notification.creator_id

    # Owner inspects /notifications JSON and marks their notification read, then unread.
    get notifications_path, headers: { "Accept" => "application/json" }
    assert_response :success
    owner_items = JSON.parse(response.body)
    assert_equal 1, owner_items.size
    assert_equal "message", owner_items.first["source_type"]
    assert_equal false, owner_items.first["read"]
    assert_equal "Sam commented on Ship push notifications", owner_items.first["title"]

    post notification_reading_path(owner_notification), headers: { "Accept" => "application/json" }
    assert_response :created
    assert_equal true, JSON.parse(response.body)["read"]
    assert owner_notification.reload.read?

    delete notification_reading_path(owner_notification), headers: { "Accept" => "application/json" }
    assert_response :no_content
    assert_not owner_notification.reload.read?

    # Outsider and other members cannot toggle owner's notification.
    sign_in_as @outsider
    post notification_reading_path(owner_notification), headers: { "Accept" => "application/json" }
    assert_response :not_found

    # Member marks one notification read via Turbo Stream and bulk-reads the rest.
    sign_in_as @member
    first_notification = @member.notifications.reverse_chronologically.first

    post notification_reading_path(first_notification), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert first_notification.reload.read?
    assert_includes response.body, "incoming_read"
    assert_includes response.body, "incoming_badge"

    get incoming_path
    assert_response :success
    assert_select "#incoming_unread li", count: 1
    assert_select "#incoming_read li", count: 1
    assert_select "#incoming_badge", text: "1"

    post notifications_bulk_reading_path, headers: { "Accept" => "application/json" }
    assert_response :no_content
    assert_equal 0, @member.notifications.unread.count

    get incoming_path
    assert_response :success
    assert_select "#incoming_unread li", count: 0
    assert_select "#incoming_read li", count: 2
    assert_select "#incoming_badge[hidden]"
  end

  test "push subscription registration validates SSRF boundaries and delivers pinned-IP Web Push payloads" do
    # PWA manifest and service worker are publicly accessible before login.
    get pwa_manifest_path(format: :json)
    assert_response :success
    assert_equal "Projectile", JSON.parse(response.body)["name"]

    get pwa_service_worker_path(format: :js)
    assert_response :success
    assert_equal "/", response.headers["Service-Worker-Allowed"]
    assert_includes response.body, 'addEventListener("push"'

    sign_in_as @member

    # Reject non-HTTPS, unpermitted hosts, and private IPs.
    post push_subscriptions_path,
      params: { push_subscription: { endpoint: "http://fcm.googleapis.com/send/1", p256dh_key: P256DH_KEY, auth_key: AUTH_KEY } },
      headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).dig("errors", "endpoint"), "must use HTTPS"

    post push_subscriptions_path,
      params: { push_subscription: { endpoint: "https://internal.example.com/push", p256dh_key: P256DH_KEY, auth_key: AUTH_KEY } },
      headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).dig("errors", "endpoint"), "is not a permitted push service"

    with_stubbed_resolver(nil) do
      post push_subscriptions_path,
        params: { push_subscription: { endpoint: VALID_ENDPOINT, p256dh_key: P256DH_KEY, auth_key: AUTH_KEY } },
        headers: { "Accept" => "application/json" }
      assert_response :unprocessable_entity
      assert_includes JSON.parse(response.body).dig("errors", "endpoint"), "resolves to a private or invalid IP address"
    end

    # Register a valid subscription and verify idempotency on repeat registration.
    subscription_id = nil
    with_stubbed_resolver(PUBLIC_IP) do
      post push_subscriptions_path,
        params: { push_subscription: { endpoint: VALID_ENDPOINT, p256dh_key: P256DH_KEY, auth_key: AUTH_KEY } },
        headers: { "Accept" => "application/json" }
      assert_response :created
      created = JSON.parse(response.body)
      subscription_id = created["id"]
      assert_equal VALID_ENDPOINT, created["endpoint"]

      post push_subscriptions_path,
        params: { endpoint: VALID_ENDPOINT, p256dh_key: P256DH_KEY, auth_key: AUTH_KEY },
        as: :json
      assert_response :created
      assert_equal 1, @member.push_subscriptions.count
    end

    get push_subscriptions_path, headers: { "Accept" => "application/json" }
    assert_response :success
    assert_equal [ subscription_id ], JSON.parse(response.body).map { |s| s["id"] }

    # Trigger a mention notification and verify pinned-IP WebPush::PersistentRequest delivery
    # and automatic cleanup when the push service responds 410 Gone.
    sign_in_as @owner
    perform_enqueued_jobs(only: NotifyRecipientsJob) do
      post @discussion_path, params: { message: { body: "<p>Hey #{mention_tag(@member)} check push!</p>" } }
    end
    notification = @member.notifications.sole

    vapid_key = WebPush.generate_key
    with_vapid_keys(public_key: vapid_key.public_key, private_key: vapid_key.private_key) do
      with_stubbed_resolver(PUBLIC_IP) do
        delivered_requests = []
        fake_ok = Net::HTTPCreated.new("1.1", "201", "Created")

        with_fake_web_push_http(delivered_requests, fake_ok) do
          subscription = @member.push_subscriptions.sole
          subscription.notification(**notification.payload.to_h).deliver
        end

        assert_equal 1, delivered_requests.size
        delivery = delivered_requests.first
        assert_equal PUBLIC_IP, delivery[:ipaddr]
        assert_equal false, delivery[:proxy]
        assert_equal "high", delivery[:headers]["urgency"]
        assert_equal "aes128gcm", delivery[:headers]["content-encoding"]
        assert_match(/\Avapid t=.+,k=.+\z/, delivery[:headers]["authorization"])

        # Expired subscription (HTTP 410) triggers invalidation handler in WebPush::Pool.
        invalidated_ids = []
        pool = WebPush::Pool.new(invalid_subscription_handler: ->(id) { invalidated_ids << id })
        fake_gone = Net::HTTPGone.new("1.1", "410", "Gone")
        fake_gone.instance_variable_set(:@body, "")
        fake_gone.instance_variable_set(:@read, true)

        with_fake_web_push_http([], fake_gone, pool_connections: pool.connection) do
          pool.queue(notification.payload.to_h, @member.push_subscriptions)
          pool.shutdown
        end

        assert_equal [ subscription_id ], invalidated_ids
      end
    end

    # Other users cannot delete member's subscription; member can remove it.
    sign_in_as @owner
    delete push_subscription_path(subscription_id), headers: { "Accept" => "application/json" }
    assert_response :not_found

    sign_in_as @member
    delete push_subscription_path(subscription_id), headers: { "Accept" => "application/json" }
    assert_response :no_content
    assert_equal 0, @member.push_subscriptions.count
  end

  private
    def mention_tag(user)
      %(<action-text-attachment sgid="#{user.attachable_sgid}" content-type="application/vnd.actiontext.mention"></action-text-attachment>)
    end

    def with_stubbed_resolver(ip)
      original = WebPush::EndpointResolver.method(:resolve_public_ip)
      WebPush::EndpointResolver.define_singleton_method(:resolve_public_ip) { |_host| ip }
      yield
    ensure
      WebPush::EndpointResolver.define_singleton_method(:resolve_public_ip, original)
    end

    def with_vapid_keys(public_key:, private_key:)
      previous_public = Rails.configuration.x.vapid.public_key
      previous_private = Rails.configuration.x.vapid.private_key
      Rails.configuration.x.vapid.public_key = public_key
      Rails.configuration.x.vapid.private_key = private_key
      yield
    ensure
      Rails.configuration.x.vapid.public_key = previous_public
      Rails.configuration.x.vapid.private_key = previous_private
    end

    def with_fake_web_push_http(captured, response, pool_connections: nil)
      if pool_connections
        original_conn_request = pool_connections.method(:request)
        pool_connections.define_singleton_method(:request) do |http, req|
          captured << { ipaddr: http.ipaddr, proxy: http.proxy?, headers: req.to_hash.transform_values(&:first) }
          response
        end
        yield
      else
        original_request = Net::HTTP.instance_method(:request)
        Net::HTTP.define_method(:request) do |req, body = nil, &block|
          captured << { ipaddr: ipaddr, proxy: proxy?, headers: req.to_hash.transform_values(&:first) }
          response
        end
        yield
      end
    ensure
      if pool_connections && original_conn_request
        pool_connections.define_singleton_method(:request, original_conn_request)
      elsif original_request
        Net::HTTP.define_method(:request, original_request)
      end
    end
end
