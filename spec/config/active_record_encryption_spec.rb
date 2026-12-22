describe 'Active Record encryption settings' do
  it 'uses the keys from the settings' do
    keys = Settings.rails.active_record_encryption
    expect(ActiveRecord::Encryption.config.primary_key).to eq keys.primary_key
    expect(ActiveRecord::Encryption.config.key_derivation_salt).to eq keys.key_derivation_salt
  end

  it 'turns encryption on' do
    expect(Rails.configuration.x.database_encryption).to be true
  end

  it 'reads values saved before encryption' do
    expect(ActiveRecord::Encryption.config.support_unencrypted_data).to be true
  end
end
