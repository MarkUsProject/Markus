describe Jupyter::JupyterSubmissionsController do
  let(:course) { create(:course) }
  let(:origin) { 'http://jupyter.example.test' }
  let(:base_url) { "#{origin}/user/testuser/" }
  let(:token) { 'test-token-123' }
  let(:notebook_path) { 'homework/hw1.ipynb' }
  let(:notebook_content) { { 'cells' => [], 'metadata' => {}, 'nbformat' => 4, 'nbformat_minor' => 5 } }

  let(:jupyter_params) { { base_url: base_url, token: token } }
  let(:base_submit_params) do
    {
      notebook_path: notebook_path,
      course_id: course.id,
      assignment_id: assignment.id
    }
  end

  def stub_hub_identity(user_name:, status: 200)
    stub_request(:get, "#{origin}/hub/api/user")
      .with(headers: { 'Authorization' => "token #{token}", 'Accept' => 'application/json' })
      .to_return(status: status, body: { name: user_name }.to_json)
  end

  def stub_notebook_contents(status: 200, body: nil)
    body ||= {
      name: File.basename(notebook_path),
      path: notebook_path,
      type: 'notebook',
      format: 'json',
      mimetype: nil,
      writable: true,
      content: notebook_content
    }.to_json

    stub_request(:get, "#{base_url}api/contents/#{notebook_path}")
      .with(query: { content: '1' }, headers: { 'Authorization' => "token #{token}" })
      .to_return(status: status, body: body)
  end

  # Authenticates via jupyter/authenticate (stubbing the Hub identity lookup) and returns the
  # resulting session_token, so submit specs don't need to re-derive one by hand.
  def create_session_token!(user_name:)
    stub_hub_identity(user_name: user_name)
    post :create_session, params: { jupyter: jupyter_params }
    response.parsed_body.fetch('session_token')
  end

  # Sends the session token and Jupyter credentials the way the extension does: in request headers.
  # Pass nil to omit a header.
  def set_session_headers(session_token, base_url: self.base_url, token: self.token)
    request.headers['Authorization'] = "Bearer #{session_token}" unless session_token.nil?
    request.headers['X-Jupyter-Base-Url'] = base_url unless base_url.nil?
    request.headers['X-Jupyter-Token'] = token unless token.nil?
  end

  before do
    allow(Settings.jupyter).to receive(:enabled).and_return(true)
    allow(Settings.jupyter_server).to receive(:hosts).and_return([origin])
  end

  describe 'authenticate' do
    let!(:student) { create(:student, course: course) }

    it 'returns a session_token and the markus_user_name for a valid Hub token' do
      stub_hub_identity(user_name: student.user_name)

      post :create_session, params: { jupyter: jupyter_params }

      expect(response).to have_http_status :ok
      body = response.parsed_body
      expect(body['status']).to eq 'success'
      expect(body['session_token']).to be_present
      expect(body['markus_user_name']).to eq student.user_name
    end

    it 'returns 401 when the JupyterHub identity lookup fails' do
      stub_hub_identity(user_name: student.user_name, status: 403)

      post :create_session, params: { jupyter: jupyter_params }

      expect(response).to have_http_status :unauthorized
    end

    context 'when the JupyterHub identity lookup fails' do
      let(:details) { 'internaldetails' }
      let(:hub_user_url) { "#{origin}/hub/api/user" }

      shared_examples 'a failed lookup that hides its details' do |message_key|
        it 'returns a generic message' do
          post :create_session, params: { jupyter: jupyter_params }

          expect(response).to have_http_status :unauthorized
          expect(response.parsed_body['message']).to eq I18n.t(message_key)
          expect(response.body).not_to include(details)
        end

        it 'logs the details' do
          events = capture_semantic_logger_events { post :create_session, params: { jupyter: jupyter_params } }
          event = events.find { |e| e.message == Logging::Messages::JUPYTER_REQUEST_FAILED }

          expect(event).to be_a_semantic_logger_event(level: :warn, payload_includes: { uri: hub_user_url })
          expect(event.payload[:details]).to include(details)
        end
      end

      context 'with an HTTP error' do
        before { stub_request(:get, hub_user_url).to_return(status: 500, body: details) }

        it_behaves_like 'a failed lookup that hides its details', 'jupyter.submit.request_failed'
      end

      context 'with a response that is not JSON' do
        before { stub_request(:get, hub_user_url).to_return(status: 200, body: details) }

        it_behaves_like 'a failed lookup that hides its details', 'jupyter.submit.invalid_json_response'
      end

      context 'with a connection error' do
        before { stub_request(:get, hub_user_url).to_raise(SocketError.new(details)) }

        it_behaves_like 'a failed lookup that hides its details', 'jupyter.submit.connection_failed'
      end
    end

    it 'returns 404 when the JupyterHub user has no matching MarkUs account' do
      stub_hub_identity(user_name: 'no-such-markus-user')

      post :create_session, params: { jupyter: jupyter_params }

      expect(response).to have_http_status :not_found
    end

    it 'returns 503 when the jupyter feature flag is disabled' do
      allow(Settings.jupyter).to receive(:enabled).and_return(false)

      post :create_session, params: { jupyter: jupyter_params }

      expect(response).to have_http_status :service_unavailable
    end
  end

  describe 'get_courses' do
    let!(:student) { create(:student, course: course) }

    it 'returns the authenticated student courses' do
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_courses

      expect(response).to have_http_status :ok

      body = response.parsed_body
      expect(body['status']).to eq 'success'
      expect(body['courses']).to contain_exactly(
        {
          'id' => course.id,
          'name' => course.name,
          'display_name' => course.display_name
        }
      )
    end

    it 'does not return courses for a hidden student enrollment' do
      student.update!(hidden: true)
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_courses

      expect(response).to have_http_status :ok
      expect(response.parsed_body['courses']).to be_empty
      expect(response.parsed_body['reason']).to eq('no_enrollment')
    end

    it 'does not return hidden courses' do
      course.update!(is_hidden: true)
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_courses

      expect(response).to have_http_status :ok
      expect(response.parsed_body['courses']).to be_empty
      expect(response.parsed_body['reason']).to eq('no_enrollment')
    end

    it 'ignores credentials sent as params instead of headers' do
      session_token = create_session_token!(user_name: student.user_name)

      get :get_courses, params: { session_token: session_token, jupyter: jupyter_params }

      expect(response).to have_http_status :bad_request
    end

    it 'returns 401 when the session token is invalid' do
      set_session_headers('not-a-real-session-token')
      get :get_courses

      expect(response).to have_http_status :unauthorized
    end
  end

  describe 'get_assignments' do
    let!(:student) { create(:student, course: course) }
    let!(:assignment) { create(:assignment, course: course, assignment_properties_attributes: { api_submit: true }) }

    it 'returns visible API-enabled assignments for the selected course' do
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_assignments, params: { course_id: course.id }

      expect(response).to have_http_status :ok

      body = response.parsed_body
      expect(body['status']).to eq 'success'
      expect(body['assignments']).to contain_exactly(
        {
          'id' => assignment.id,
          'short_identifier' => assignment.short_identifier,
          'description' => assignment.description,
          'due_date' => assignment.section_due_date(student.section)&.iso8601
        }
      )
    end

    it 'does not return assignments that are not visible to the student' do
      assignment.update!(visible_on: 1.day.from_now)
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_assignments, params: { course_id: course.id }

      expect(response).to have_http_status :ok
      expect(response.parsed_body['assignments']).to be_empty
      expect(response.parsed_body['reason']).to eq('no_available_assignments')
    end

    it 'does not return assignments with API submission disabled' do
      assignment.assignment_properties.update!(api_submit: false)
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_assignments, params: { course_id: course.id }

      expect(response).to have_http_status :ok
      expect(response.parsed_body['assignments']).to be_empty
      expect(response.parsed_body['reason']).to eq('api_submission_disabled')
    end

    it 'does not return assignments from the student\'s other courses' do
      other_course = create(:course)
      create(:student, user: student.user, course: other_course)
      create(:assignment, course: other_course, assignment_properties_attributes: { api_submit: true })
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_assignments, params: { course_id: course.id }

      expect(response).to have_http_status :ok
      expect(response.parsed_body['assignments'].pluck('id')).to contain_exactly(assignment.id)
    end

    it 'returns 403 when the user is not a student in the given course' do
      outsider = create(:student, course: create(:course))
      session_token = create_session_token!(user_name: outsider.user_name)

      set_session_headers(session_token)
      get :get_assignments, params: { course_id: course.id }

      expect(response).to have_http_status :forbidden
    end

    it 'returns 403 for a hidden student enrollment' do
      student.update!(hidden: true)
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_assignments, params: { course_id: course.id }

      expect(response).to have_http_status :forbidden
    end

    it 'returns 404 when the course cannot be found' do
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_assignments, params: { course_id: -1 }

      expect(response).to have_http_status :not_found
    end

    it 'returns 404 when course_id is missing' do
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_assignments

      expect(response).to have_http_status :not_found
    end

    it 'returns 404 for a hidden course' do
      course.update!(is_hidden: true)
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      get :get_assignments, params: { course_id: course.id }

      expect(response).to have_http_status :not_found
    end

    it 'returns 401 when the session token is invalid' do
      set_session_headers('not-a-real-session-token')
      get :get_assignments, params: { course_id: course.id }

      expect(response).to have_http_status :unauthorized
    end
  end

  describe 'successful submissions' do
    context 'when the assignment only allows students to work alone' do
      let(:assignment) { create(:assignment, course: course, assignment_properties_attributes: { api_submit: true }) }
      let!(:student) { create(:student, course: course) }

      before { stub_notebook_contents }

      it 'creates a solo group for the student and submits the notebook to the repo' do
        session_token = create_session_token!(user_name: student.user_name)

        set_session_headers(session_token)
        post :submit, params: base_submit_params

        expect(response).to have_http_status :ok
        body = response.parsed_body
        expect(body['status']).to eq 'success'
        expect(body['submitted_file']).to eq 'hw1.ipynb'
        expect(body['markus_target']).to eq(
          'course_id' => course.id,
          'course' => course.name,
          'assignment_id' => assignment.id,
          'assignment' => assignment.short_identifier,
          'markus_user_name' => student.user_name
        )

        grouping = student.accepted_grouping_for(assignment.id)
        expect(grouping).not_to be_nil
        grouping.access_repo do |repo|
          revision = repo.get_latest_revision
          files = revision.files_at_path(assignment.repository_folder)
          expect(files['hw1.ipynb']).not_to be_nil
        end
      end

      it 'does not write to the MarkUs session cookie' do
        session_token = create_session_token!(user_name: student.user_name)

        set_session_headers(session_token)
        post :submit, params: base_submit_params

        expect(session[:user_name]).to be_nil
      end

      it 'does not re-verify identity against JupyterHub when submitting' do
        session_token = create_session_token!(user_name: student.user_name)

        set_session_headers(session_token)
        post :submit, params: base_submit_params

        expect(response).to have_http_status :ok
        expect(WebMock).to have_requested(:get, "#{origin}/hub/api/user").once
      end
    end

    context 'when the assignment allows groups of students' do
      let(:assignment) do
        create(:assignment, course: course, assignment_properties_attributes: { group_max: 3, api_submit: true })
      end
      let!(:student) { create(:student, course: course) }

      before { stub_notebook_contents }

      it 'auto-creates a group for the student and submits the notebook' do
        expect(student.has_accepted_grouping_for?(assignment.id)).to be false

        session_token = create_session_token!(user_name: student.user_name)
        set_session_headers(session_token)
        post :submit, params: base_submit_params

        expect(response).to have_http_status :ok
        expect(student.has_accepted_grouping_for?(assignment.id)).to be true
      end
    end
  end

  describe 'error handling' do
    let(:assignment) { create(:assignment, course: course) }
    let!(:student) { create(:student, course: course) }

    it 'returns 503 when the jupyter feature flag is disabled' do
      allow(Settings.jupyter).to receive(:enabled).and_return(false)

      post :submit, params: base_submit_params

      expect(response).to have_http_status :service_unavailable
    end

    it 'returns 401 when the Authorization header is missing' do
      set_session_headers(nil)
      post :submit, params: base_submit_params

      expect(response).to have_http_status :unauthorized
    end

    it 'returns 401 when the Authorization header is not a Bearer token' do
      set_session_headers(nil)
      request.headers['Authorization'] = 'token x'
      post :submit, params: base_submit_params

      expect(response).to have_http_status :unauthorized
    end

    it 'returns 400 when a Jupyter credential header is missing' do
      set_session_headers('x', token: nil)
      post :submit, params: base_submit_params

      expect(response).to have_http_status :bad_request
    end

    it 'returns 400 when base_url is not an absolute http(s) URL' do
      set_session_headers('x', base_url: 'not-a-url')
      post :submit, params: base_submit_params

      expect(response).to have_http_status :bad_request
    end

    it 'returns 400 when the base_url origin is not in the configured allowlist' do
      session_token = create_session_token!(user_name: student.user_name)
      allow(Settings.jupyter_server).to receive(:hosts).and_return(['http://a-different-host.test'])

      set_session_headers(session_token)
      post :submit, params: base_submit_params

      expect(response).to have_http_status :bad_request
    end

    it 'returns 401 when session_token is garbage/tampered' do
      set_session_headers('not-a-real-session-token')
      post :submit, params: base_submit_params

      expect(response).to have_http_status :unauthorized
    end

    it 'returns 401 when session_token has expired' do
      payload = {
        'user_name' => student.user_name,
        'origin' => origin,
        'token_hash' => Digest::SHA256.hexdigest(token),
        'expires_at' => 1.minute.ago.to_i
      }
      expired_token = Rails.application.message_verifier(:jupyter_session).generate(payload)

      set_session_headers(expired_token)
      post :submit, params: base_submit_params

      expect(response).to have_http_status :unauthorized
    end

    it 'returns 401 when session_token was issued for a different Jupyter token (spoofing attempt)' do
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token, token: 'a-different-token')
      post :submit, params: base_submit_params

      expect(response).to have_http_status :unauthorized
    end

    it 'returns 401 when session_token was issued for a different Jupyter origin' do
      second_origin = 'http://other-jupyter.example.test'
      allow(Settings.jupyter_server).to receive(:hosts).and_return([origin, second_origin])
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token, base_url: "#{second_origin}/user/testuser/")
      post :submit, params: base_submit_params

      expect(response).to have_http_status :unauthorized
    end

    it 'returns 400 when a top-level required param is missing' do
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      post :submit, params: base_submit_params.except(:notebook_path)

      expect(response).to have_http_status :bad_request
    end

    it 'returns 404 when the course cannot be found' do
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      post :submit, params: base_submit_params.merge(course_id: -1)

      expect(response).to have_http_status :not_found
    end

    it 'returns 403 when the user is not a student in the given course' do
      outsider = create(:student, course: create(:course))
      session_token = create_session_token!(user_name: outsider.user_name)

      set_session_headers(session_token)
      post :submit, params: base_submit_params

      expect(response).to have_http_status :forbidden
    end

    it 'returns 404 when the assignment cannot be found' do
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      post :submit, params: base_submit_params.merge(assignment_id: -1)

      expect(response).to have_http_status :not_found
    end

    it 'returns 403 when API submission is disabled for the assignment' do
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      post :submit, params: base_submit_params

      expect(response).to have_http_status :forbidden
      expect(response.parsed_body['message']).to eq I18n.t('submissions.api_submission_disabled')
    end

    it 'returns 502 when fetching the notebook contents fails' do
      enabled_assignment = create(:assignment, course: course, assignment_properties_attributes: { api_submit: true })
      session_token = create_session_token!(user_name: student.user_name)
      stub_notebook_contents(status: 404, body: 'Not Found')

      set_session_headers(session_token)
      post :submit, params: base_submit_params.merge(assignment_id: enabled_assignment.id)

      expect(response).to have_http_status :bad_gateway
      expect(response.parsed_body['message']).to eq I18n.t('jupyter.submit.request_failed')
    end

    it 'returns 422 when the repository rejects the submission' do
      required_assignment = create(:assignment, course: course,
                                                assignment_properties_attributes: { only_required_files: true,
                                                                                    api_submit: true })
      create(:assignment_file, assignment: required_assignment, filename: 'required.ipynb')
      session_token = create_session_token!(user_name: student.user_name)
      stub_notebook_contents

      set_session_headers(session_token)
      post :submit, params: base_submit_params.merge(assignment_id: required_assignment.id)

      expect(response).to have_http_status :unprocessable_content
    end

    it 'returns 404 when the assignment belongs to a different course' do
      other_course = create(:course)
      other_assignment = create(:assignment, course: other_course,
                                             assignment_properties_attributes: { api_submit: true })
      session_token = create_session_token!(user_name: student.user_name)

      set_session_headers(session_token)
      post :submit, params: base_submit_params.merge(assignment_id: other_assignment.id)

      expect(response).to have_http_status :not_found
    end
  end
end
