describe 'Integration URL settings' do
  subject(:errors) { Config.validation_contract.call(settings).errors.to_hash }

  let(:settings) do
    Settings.to_hash.deep_merge(jupyter_server: { hosts: hosts, allow_http: jupyter_http },
                                lti: { token_endpoint: token_endpoint, allow_http: lti_http })
  end
  let(:jupyter_http) { false }
  let(:lti_http) { false }
  let(:hosts) { ['https://jupyter.example.com'] }
  let(:token_endpoint) { 'https://canvas.example.com/login/oauth2/token' }
  let(:http_hosts) { ['http://localhost:8888'] }
  let(:http_token_endpoint) { 'http://localhost:3100/login/oauth2/token' }

  it 'accepts https urls' do
    expect(errors).to be_empty
  end

  it 'accepts https urls in upper case, with spaces around them' do
    hosts.replace([' HTTPS://jupyter.example.com '])
    expect(errors).to be_empty
  end

  it 'accepts an empty list of Jupyter hosts' do
    hosts.clear
    expect(errors).to be_empty
  end

  it 'accepts settings without an lti section' do
    settings.delete(:lti)
    expect(errors).to be_empty
  end

  it 'requires lti.allow_http' do
    settings[:lti] = { token_endpoint: token_endpoint }
    expect(errors).to eq(lti: { allow_http: ['is missing'] })
  end

  it 'runs as the SettingsContract class' do
    expect(Config.validation_contract).to be_a SettingsContract
  end

  it 'keeps LTI on https in the production settings' do
    production = YAML.safe_load(ERB.new(Rails.root.join('config/settings/production.yml').read).result)
    expect(production.dig('lti', 'allow_http')).to be false
  end

  context 'with an http Jupyter host' do
    let(:hosts) { ['https://jupyter.example.com', http_hosts.first] }

    it 'names the host and its switch' do
      expect(errors).to eq(jupyter_server: { hosts: { 1 => ['must start with https:// (or set ' \
                                                            'jupyter_server.allow_http to true)'] } })
    end
  end

  context 'with an http token endpoint' do
    let(:token_endpoint) { http_token_endpoint }

    it 'names the token endpoint and its switch' do
      expect(errors).to eq(lti: { token_endpoint: ['must start with https:// (or set lti.allow_http to true)'] })
    end
  end

  context 'when http is allowed for Jupyter alone' do
    let(:jupyter_http) { true }
    let(:hosts) { http_hosts }
    let(:token_endpoint) { http_token_endpoint }

    it 'accepts the http Jupyter host and keeps LTI on https' do
      expect(errors).to eq(lti: { token_endpoint: ['must start with https:// (or set lti.allow_http to true)'] })
    end
  end

  context 'when http is allowed for LTI alone' do
    let(:lti_http) { true }
    let(:hosts) { http_hosts }
    let(:token_endpoint) { http_token_endpoint }

    it 'accepts the http token endpoint and keeps Jupyter on https' do
      expect(errors.keys).to eq [:jupyter_server]
    end
  end

  context 'when http is allowed for both' do
    let(:jupyter_http) { true }
    let(:lti_http) { true }
    let(:hosts) { http_hosts }
    let(:token_endpoint) { http_token_endpoint }

    it 'accepts http urls' do
      expect(errors).to be_empty
    end
  end
end
