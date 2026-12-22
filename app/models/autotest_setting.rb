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

  validates :url, presence: true
  validate :url_is_http, if: -> { url.present? }
  before_create :register_autotester

  private

  # The API key is sent to this URL, so it must be a web address with a host
  def url_is_http
    uri = URI.parse(url.strip)
    errors.add(:url, :invalid) unless uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    errors.add(:url, :invalid)
  end

  def register_autotester
    self.api_key = register(self.url)
    self.schema = get_schema(self)
  end
end
