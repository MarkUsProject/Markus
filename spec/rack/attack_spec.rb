require 'rack/mock'

# Rack::Attack defaults to Rails.cache, which may be a null store or a shared
# Redis instance that doesn't reliably persist throttle counters in tests.
Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new

describe Rack::Attack do
  let(:user_ip_throttle) { Rack::Attack.configuration.throttles.fetch('login/user+ip') }
  let(:user_throttle) { Rack::Attack.configuration.throttles.fetch('login/user') }
  let(:ip_throttle) { Rack::Attack.configuration.throttles.fetch('login/ip') }
  let(:user_ip_limit) { Settings.rack_attack.login_user_ip_limit }
  let(:user_limit) { Settings.rack_attack.login_user_limit }
  let(:ip_limit) { Settings.rack_attack.login_ip_limit }
  let(:period) { Settings.rack_attack.login_period_seconds.seconds }

  before do
    Rack::Attack.reset!
  end

  after do
    Rack::Attack.reset!
  end

  def login_request(username:, password:, ip:)
    env = Rack::MockRequest.env_for(
      '/',
      method: 'POST',
      input: URI.encode_www_form(user_login: username, user_password: password)
    )
    env['REMOTE_ADDR'] = ip
    Rack::Attack::Request.new(env)
  end

  describe 'configuration' do
    it 'uses the configured limits and period' do
      expect(user_ip_throttle.limit).to eq(user_ip_limit)
      expect(user_throttle.limit).to eq(user_limit)
      expect(ip_throttle.limit).to eq(ip_limit)

      [user_ip_throttle, user_throttle, ip_throttle].each do |throttle|
        expect(throttle.period).to eq(period)
      end
    end

    it 'enables Rack::Attack when the setting is true' do
      allow(Settings.rack_attack).to receive(:enabled).and_return(true)
      expect(Rack::Attack).to receive(:enabled=).with(true)
      load Rails.root.join('config/initializers/rack_attack.rb').to_s
    end

    it 'disables Rack::Attack when the setting is false' do
      allow(Settings.rack_attack).to receive(:enabled).and_return(false)
      expect(Rack::Attack).to receive(:enabled=).with(false)
      load Rails.root.join('config/initializers/rack_attack.rb').to_s
    end
  end

  describe 'login/user+ip throttle' do
    it 'throttles the login attempt after the configured limit' do
      results = Array.new(user_ip_limit + 1) do
        user_ip_throttle.matched_by?(
          login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.10')
        )
      end

      expect(results).to eq(([false] * user_ip_limit) + [true])
    end

    it 'does not share the limit across different IP addresses' do
      user_ip_limit.times do
        user_ip_throttle.matched_by?(
          login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.10')
        )
      end

      result = user_ip_throttle.matched_by?(
        login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.11')
      )

      expect(result).to be(false)
    end

    it 'does not share the limit across different usernames' do
      user_ip_limit.times do
        user_ip_throttle.matched_by?(
          login_request(username: 'FirstUser', password: 'wrong', ip: '203.0.113.10')
        )
      end

      result = user_ip_throttle.matched_by?(
        login_request(username: 'SecondUser', password: 'wrong', ip: '203.0.113.10')
      )

      expect(result).to be(false)
    end
  end

  describe 'login/user throttle' do
    it 'throttles the login attempt after the configured limit' do
      results = Array.new(user_limit + 1) do
        user_throttle.matched_by?(
          login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.10')
        )
      end

      expect(results).to eq(([false] * user_limit) + [true])
    end

    it 'shares the limit across different IP addresses for the same username' do
      user_limit.times do
        user_throttle.matched_by?(
          login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.10')
        )
      end

      result = user_throttle.matched_by?(
        login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.11')
      )

      expect(result).to be(true)
    end

    it 'does not share the limit across different usernames' do
      user_limit.times do
        user_throttle.matched_by?(
          login_request(username: 'FirstUser', password: 'wrong', ip: '203.0.113.10')
        )
      end

      result = user_throttle.matched_by?(
        login_request(username: 'SecondUser', password: 'wrong', ip: '203.0.113.10')
      )

      expect(result).to be(false)
    end

    it 'does not share the limit across usernames that differ only by case' do
      user_limit.times do
        user_throttle.matched_by?(
          login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.10')
        )
      end

      result = user_throttle.matched_by?(
        login_request(username: 'testuser', password: 'wrong', ip: '203.0.113.10')
      )

      expect(result).to be(false)
    end
  end

  describe 'login/ip throttle' do
    it 'throttles the login attempt after the configured limit' do
      results = Array.new(ip_limit + 1) do |i|
        ip_throttle.matched_by?(
          login_request(username: "User#{i}", password: 'wrong', ip: '203.0.113.10')
        )
      end

      expect(results).to eq(([false] * ip_limit) + [true])
    end

    it 'shares the limit across different usernames from the same IP' do
      ip_limit.times do |i|
        ip_throttle.matched_by?(
          login_request(username: "User#{i}", password: 'wrong', ip: '203.0.113.10')
        )
      end

      result = ip_throttle.matched_by?(
        login_request(username: 'AnotherUser', password: 'wrong', ip: '203.0.113.10')
      )

      expect(result).to be(true)
    end

    it 'does not share the limit across different IP addresses' do
      ip_limit.times do |i|
        ip_throttle.matched_by?(
          login_request(username: "User#{i}", password: 'wrong', ip: '203.0.113.10')
        )
      end

      result = ip_throttle.matched_by?(
        login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.11')
      )

      expect(result).to be(false)
    end
  end

  describe 'throttled response' do
    include ActiveSupport::Testing::TimeHelpers

    around do |example|
      original_enabled = Rack::Attack.enabled
      Rack::Attack.enabled = true
      # Keep all requests in the same fixed throttle window so the test does
      # not fail when it happens to straddle a period boundary.
      freeze_time { example.run }
    ensure
      Rack::Attack.enabled = original_enabled
    end

    it 'renders the login page with an error after the limit is reached' do
      app = Rack::MockRequest.new(Rails.application)
      params = { user_login: 'TestUser', user_password: 'wrong' }

      user_ip_limit.times do
        app.post('/', params: params, 'REMOTE_ADDR' => '203.0.113.10')
      end

      response = app.post('/', params: params, 'REMOTE_ADDR' => '203.0.113.10')

      expect(response.status).to eq(429)
      expect(response.body).to include(I18n.t('main.login_limit_reached'))
      expect(response.body).to include('local-login-form')
    end
  end

  describe 'login request validation' do
    it 'does not throttle login POSTs with blank credentials' do
      expect(user_ip_throttle.matched_by?(
               login_request(username: '  ', password: '', ip: '203.0.113.10')
             )).to be(false)

      expect(user_throttle.matched_by?(
               login_request(username: '  ', password: '', ip: '203.0.113.10')
             )).to be(false)

      expect(ip_throttle.matched_by?(
               login_request(username: '  ', password: '', ip: '203.0.113.10')
             )).to be(false)
    end
  end
end
