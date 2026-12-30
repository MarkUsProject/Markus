describe 'API key authentication' do
  let(:course) { create(:course) }
  let(:instructor) { create(:instructor, course: course) }

  def get_roles(token)
    get "/api/courses/#{course.id}/roles.json", headers: { 'Authorization' => "MarkUsAuth #{token}" }
  end

  it 'accepts the token from a reset' do
    get_roles(instructor.user.reset_api_key)
    expect(response).to have_http_status(:ok)
  end

  it 'refuses what the database holds as a token' do
    instructor.user.reset_api_key
    stored = instructor.user.reload.attributes.values_at('api_key', 'api_key_digest').compact
    expect(stored).not_to be_empty
    stored.each do |value|
      get_roles(value)
      expect(response).to have_http_status(:forbidden)
    end
  end

  it 'refuses a wrong token' do
    instructor.user.reset_api_key
    get_roles(SecureRandom.hex(32))
    expect(response).to have_http_status(:forbidden)
  end

  it 'refuses an empty token' do
    get_roles('')
    expect(response).to have_http_status(:forbidden)
  end

  it 'accepts a key made before keys were hashed' do
    old_key = Digest::SHA256.base64digest('an old key')
    instructor.user.update!(api_key_digest: Digest::SHA256.hexdigest(old_key))
    get_roles(old_key)
    expect(response).to have_http_status(:ok)
  end

  describe 'the settings page' do
    before { post '/', params: { user_login: instructor.user_name, user_password: 'a' } }

    it 'shows the new token after a reset' do
      get '/users/settings'
      csrf_token = response.body[/<meta name="csrf-token" content="([^"]+)"/, 1]
      post '/users/reset_api_key', xhr: true, headers: { 'X-CSRF-Token' => csrf_token }
      token = response.body[/\h{64}/]
      expect(Digest::SHA256.hexdigest(token.to_s)).to eq instructor.user.reload.api_key_digest
    end

    it 'shows neither the token nor its digest later' do
      instructor.user.reset_api_key
      get '/users/settings'
      expect(response.body).not_to include(instructor.user.reload.api_key_digest)
      expect(response.body).to include(I18n.t('users.api_key.hidden'))
    end
  end
end
