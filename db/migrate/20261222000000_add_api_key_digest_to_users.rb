# Store a SHA-256 digest of each API key, rather than a key that works as a token. A key made before this migration
# keeps working, since its digest is stored here. The autotest user keeps its key readable, since MarkUs sends it to
# the autotester.
class AddApiKeyDigestToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :api_key_digest, :string
    add_index :users, :api_key_digest, unique: true
    # The same digest as User.api_key_digest: SHA-256, written as hexadecimal
    execute "UPDATE users SET api_key_digest = encode(sha256(convert_to(api_key, 'UTF8')), 'hex') " \
            'WHERE api_key IS NOT NULL'
    execute "UPDATE users SET api_key = NULL WHERE type IS DISTINCT FROM 'AutotestUser'"
  end

  # The keys of users other than the autotest user are gone, so those users reset their keys after a rollback
  def down
    remove_index :users, :api_key_digest
    remove_column :users, :api_key_digest
  end
end
