describe 'Rails cache store' do
  let(:raw_key) { Rails.cache.__send__(:normalize_key, 'cache-store-spec', {}) }

  after { Rails.cache.delete('cache-store-spec') }

  def raw_value
    Rails.cache.redis.with { |redis| redis.get(raw_key) }
  end

  def write_raw(value)
    Rails.cache.redis.with { |redis| redis.set(raw_key, value) }
  end

  it 'keeps its keys in the namespace from the settings' do
    expect(raw_key).to start_with "#{Settings.rails.cache_namespace}:"
  end

  it 'reads back a job status without Marshal' do
    status = { status: :working, progress: 1, job_class: 'SplitPdfJob', exception: { message: 'x' } }
    Rails.cache.write('cache-store-spec', status, expires_in: 1.minute, version: 'v1')
    expect(raw_value.b).not_to include "\x04\x08".b
    expect(Rails.cache.read('cache-store-spec', version: 'v1')).to eq status
    expect(Rails.cache.read('cache-store-spec', version: 'v2')).to be_nil
  end

  describe 'an entry that someone wrote to Redis' do
    it 'reads a Marshal entry as missing' do
      expect(Marshal).not_to receive(:load)
      write_raw(Marshal.dump(ActiveSupport::Cache::Entry.new({ x: 1 })))
      expect(Rails.cache.read('cache-store-spec')).to be_nil
    end

    it 'reads a Rails 7.1 entry with a Marshal version as missing' do
      version = Marshal.dump('v1')
      expect(Marshal).not_to receive(:load)
      write_raw("\x00\x11".b + [0x02, -1.0, version.bytesize].pack('CEl<') + version + 'x')
      expect(Rails.cache.read('cache-store-spec')).to be_nil
    end

    it 'reads an entry that names a Ruby class as missing' do
      allow(Object).to receive(:const_get).and_call_original
      expect(Object).not_to receive(:const_get).with('Symbol')
      write_raw(MessagePack.pack(MessagePack::ExtensionValue.new(127, MessagePack.pack(%w[Symbol x]))))
      expect(Rails.cache.read('cache-store-spec')).to be_nil
    end
  end
end
