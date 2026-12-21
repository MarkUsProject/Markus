describe 'Access denied logging' do
  let(:course) { create(:course) }
  let(:instructor) { create(:instructor, course: course) }
  let(:student) { create(:student, course: course) }

  # The log entries for access denials written while running the block
  def access_denied_events(&)
    capture_semantic_logger_events(&).select { |event| event.message == Logging::Messages::ACCESS_DENIED }
  end

  def log_in(role)
    post '/', params: { user_login: role.user_name, user_password: 'a' }
  end

  def api_headers(role)
    role.user.reset_api_key
    { 'Authorization' => "MarkUsAuth #{role.user.reload.api_key.strip}" }
  end

  context 'when a policy denies access' do
    before { log_in(student) }

    it 'logs one warning naming the user, the action and the failed rule' do
      events = access_denied_events { get "/courses/#{course.id}/instructors" }
      expect(response).to have_http_status(:forbidden)
      expect(events.size).to eq 1
      expect(events.first).to be_a_semantic_logger_event(
        level: :warn,
        payload_includes: { user_id: student.user_id, real_user_id: student.user_id,
                            controller: 'instructors', action: 'index', path_params: { course_id: course.id.to_s },
                            policy: 'InstructorPolicy', rule: :manage? }
      )
    end
  end

  context 'when a record belongs to another course' do
    let(:other_assignment) { create(:assignment, course: create(:course)) }

    before { log_in(instructor) }

    it 'logs a warning naming the record' do
      events = access_denied_events { get "/courses/#{course.id}/assignments/#{other_assignment.id}/edit" }
      expect(response).to have_http_status(:not_found)
      expect(events.size).to eq 1
      expect(events.first).to be_a_semantic_logger_event(
        level: :warn,
        payload_includes: { user_id: instructor.user_id, record_type: 'Assignment', record_id: other_assignment.id }
      )
    end

    it 'logs nothing for a missing record' do
      events = access_denied_events { get "/courses/#{course.id}/assignments/0/edit" }
      expect(response).to have_http_status(:not_found)
      expect(events).to be_empty
    end
  end

  context 'when a student opens a hidden assignment' do
    let(:assignment) { create(:assignment, course: course, is_hidden: true) }

    before { log_in(student) }

    it 'logs a warning with the see_hidden? rule' do
      events = access_denied_events { get "/courses/#{course.id}/assignments/#{assignment.id}" }
      expect(response).to have_http_status(:not_found)
      expect(events.size).to eq 1
      expect(events.first).to be_a_semantic_logger_event(
        level: :warn, payload_includes: { user_id: student.user_id, rule: :see_hidden? }
      )
    end
  end

  context 'when an instructor has switched to a student role' do
    # Disable CSRF protection so that the role switch can be posted directly
    around do |example|
      original = ActionController::Base.allow_forgery_protection
      ActionController::Base.allow_forgery_protection = false
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = original
    end

    before do
      log_in(instructor)
      post "/courses/#{course.id}/switch_role", params: { effective_user_login: student.user_name }, xhr: true
    end

    it 'logs both the student and the instructor' do
      events = access_denied_events { get "/courses/#{course.id}/instructors" }
      expect(response).to have_http_status(:forbidden)
      expect(events.size).to eq 1
      expect(events.first).to be_a_semantic_logger_event(
        payload_includes: { user_id: student.user_id, real_user_id: instructor.user_id }
      )
    end
  end

  context 'with the API' do
    it 'logs a warning when a policy denies access' do
      headers = api_headers(student)
      events = access_denied_events { get "/api/courses/#{course.id}/roles.json", headers: headers }
      expect(response).to have_http_status(:forbidden)
      expect(events.size).to eq 1
      expect(events.first).to be_a_semantic_logger_event(
        level: :warn,
        payload_includes: { user_id: student.user_id, controller: 'api/roles', action: 'index',
                            policy: 'Api::MainApiPolicy', rule: :manage? }
      )
    end

    it 'logs a warning when an action refuses the request itself' do
      assignment = create(:assignment, course: course, is_hidden: true)
      headers = api_headers(student)
      events = access_denied_events do
        post "/api/courses/#{course.id}/assignments/#{assignment.id}/submit_file.json", headers: headers
      end
      expect(response).to have_http_status(:forbidden)
      expect(events.size).to eq 1
      expect(events.first).to be_a_semantic_logger_event(
        level: :warn, payload_includes: { user_id: student.user_id, action: 'submit_file' }
      )
    end

    it 'logs a warning for an unknown API key, without the key' do
      events = access_denied_events do
        get "/api/courses/#{course.id}/roles.json", headers: { 'Authorization' => 'MarkUsAuth unknown' }
      end
      expect(response).to have_http_status(:forbidden)
      expect(events.size).to eq 1
      expect(events.first).to be_a_semantic_logger_event(level: :warn, payload_includes: { user_id: nil })
      expect(events.first.payload.to_s).not_to include('unknown')
    end

    it 'logs a warning for a missing API key' do
      events = access_denied_events { get "/api/courses/#{course.id}/roles.json" }
      expect(response).to have_http_status(:forbidden)
      expect(events.size).to eq 1
    end

    it 'answers a missing record and an existing record alike when the API key is missing' do
      get "/api/courses/#{course.id}/grade_entry_forms/0.json"
      missing_status = response.status
      get "/api/courses/#{course.id}/grade_entry_forms/#{create(:grade_entry_form, course: course).id}.json"
      expect([missing_status, response.status]).to eq [403, 403]
    end

    it 'logs a warning when a record belongs to another course' do
      other_form = create(:grade_entry_form, course: create(:course))
      headers = api_headers(instructor)
      events = access_denied_events do
        get "/api/courses/#{course.id}/grade_entry_forms/#{other_form.id}.json", headers: headers
      end
      expect(response).to have_http_status(:not_found)
      expect(events.size).to eq 1
      expect(events.first).to be_a_semantic_logger_event(
        level: :warn,
        payload_includes: { user_id: instructor.user_id, record_type: 'GradeEntryForm', record_id: other_form.id }
      )
    end
  end
end
