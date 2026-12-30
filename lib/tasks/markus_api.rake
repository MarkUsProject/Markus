namespace :markus do
  desc 'Resets the API key for Instructors and TAs'
  task(reset_api_keys: :environment) do
    print('Resetting API keys for Instructors and TAs...')
    users = Ta.all + Instructor.all
    users.each do |user|
      unless user.api_key_digest.nil?
        user.reset_api_key
      end
    end
    puts(' done!')
  end

  desc 'Encrypts the autotester API keys saved before encryption was set up'
  task(encrypt_autotest_keys: :environment) do
    abort('Set rails.active_record_encryption first (see the configuration docs)') unless
      Rails.configuration.x.database_encryption
    AutotestSetting.find_each(&:encrypt)
    puts("Encrypted #{AutotestSetting.count} autotester key(s)")
  end
end
