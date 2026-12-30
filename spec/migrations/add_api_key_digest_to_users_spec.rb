require Rails.root.join('db/migrate/20261222000000_add_api_key_digest_to_users.rb')

describe AddApiKeyDigestToUsers do
  let(:connection) { ActiveRecord::Base.connection }

  # Run the migration on users made with readable keys, as they were before it
  def migrate_users(keys_by_type)
    ActiveRecord::Migration.suppress_messages { described_class.new.migrate(:down) }
    User.reset_column_information
    users = keys_by_type.map { |type, key| create(:user, type: type).tap { |u| u.update_columns(api_key: key) } }
    ActiveRecord::Migration.suppress_messages { described_class.new.migrate(:up) }
    User.reset_column_information
    users.map(&:reload)
  end

  after { User.reset_column_information }

  it 'stores the digest of each old key, so that the old key still works' do
    end_user, = migrate_users('EndUser' => 'an old key=')
    expect(end_user.api_key_digest).to eq User.api_key_digest('an old key=')
  end

  it 'removes the readable key of users other than the autotest user' do
    end_user, admin_user = migrate_users('EndUser' => 'end key', 'AdminUser' => 'admin key')
    expect([end_user.api_key, admin_user.api_key]).to eq [nil, nil]
  end

  it 'keeps the readable key of the autotest user, which MarkUs sends to the autotester' do
    autotest_user, = migrate_users('AutotestUser' => 'autotest key')
    expect(autotest_user.attributes.slice('api_key', 'api_key_digest'))
      .to eq('api_key' => 'autotest key', 'api_key_digest' => User.api_key_digest('autotest key'))
  end

  it 'leaves users without a key alone' do
    end_user, = migrate_users('EndUser' => nil)
    expect(end_user.api_key_digest).to be_nil
  end
end
