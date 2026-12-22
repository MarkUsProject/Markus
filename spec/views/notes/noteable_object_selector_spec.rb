describe 'notes/noteable_object_selector' do
  before do
    stub_template 'notes/_student.html.erb' => 'student list', 'notes/_assignment.html.erb' => 'assignment list'
    params[:noteable_type] = 'Assignment'
  end

  it 'renders the given partial rather than the one named in the request' do
    render template: 'notes/noteable_object_selector', formats: [:js], handlers: [:erb], locals: { partial: 'student' }
    expect(rendered).to include 'student list'
    expect(rendered).not_to include 'assignment list'
  end
end
