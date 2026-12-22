describe 'Filtered parameters' do
  let(:filter) { ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters) }

  it 'include the credentials sent to the autotester' do
    params = { auth_type: 'MarkUsAuth', credentials: 'secret-api-key' }
    expect(filter.filter(params)).to eq({ auth_type: 'MarkUsAuth', credentials: '[FILTERED]' })
  end
end
