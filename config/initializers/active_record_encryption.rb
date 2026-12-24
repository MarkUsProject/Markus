# Warn at each start while the keys for encrypting secrets in the database are missing
Rails.application.config.after_initialize do
  unless Rails.configuration.x.database_encryption
    Rails.logger.warn(Logging::Messages::ENCRYPTION_KEYS_MISSING, setting: 'rails.active_record_encryption')
  end
end
