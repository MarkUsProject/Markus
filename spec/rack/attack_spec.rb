require 'rack/mock'

describe Rack::Attack do
  let(:user_ip_throttle) { Rack::Attack.configuration.throttles.fetch('login/user+ip') }
  let(:user_throttle) { Rack::Attack.configuration.throttles.fetch('login/user') }
  let(:ip_throttle) { Rack::Attack.configuration.throttles.fetch('login/ip') }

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

  describe 'login/user+ip throttle' do
    it 'throttles the sixth login attempt for the same username and IP' do
      results = Array.new(6) do
        user_ip_throttle.matched_by?(
          login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.10')
        )
      end

      expect(results).to eq([false, false, false, false, false, true])
    end

    it 'does not share the limit across different IP addresses' do
      5.times do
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
      5.times do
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
    it 'throttles the sixteenth login attempt for the same username' do
      results = Array.new(16) do
        user_throttle.matched_by?(
          login_request(username: 'TestUser', password: 'wrong', ip: '203.0.113.10')
        )
      end

      expect(results).to eq(([false] * 15) + [true])
    end

    it 'shares the limit across different IP addresses for the same username' do
      15.times do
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
      15.times do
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
      15.times do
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
    it 'throttles the 301st login attempt from the same IP' do
      results = Array.new(301) do |i|
        ip_throttle.matched_by?(
          login_request(username: "User#{i}", password: 'wrong', ip: '203.0.113.10')
        )
      end

      expect(results).to eq(([false] * 300) + [true])
    end

    it 'shares the limit across different usernames from the same IP' do
      300.times do |i|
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
      300.times do |i|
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
