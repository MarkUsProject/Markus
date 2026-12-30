class ApplicationJob < ActiveJob::Base
  include ActiveJob::Status
  include Bullet::ActiveJob if Rails.env.development?

  queue_as queue_name

  def self.on_complete_js(_status)
    '() => {}'
  end

  def self.on_success_js(_status)
    '() => {}'
  end

  def self.on_failure_js(_status)
    '() => {}'
  end

  def self.show_status(status)
    I18n.t('poll_job.working_message', progress: status[:progress], total: status[:total])
  end

  def self.completed_message(_status)
    I18n.t('poll_job.completed')
  end

  # Declares that this job accesses many repositories, so that resources held by closed repositories are
  # released periodically while it runs (see Repository::AbstractRepository.bulk_access).
  def self.accesses_repositories_in_bulk
    around_perform do |_job, block|
      Repository.get_class.bulk_access(&block)
    end
  end

  # The job class is kept as a name, never as a live class, because the status lives in the cache.
  # The user who started the job is the only one who may read its status (see JobMessagesController).
  before_enqueue do |job|
    self.status.update({ job_class: job.class.name, user_id: Current.user&.id }, force: true)
  end

  # The job class named in a job status, or nil when it does not name an ApplicationJob subclass
  def self.from_status(status)
    name = status[:job_class]
    name = name.name if name.is_a?(Module)
    return unless name.is_a?(String) && name.match?(/\A[A-Z]\w*(::[A-Z]\w*)*\z/)

    klass = name.safe_constantize
    klass if klass.is_a?(Class) && klass <= ApplicationJob
  end

  def self.queue_name
    Settings.queues[self.name.underscore] || Settings.queues.default
  end
end
