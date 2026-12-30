require 'rails_helper'
require 'rake'

RSpec.describe 'db:admin', type: :task do
  before do
    Rake.application.rake_require('tasks/users')
    Rake::Task.define_task(:environment)
    Rake::Task['db:admin'].reenable
  end

  def works_for_admin?(output)
    token = output[/API key for the admin user: (\h{64})/, 1].to_s
    User.find_by(api_key_digest: User.api_key_digest(token)) == AdminUser.find_by(user_name: AdminUser::ADMIN_USERNAME)
  end

  it 'prints an API key that works for the admin user' do
    expect { Rake::Task['db:admin'].invoke }.to output(satisfy { |output| works_for_admin?(output) }).to_stdout
  end
end
