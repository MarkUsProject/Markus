describe AutotestUser do
  describe '#reset_api_key' do
    let(:user) { create(:autotest_user) }

    # MarkUs sends this key to the autotester, so it stays readable next to its digest
    it 'keeps the token readable and stores its digest' do
      token = user.reset_api_key
      expect(user.reload.attributes.slice('api_key', 'api_key_digest'))
        .to eq('api_key' => token, 'api_key_digest' => Digest::SHA256.hexdigest(token))
    end

    it 'makes a new key when the digest is missing' do
      server_user = AutotestUser.find_or_create
      server_user.update!(api_key_digest: nil)
      expect(AutotestUser.find_or_create.api_key_digest).to eq User.api_key_digest(server_user.reload.api_key)
    end

    it 'gives a readable key that finds this user by its digest' do
      server_user = AutotestUser.find_or_create
      expect(User.find_by(api_key_digest: User.api_key_digest(server_user.api_key))).to eq server_user
    end
  end
end
