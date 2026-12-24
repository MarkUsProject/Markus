require 'dry/validation'

# Checks the settings before MarkUs starts. Jupyter and the LTI platform get credentials, so their urls must use
# https unless their allow_http is true.
class SettingsContract < Dry::Validation::Contract
  schema do
    required(:jupyter_server).hash do
      required(:hosts).array(:string)
      required(:allow_http).filled(:bool)
    end
    optional(:lti).hash do
      required(:token_endpoint).filled(:string)
      required(:allow_http).filled(:bool)
    end
  end

  def https?(url) = url.strip.downcase.start_with?('https://')

  rule('jupyter_server.hosts').each do
    next if values[:jupyter_server][:allow_http] || https?(value)

    key.failure('must start with https:// (or set jupyter_server.allow_http to true)')
  end

  rule('lti.token_endpoint') do
    next if !key? || values[:lti][:allow_http] || https?(value)

    key.failure('must start with https:// (or set lti.allow_http to true)')
  end
end
