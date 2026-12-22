describe AutotestSetting do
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
