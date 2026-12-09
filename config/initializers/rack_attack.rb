module Rack
  class Attack
    self.throttle_discriminator_normalizer = ->(discriminator) { discriminator.to_s.strip }
    self.enabled = Settings.rack_attack.enabled

    self.throttled_responder = ->(request) do
      login_env = request.env.dup
      login_env['REQUEST_METHOD'] = 'GET'
      login_env['PATH_INFO'] = '/'
      login_env['QUERY_STRING'] = ''
      ActionDispatch::Request.new(login_env).flash.now[:error] = I18n.t('main.login_limit_reached')

      _status, headers, body = Rails.application.routes.call(login_env)

      [429, headers, body]
    end

    # Throttle login POST requests by both username and IP address.
    #
    # Rack::Attack combines this throttle name, the current period, and the
    # discriminator returned below when building its cache key.
    #
    throttle('login/user+ip',
             limit: Settings.rack_attack.login_user_ip_limit,
             period: Settings.rack_attack.login_period_seconds.seconds) do |request|
      if login_request?(request)
        "#{request.ip}:#{request.params['user_login'].to_s.strip}"
      end
    end

    # Throttle login POST requests by username alone.
    #
    # This provides an additional layer of protection against repeated login
    # attempts targeting a specific account, regardless of the IP address
    # used to make the requests.
    #
    # Rack::Attack combines this throttle name, the current period, and the
    # username returned below when building its cache key.
    #
    throttle('login/user',
             limit: Settings.rack_attack.login_user_limit,
             period: Settings.rack_attack.login_period_seconds.seconds) do |request|
      if login_request?(request)
        request.params['user_login'].to_s.strip
      end
    end

    # Throttle login POST requests by IP address alone.
    #
    # This provides an additional layer of protection against excessive login
    # requests originating from a single IP address, while allowing a higher
    # request limit to accommodate multiple faculty members sharing the same
    # university network.
    #
    # Rack::Attack combines this throttle name, the current period, and the
    # IP address returned below when building its cache key.
    #
    throttle('login/ip',
             limit: Settings.rack_attack.login_ip_limit,
             period: Settings.rack_attack.login_period_seconds.seconds) do |request|
      if login_request?(request)
        request.ip
      end
    end

    def self.login_request?(request)
      request.post? &&
        request.path_info == '/' &&
        request.params['user_login'].to_s.strip.present? &&
        request.params['user_password'].to_s.present?
    end
  end
end
