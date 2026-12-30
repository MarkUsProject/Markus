require 'active_support/message_pack'

# Reads and writes cache entries as plain MessagePack, so that bytes read from Redis never reach Marshal.load or
# name a Ruby class to load. The coders that ship with Rails fall back to Marshal for older entries.
module MessagePackCacheCoder
  module_function

  def dump(entry)
    ActiveSupport::MessagePack.dump([entry.value, entry.expires_at, entry.version])
  end

  def load(payload)
    value, expires_at, version = ActiveSupport::MessagePack.load(payload)
    ActiveSupport::Cache::Entry.new(value, expires_at: expires_at, version: version)
  rescue StandardError => e
    # The cache store reads an entry that raises this as missing
    raise ActiveSupport::Cache::DeserializationError, e.message
  end
end
