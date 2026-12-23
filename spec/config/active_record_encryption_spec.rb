describe 'Active Record encryption settings' do
  it 'uses the keys from the settings' do
    keys = Settings.rails.active_record_encryption
    expect(ActiveRecord::Encryption.config.primary_key).to eq keys.primary_key
    expect(ActiveRecord::Encryption.config.key_derivation_salt).to eq keys.key_derivation_salt
  end

  it 'turns encryption on' do
    expect(Rails.configuration.x.database_encryption).to be true
  end

  it 'reads values saved before encryption by default' do
    expect(ActiveRecord::Encryption.config.support_unencrypted_data).to be true
  end

  describe 'at boot' do
    let(:prefix) { 'MARKUS__RAILS__ACTIVE_RECORD_ENCRYPTION__' }

    # Boots the app in a new process, because the keys are read once at boot
    def boot(env, code = 'puts Rails.configuration.x.database_encryption')
      Open3.capture2e(env, 'bundle', 'exec', 'rails', 'runner', code)
    end

    it 'fails when the primary key is set and the salt is blank' do
      output, status = boot("#{prefix}KEY_DERIVATION_SALT" => '')
      expect(status).not_to be_success
      expect(output).to include('key_derivation_salt')
    end

    it 'fails when the salt is set and the primary key is blank' do
      output, status = boot("#{prefix}PRIMARY_KEY" => '')
      expect(status).not_to be_success
      expect(output).to include('primary_key')
    end

    it 'turns encryption off when both are blank' do
      output, status = boot("#{prefix}PRIMARY_KEY" => '', "#{prefix}KEY_DERIVATION_SALT" => '')
      expect(status).to be_success
      expect(output.lines.last.strip).to eq 'false'
    end

    it 'stops reading unencrypted values when support_unencrypted_data is false' do
      output, status = boot({ "#{prefix}SUPPORT_UNENCRYPTED_DATA" => 'false' },
                            'puts ActiveRecord::Encryption.config.support_unencrypted_data')
      expect(status).to be_success
      expect(output.lines.last.strip).to eq 'false'
    end
  end
end
