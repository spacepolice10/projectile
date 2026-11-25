require "active_support/core_ext/integer/time"
require "uri"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # ONCE and Kamal terminate TLS at the proxy. ONCE sets DISABLE_SSL for HTTP installs.
  ssl_enabled = ENV["DISABLE_SSL"] != "true"
  config.assume_ssl = ssl_enabled
  config.force_ssl = ssl_enabled
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  config.cache_store = :solid_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  config.active_job.queue_adapter = :solid_queue
  config.solid_queue.connects_to = { database: { writing: :queue } }

  # ONCE supplies the public URL, and Kamal derives it from its proxy hostname.
  if (base_url = ENV["BASE_URL"].presence)
    url = URI.parse(base_url)
    unless url.is_a?(URI::HTTP) && url.host.present?
      raise ArgumentError, "BASE_URL must be an absolute HTTP or HTTPS URL"
    end

    config.action_mailer.default_url_options = { host: url.host, protocol: url.scheme, port: url.port }
    config.hosts << url.host
    config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
  end

  smtp_address = ENV["SMTP_ADDRESS"].presence
  if smtp_address && ENV["MAILER_FROM_ADDRESS"].present?
    smtp_credentials = ENV["RAILS_MASTER_KEY"].present? ? Rails.application.credentials.smtp || {} : {}
    smtp_port = Integer(ENV["SMTP_PORT"].presence || 587)
    smtp_username = ENV["SMTP_USERNAME"].presence || smtp_credentials[:user_name]

    config.action_mailer.raise_delivery_errors = true
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.smtp_settings = {
      address: smtp_address,
      port: smtp_port,
      domain: ENV["SMTP_DOMAIN"].presence,
      user_name: smtp_username,
      password: ENV["SMTP_PASSWORD"].presence || smtp_credentials[:password],
      authentication: (:plain if smtp_username),
      ssl: smtp_port == 465,
      enable_starttls_auto: smtp_port != 465
    }.compact
  else
    config.action_mailer.perform_deliveries = false
  end

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]
end
