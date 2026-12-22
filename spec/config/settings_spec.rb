describe 'config/settings.yml' do
  let(:base) { YAML.safe_load(ERB.new(Rails.root.join('config/settings.yml').read).result, aliases: true)['rails'] }

  it 'sends traffic over https by default' do
    expect(base['force_ssl']).to be true
  end

  it 'marks the session cookie secure by default' do
    expect(base.dig('session_store', 'args', 'secure')).to be true
  end

  it 'turns both off for the test environment' do
    expect([Settings.rails.force_ssl, Settings.rails.session_store.args.secure]).to eq [false, false]
  end
end
