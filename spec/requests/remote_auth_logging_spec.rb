describe 'Remote authentication logging' do
  let(:user) { create(:instructor).user }
  let(:headers) { { 'HTTP_X_FORWARDED_USER' => user.user_name } }

  before do
    allow(Settings).to receive(:remote_auth_login_url).and_return('https://sso.example.com')
    get '/main/login_remote_auth'
  end

  # Returns the log entries with the given message written while the block runs
  def entries_with(message, &)
    capture_semantic_logger_events(&).select { |event| event.message == message }
  end

  it 'logs the first request of a remote session once' do
    entries = entries_with(Logging::Messages::REMOTE_USER_AUTHENTICATED) do
      get '/courses', headers: headers
      get '/courses', headers: headers
    end
    expect(entries.map { |e| e.payload.slice(:user_id, :user_name) })
      .to eq([{ user_id: user.id, user_name: user.user_name }])
  end

  it 'logs again when the remote user changes' do
    other = create(:instructor).user
    entries = entries_with(Logging::Messages::REMOTE_USER_AUTHENTICATED) do
      get '/courses', headers: headers
      get '/courses', headers: { 'HTTP_X_FORWARDED_USER' => other.user_name }
    end
    expect(entries.map { |e| e.payload[:user_name] }).to eq([user.user_name, other.user_name])
  end

  it 'logs a warning when the header names an unknown user' do
    entries = entries_with(Logging::Messages::USER_AUTHENTICATION_FAILED) do
      get '/courses', headers: { 'HTTP_X_FORWARDED_USER' => 'nobody' }
    end
    expect(entries.map { |e| [e.level, e.payload[:user_name], e.payload[:details]] })
      .to eq([[:warn, 'nobody', 'Remote user not found']])
  end

  it 'caps a long header' do
    entries = entries_with(Logging::Messages::USER_AUTHENTICATION_FAILED) do
      get '/courses', headers: { 'HTTP_X_FORWARDED_USER' => 'a' * 500 }
    end
    expect(entries.first.payload[:user_name].length).to eq(100)
  end

  it 'logs nothing when the header is missing' do
    entries = entries_with(Logging::Messages::USER_AUTHENTICATION_FAILED) { get '/courses' }
    expect(entries).to be_empty
  end

  it 'logs nothing for a header without a remote session' do
    reset!
    entries = entries_with(Logging::Messages::REMOTE_USER_AUTHENTICATED) { get '/courses', headers: headers }
    expect(entries).to be_empty
  end
end
