require 'rails_helper'
require 'rake'

RSpec.describe 'markus:encrypt_autotest_keys', type: :task do
  let(:task) { Rake::Task['markus:encrypt_autotest_keys'] }
  let!(:setting) do
    allow_any_instance_of(AutotestSetting).to receive(:register).and_return('the autotester key')
    allow_any_instance_of(AutotestSetting).to receive(:get_schema).and_return('{}')
    ActiveRecord::Encryption.without_encryption { create(:autotest_setting) }
  end

  before do
    Rake.application.rake_require('tasks/markus_api')
    Rake::Task.define_task(:environment)
    task.reenable
  end

  def stored_api_key
    ActiveRecord::Base.connection.select_value(
      ActiveRecord::Base.sanitize_sql_array(['SELECT api_key FROM autotest_settings WHERE id = ?', setting.id])
    )
  end

  it 'encrypts keys saved before encryption' do
    expect { task.invoke }.to output(/Encrypted 1 autotester key/).to_stdout
    expect(stored_api_key).not_to eq 'the autotester key'
    expect(setting.reload.api_key).to eq 'the autotester key'
  end

  it 'lets support_unencrypted_data be turned off' do
    allow(ActiveRecord::Encryption.config).to receive(:support_unencrypted_data).and_return(false)
    expect { setting.reload.api_key }.to raise_error(ActiveRecord::Encryption::Errors::Decryption)

    allow(ActiveRecord::Encryption.config).to receive(:support_unencrypted_data).and_return(true)
    expect { task.invoke }.to output.to_stdout

    allow(ActiveRecord::Encryption.config).to receive(:support_unencrypted_data).and_return(false)
    expect(setting.reload.api_key).to eq 'the autotester key'
  end

  it 'leaves encrypted keys readable when run again' do
    expect { task.invoke }.to output.to_stdout
    task.reenable
    expect { task.invoke }.to output.to_stdout
    expect(setting.reload.api_key).to eq 'the autotester key'
  end
end
