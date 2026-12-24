# rubocop:disable Layout/LineLength, Lint/RedundantCopDisableDirective
# == Schema Information
#
# Table name: autotest_settings
#
#  id         :bigint           not null, primary key
#  api_key    :string           not null
#  schema     :string           not null
#  url        :string           not null
#  created_at :datetime
#  updated_at :datetime
#
# rubocop:enable Layout/LineLength, Lint/RedundantCopDisableDirective
class AutotestSetting < ApplicationRecord
  include AutomatedTestsHelper::AutotestApi

  # MarkUs sends this key to the autotester, so it is encrypted rather than hashed. Without encryption keys it stays
  # in plain text, so that a server upgraded before it sets the keys keeps working.
  encrypts :api_key if Rails.configuration.x.database_encryption

  validate :url_host_is_allowed, on: :create, if: -> { url.present? && Settings.autotest.domains.present? }
  validates :url, presence: true
  validate :url_is_http, if: -> { url.present? }
  validate :url_is_https, on: :create, if: -> { url.present? && !Settings.autotest.allow_http }
  before_create :register_autotester

  private

  # The API key is sent to this URL, so it must be a web address with a host
  def url_is_http
    uri = URI.parse(url.strip)
    errors.add(:url, :invalid) unless uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    errors.add(:url, :invalid)
  end

  # The rule is for new urls alone, so that autotesters saved before it keep working
  def url_is_https
    errors.add(:url, :https_required) unless URI.parse(url.strip).is_a?(URI::HTTPS)
  rescue URI::InvalidURIError
    nil # url_is_http reports it
  end

  def register_autotester
    self.api_key = register(self.url)
    self.schema = get_schema(self)
  end

  # The API key is sent to this host, so it must be on the autotest.domains list when the list is set.
  # The rule is for new urls alone, so that autotesters saved before the list keep working.
  def url_host_is_allowed
    domains = Settings.autotest.domains.map(&:downcase)
    host = URI.parse(url.strip).hostname&.downcase
    errors.add(:url, :host_not_allowed, hosts: domains.join(', ')) unless domains.include?(host)
  rescue URI::InvalidURIError
    nil # url_is_http reports it
  end
end
