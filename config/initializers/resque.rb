require 'resque/server'
require 'resque-scheduler'
require 'resque/scheduler/server'

if Rails.env.test?
  worker_id = ENV.fetch('TEST_ENV_NUMBER', '')
  Resque.redis = Redis::Namespace.new("test#{worker_id}", redis: Redis.new(url: Settings.redis.url))
else
  Resque.redis = Settings.redis.url
end

# Resque.logger is only used by Resque itself, to log what each worker is doing (for example, a worker logs
# "Checking <queue>" at the debug level every few seconds while it waits for jobs). Before rails_semantic_logger
# replaced it, it wrote nothing. Only write Resque's own warnings and errors. This does not affect the entries
# logged by the jobs, which use their own loggers.
Resque.logger.level = :warn

# Modify Resque::Server class to add (manual) authentication. The server is mounted whether or not the scheduler
# starts, so the guard is set up in every case.
Rails.application.config.after_initialize do
  Resque::Server.class_eval do
    include SessionHandler

    set :host_authorization, { permitted_hosts: Settings.resque.permitted_hosts }

    before do
      unless real_user&.admin_user?
        halt 403, I18n.t(:forbidden)
      end
    end
  end
end

unless ENV['NO_INIT_SCHEDULER']
  Resque.schedule = Settings.resque_scheduler.to_h.deep_stringify_keys
  Resque::Scheduler.dynamic = true
end
