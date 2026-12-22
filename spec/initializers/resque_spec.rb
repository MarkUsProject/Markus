describe 'Resque initializer' do
  # Boots the app in a new process, because the initializer runs once at boot
  def status_for_anonymous_request(env)
    script = "puts Resque::Server.call(Rack::MockRequest.env_for('/overview', 'HTTP_HOST' => 'localhost'))[0]"
    output, status = Open3.capture2e(env, 'bundle', 'exec', 'rails', 'runner', script)
    raise "rails runner failed: #{output}" unless status.success?

    output.lines.last.to_i
  end

  it 'blocks anonymous requests to the Resque dashboard' do
    expect(status_for_anonymous_request({})).to eq 403
  end

  it 'blocks anonymous requests when the scheduler is not initialized' do
    expect(status_for_anonymous_request({ 'NO_INIT_SCHEDULER' => '1' })).to eq 403
  end
end
