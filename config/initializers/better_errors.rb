# Configuration for the 'better_errors' gem

if Rails.env.development? && defined?(BetterErrors)
  # The error page has a console that runs Ruby code, so it is shown only to local requests (allowed by the gem) and to
  # requests that come through Docker. Set BETTER_ERRORS_ALLOW_IP to a comma-separated list to allow other addresses.
  docker_addresses = ['172.16.0.0/12', '192.168.65.0/24'] # Docker networks, and the Docker Desktop gateway
  host = ENV.fetch('SSH_CLIENT', nil)&.match(/\A([^\s]*)/)&.second
  extra_addresses = ENV.fetch('BETTER_ERRORS_ALLOW_IP', '').split(',').map(&:strip)
  [*docker_addresses, *host, *extra_addresses].each { |ip| BetterErrors::Middleware.allow_ip! ip }
end
