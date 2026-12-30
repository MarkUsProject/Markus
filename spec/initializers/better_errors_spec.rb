describe 'better_errors initializer' do
  subject(:allowed) do
    [].tap do |ips|
      stub_const('BetterErrors::Middleware', Class.new { define_singleton_method(:allow_ip!) { |ip| ips << ip } })
      load Rails.root.join('config/initializers/better_errors.rb')
    end
  end

  before { allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new('development')) }

  # The given addresses that the initializer allows
  def allowed_from(addresses)
    addresses.select { |address| allowed.any? { |ip| IPAddr.new(ip).include?(address) } }
  end

  it 'allows requests that come through Docker' do
    expect(allowed_from(%w[172.19.0.1 192.168.65.1])).to eq %w[172.19.0.1 192.168.65.1]
  end

  it 'does not allow other addresses' do
    expect(allowed_from(%w[8.8.8.8 10.0.0.5 192.168.1.20])).to be_empty
  end

  it 'allows the addresses in BETTER_ERRORS_ALLOW_IP' do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with('BETTER_ERRORS_ALLOW_IP', '').and_return('10.0.0.0/8, 192.168.1.20')
    expect(allowed_from(%w[10.0.0.5 192.168.1.20 8.8.8.8])).to eq %w[10.0.0.5 192.168.1.20]
  end
end
