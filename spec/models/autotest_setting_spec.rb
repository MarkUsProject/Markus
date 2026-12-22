describe AutotestSetting do
  describe 'api key encryption' do
    before do
      allow_any_instance_of(AutotestSetting).to receive(:register).and_return('the autotester key')
      allow_any_instance_of(AutotestSetting).to receive(:get_schema).and_return('{}')
    end

    def stored_api_key(setting)
      ActiveRecord::Base.connection.select_value(
        ActiveRecord::Base.sanitize_sql_array(['SELECT api_key FROM autotest_settings WHERE id = ?', setting.id])
      )
    end

    it 'stores the key encrypted' do
      setting = create(:autotest_setting)
      expect(stored_api_key(setting)).not_to include('the autotester key')
    end

    it 'reads the key back' do
      setting = create(:autotest_setting)
      expect(AutotestSetting.find(setting.id).api_key).to eq 'the autotester key'
    end

    it 'reads a key saved before encryption' do
      setting = ActiveRecord::Encryption.without_encryption do
        build(:autotest_setting).tap { |s| s.save!(validate: false) }.tap { |s| s.update_columns(api_key: 'plain') }
      end
      expect(stored_api_key(setting)).to eq 'plain'
      expect(AutotestSetting.find(setting.id).api_key).to eq 'plain'
    end
  end

  describe 'url validation' do
    before do
      allow_any_instance_of(AutotestSetting).to receive(:register).and_return('key')
      allow_any_instance_of(AutotestSetting).to receive(:get_schema).and_return('{}')
    end

    ['http://example.com', 'https://example.com:8080/path', ' https://example.com '].each do |url|
      it "accepts #{url.inspect}" do
        expect(build(:autotest_setting, url: url)).to be_valid
      end
    end

    ['', 'example.com', 'ftp://example.com', 'file:///etc/passwd', 'http://', 'javascript:alert(1)',
     'http://exa mple.com'].each do |url|
      it "rejects #{url.inspect}" do
        expect(build(:autotest_setting, url: url)).not_to be_valid
      end
    end

    it 'does not contact the autotester for an invalid url' do
      expect_any_instance_of(AutotestSetting).not_to receive(:register)
      expect { create(:autotest_setting, url: 'ftp://example.com') }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end
end
