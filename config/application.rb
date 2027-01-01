require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

# This environment variable is used in server-side git hooks to determine whether the change
# is being sent locally (from MarkUs itself) or remotely (from a user accessing git over ssh or https).
ENV['SKIP_LOCAL_GIT_HOOKS'] = 'true'

# Settings in config/environments/* take precedence over those specified here.
# Application configuration can go into files in config/initializers
# -- all .rb files in that directory are automatically loaded after loading
# the framework and any gems in your application.
module Markus
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[jupyter-notebook repo tasks])

    # Change the format of the cache entry.
    #
    # Changing this default means that all new cache entries added to the cache
    # will have a different format that is not supported by Rails 7.0
    # applications.
    #
    # Only change this value after your application is fully deployed to Rails 7.1
    # and you have no plans to rollback.
    config.active_support.cache_format_version = 7.1

    # Use json serializer for cookies
    config.action_dispatch.cookies_serializer = :json

    # MarkUs does not generate image variants, so Active Storage does not need the image_processing gem
    config.active_storage.variant_processor = :disabled

    # Do not add autoload paths to load path.
    config.add_autoload_paths_to_load_path = false

    # Add contracts directory to autoload paths
    config.autoload_paths << Rails.root.join('app/contracts')

    # Use RSpec as test framework
    config.generators do |g|
      g.test_framework :rspec
    end

    # Ensure form_with calls generate remote forms by
    config.action_view.form_with_generates_remote_forms = true

    # Flash keys used by the responders gem's FlashResponder
    config.responders.flash_keys = [:success, :error]

    # Set conservative Regexp.timeout (Rails default is 1s)
    Regexp.timeout = 10

    # Settings below are configurable

    config.time_zone = Settings.rails.time_zone

    config.active_job.queue_adapter = Settings.rails.active_job.queue_adapter.to_sym

    Rails.application.config.session_store(
      Settings.rails.session_store.type.to_sym,
      key: Settings.rails.session_store.args.key,
      path: Settings.rails.session_store.args.path,
      expire_after: Settings.rails.session_store.args.expire_after.days,
      secure: Settings.rails.session_store.args.secure,
      same_site: Settings.rails.session_store.args.same_site.to_sym
    )

    config.action_mailer.delivery_method = Settings.rails.action_mailer.delivery_method.to_sym
    config.action_mailer.smtp_settings = Settings.rails.action_mailer.smtp_settings.to_h
    config.action_mailer.sendmail_settings = Settings.rails.action_mailer.sendmail_settings.to_h
    config.action_mailer.file_settings = Settings.rails.action_mailer.file_settings.to_h
    config.action_mailer.default_url_options = Settings.rails.action_mailer.default_url_options.to_h
    config.action_mailer.asset_host = Settings.rails.action_mailer.asset_host
    config.action_mailer.perform_deliveries = Settings.rails.action_mailer.perform_deliveries
    deliver_later_queue = Settings.rails.action_mailer.deliver_later_queue_name || Settings.queues.default
    config.action_mailer.deliver_later_queue_name = deliver_later_queue

    config.active_support.deprecation = Settings.rails.active_support.deprecation.to_sym

    config.cache_classes = Settings.rails.cache_classes

    config.eager_load = Settings.rails.eager_load

    config.consider_all_requests_local = Settings.rails.consider_all_requests_local

    config.log_level = Settings.rails.log_level

    config.assets.prefix = Settings.rails.assets.prefix

    config.force_ssl = Settings.rails.force_ssl

    # Keys for encrypting secrets in the database, such as autotester API keys. Without them, those secrets stay in
    # plain text (see config/initializers/active_record_encryption.rb).
    encryption_keys = Settings.rails.active_record_encryption
    keys_set = [encryption_keys.primary_key, encryption_keys.key_derivation_salt].map(&:present?)
    if keys_set.uniq.size > 1
      raise 'Set both rails.active_record_encryption.primary_key and ' \
            'rails.active_record_encryption.key_derivation_salt, or leave both blank'
    end
    config.x.database_encryption = keys_set.all?
    if config.x.database_encryption
      config.active_record.encryption.primary_key = encryption_keys.primary_key.to_s
      config.active_record.encryption.deterministic_key = encryption_keys.deterministic_key&.to_s
      config.active_record.encryption.key_derivation_salt = encryption_keys.key_derivation_salt.to_s
    end
    # When true, secrets saved before encryption was set up still read
    config.active_record.encryption.support_unencrypted_data = encryption_keys.support_unencrypted_data

    # The rails_performance engine reads these in its own initializers (to decide whether to
    # add its middleware, metrics subscriber, etc.), so they must be set before those run.
    config.before_initialize do
      RailsPerformance.enabled = Settings.rails_performance.enabled
      RailsPerformance.duration = Settings.rails_performance.duration.minutes if Settings.rails_performance.duration
    end

    # The settings above are required
    # The settings below may optionally be set depending on the current environment

    if Settings.rails.cache_store == 'redis_cache_store'
      # The namespace keeps entries written in the old Marshal format out of reach until they expire
      require_relative 'message_pack_cache_coder'
      config.cache_store = Settings.rails.cache_store.to_sym,
                           { url: Settings.redis.url,
                             namespace: Settings.rails.cache_namespace,
                             coder: MessagePackCacheCoder }
    else
      config.cache_store = Settings.rails.cache_store&.to_sym
    end

    config.action_controller.perform_caching = Settings.rails.action_controller&.perform_caching
    config.action_controller.default_url_options = Settings.rails.action_controller&.default_url_options.to_h

    config.hosts.push(*Settings.rails.hosts)

    config.active_record.schema_format = :sql

    if Settings.exception_notification.enabled
      config.middleware.use ExceptionNotification::Rack,
                            email: {
                              email_prefix: Settings.exception_notification.email_prefix,
                              sender_address: %("#{Settings.exception_notification.sender_display_name}"
                                              <#{Settings.exception_notification.sender}>),
                              exception_recipients: Settings.exception_notification.recipients
                            },
                            error_grouping: true
    end

    config.action_cable.url = "#{config.relative_url_root}/cable"

    config.action_cable.allowed_request_origins = Settings.rails.action_cable.web_socket_allowed_request_origins

    config.rmd_convert_enabled = Settings.rmd_convert_enabled
    config.nbconvert_enabled = Settings.nbconvert_enabled
    config.python = Settings.python || 'python3'

    # TODO: review initializers 01 and 02
    # TODO review markus custom config format
    # TODO handle namespaces properly for app/lib
    # TODO migrate all javascript to webpack
    # TODO try precompiled assets in production
    # TODO database pool connections and unicorn workers
  end
end

require_relative 'logging'
