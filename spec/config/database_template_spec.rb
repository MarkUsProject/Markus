describe 'config/database.yml.postgresql' do
  let(:template) { YAML.load_file(Rails.root.join('config/database.yml.postgresql')) }

  it 'has no working production credentials' do
    expect(template.keys).to contain_exactly('development', 'test')
  end
end
