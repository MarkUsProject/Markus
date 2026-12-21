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
end
