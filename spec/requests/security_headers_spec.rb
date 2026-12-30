describe 'Security headers' do
  before { get '/' }

  it 'turn off the browser features that MarkUs does not use' do
    expect(response.headers['Permissions-Policy']).to include('camera=()', 'microphone=()', 'geolocation=()')
  end

  it 'allow only MarkUs to show its pages in a frame' do
    expect(response.headers['Content-Security-Policy']).to include("frame-ancestors 'self'")
  end
end
