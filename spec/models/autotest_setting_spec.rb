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

    context 'when http is not allowed for the autotester' do
      before { allow(Settings.autotest).to receive(:allow_http).and_return(false) }

      it 'rejects a new http url' do
        expect(build(:autotest_setting, url: 'http://example.com')).not_to be_valid
      end

      it 'accepts a new https url' do
        expect(build(:autotest_setting, url: 'https://example.com')).to be_valid
      end

      it 'keeps an http url saved before the rule working' do
        setting = build(:autotest_setting, url: 'http://example.com').tap { |s| s.save!(validate: false) }
        expect(AutotestSetting.find_or_create_by!(url: 'http://example.com')).to eq setting
      end

      it 'names https and the setting that allows http in the error' do
        setting = build(:autotest_setting, url: 'http://example.com').tap(&:validate)
        expect(setting.errors[:url]).to contain_exactly(include('https://').and(include('autotest.allow_http')))
      end

      it 'accepts an https url in upper case' do
        expect(build(:autotest_setting, url: 'HTTPS://example.com')).to be_valid
      end
    end

    context 'when http is allowed for the autotester' do
      before { allow(Settings.autotest).to receive(:allow_http).and_return(true) }

      it 'accepts a new http url' do
        expect(build(:autotest_setting, url: 'http://example.com')).to be_valid
      end
    end

    context 'when the autotest domains are set' do
      before { allow(Settings.autotest).to receive(:domains).and_return(%w[autotest.example.com]) }

      it 'accepts a url on a listed host' do
        expect(build(:autotest_setting, url: 'https://autotest.example.com:5000')).to be_valid
      end

      it 'accepts a listed host in any case' do
        expect(build(:autotest_setting, url: 'https://AutoTest.Example.com')).to be_valid
      end

      it 'rejects a url on another host and names the listed hosts' do
        setting = build(:autotest_setting, url: 'https://evil.example.com').tap(&:validate)
        expect(setting.errors[:url]).to contain_exactly(include('autotest.example.com'))
      end

      it 'rejects a url that hides another host after a user name' do
        expect(build(:autotest_setting, url: 'https://autotest.example.com@evil.example.com')).not_to be_valid
      end

      it 'does not send the API key to a host off the list' do
        expect_any_instance_of(AutotestSetting).not_to receive(:register)
        expect { create(:autotest_setting, url: 'https://evil.example.com') }.to raise_error(ActiveRecord::RecordInvalid)
      end

      it 'accepts a listed IPv6 address' do
        allow(Settings.autotest).to receive(:domains).and_return(%w[::1])
        expect(build(:autotest_setting, url: 'https://[::1]:5000')).to be_valid
      end

      it 'keeps a url saved before the list working' do
        setting = build(:autotest_setting, url: 'https://old.example.com').tap { |s| s.save!(validate: false) }
        expect(AutotestSetting.find_or_create_by!(url: 'https://old.example.com')).to eq setting
      end
    end

    context 'when the autotest domains are empty' do
      before { allow(Settings.autotest).to receive(:domains).and_return([]) }

      it 'accepts any host' do
        expect(build(:autotest_setting, url: 'https://any.example.com')).to be_valid
      end
    end

    it 'does not contact the autotester for an invalid url' do
      expect_any_instance_of(AutotestSetting).not_to receive(:register)
      expect { create(:autotest_setting, url: 'ftp://example.com') }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end
end
