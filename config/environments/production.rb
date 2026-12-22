Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false

  # Most hosts (Render, Fly) terminate SSL in front of the app.
  config.assume_ssl = true
  config.force_ssl = true
  # Render's health check calls /up over plain HTTP, so don't redirect it.
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  config.log_tags = [ :request_id ]
  config.logger = ActiveSupport::TaggedLogging.logger(STDOUT)
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  config.active_support.report_deprecations = false
  config.active_record.dump_schema_after_migration = false

  config.action_mailer.default_url_options = { host: ENV.fetch("APP_HOST", "example.com") }

  # Jobs are stored in Postgres, so a reminder scheduled for Friday survives the
  # free instance sleeping and is sent once it wakes up.
  config.active_job.queue_adapter = :solid_queue

  # One small instance, so an in-memory cache (used by login rate limiting) is enough.
  config.cache_store = :memory_store

  # Render's free plan blocks outbound SMTP ports. Without SMTP settings the
  # reminder emails are still built and logged, just not sent.
  config.action_mailer.perform_deliveries = ENV["SMTP_ADDRESS"].present?

  # SMTP credentials come from Infisical as environment variables at deploy time.
  # SECRET_KEY_BASE is read from the environment by Rails itself.
  if ENV["SMTP_ADDRESS"].present?
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.smtp_settings = {
      address: ENV["SMTP_ADDRESS"],
      port: ENV.fetch("SMTP_PORT", 587).to_i,
      user_name: ENV["SMTP_USERNAME"],
      password: ENV["SMTP_PASSWORD"],
      authentication: :plain,
      enable_starttls_auto: true
    }
  end
end
