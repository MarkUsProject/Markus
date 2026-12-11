describe 'Login session' do
  let(:instructor) { create(:instructor) }

  def log_in(user_name: instructor.user_name, password: 'a')
    post '/', params: { user_login: user_name, user_password: password }
  end

  it 'starts a new session on login' do
    get '/'
    old_id = session.id.public_id
    log_in
    expect(session.id.public_id).not_to eq old_id
  end

  it 'keeps the session when the password check fails' do
    get '/'
    old_id = session.id.public_id
    log_in(password: '')
    expect(session.id.public_id).to eq old_id
  end

  it 'keeps the session when the user is unknown' do
    get '/'
    old_id = session.id.public_id
    log_in(user_name: 'unknown_user')
    expect(session.id.public_id).to eq old_id
  end

  it 'redirects to the page requested before login' do
    get '/courses'
    log_in
    expect(response).to redirect_to('/courses')
  end

  it 'starts a new session when a remote login begins' do
    get '/'
    old_id = session.id.public_id
    get '/main/login_remote_auth'
    expect(session.id.public_id).not_to eq old_id
  end
end
