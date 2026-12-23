describe LtiDeploymentsController do
  let(:instructor) { create(:instructor) }
  let(:admin_user) { create(:admin_user) }
  let(:target_link_uri) { 'https://example.com/authorize_redirect' }

  before do
    allow(File).to receive(:read).and_call_original
    allow(File).to receive(:read).with(LtiClient::KEY_PATH).and_return(OpenSSL::PKey::RSA.new(2048))
  end

  describe '#choose_course' do
    let!(:course) { create(:course) }
    let(:instructor) { create(:instructor, course: course) }
    let(:test_rlid) { 'a-unique-resource-link-id-12345' }
    let!(:lti) { create(:lti_deployment, resource_link_id: test_rlid) }

    before do
      session[:lti_privileged_deployments] = [lti.id]
    end

    describe 'get' do
      it 'is inaccessible unless logged in' do
        get :choose_course, params: { id: lti.id }
        expect(response).to have_http_status(:found)
      end

      it 'is accessible when logged in' do
        get_as instructor, :choose_course, params: { id: lti.id }
        expect(response).to have_http_status(:ok)
      end

      context 'when the user did not launch this deployment with a privileged LMS role' do
        before do
          session[:lti_privileged_deployments] = []
        end

        it 'responds with forbidden' do
          get_as instructor, :choose_course, params: { id: lti.id }
          expect(response).to have_http_status(:forbidden)
        end

        it 'renders the launch required message' do
          get_as instructor, :choose_course, params: { id: lti.id }
          expect(response).to render_template('message')
        end
      end
    end

    describe 'post' do
      context 'when picking a course' do
        it 'redirects to a course on success' do
          post_as instructor, :choose_course, params: { id: lti.id, course: course.id }
          expect(response).to redirect_to course_path(course)
        end

        it 'redirects to a course for an admin' do
          post_as admin_user, :choose_course, params: { id: lti.id, course: course.id }
          expect(response).to redirect_to course_path(course)
        end

        it 'updates the course on the lti object' do
          post_as instructor, :choose_course, params: { id: lti.id, course: course.id }
          lti.reload
          expect(lti.course).to eq(course)
        end

        it 'retains the resource_link_id after updating the course' do
          post_as instructor, :choose_course, params: { id: lti.id, course: course.id }
          lti.reload
          expect(lti.resource_link_id).to eq(test_rlid)
        end

        context 'when the user did not launch this deployment with a privileged LMS role' do
          before do
            session[:lti_privileged_deployments] = []
          end

          it 'does not link the course' do
            post_as instructor, :choose_course, params: { id: lti.id, course: course.id }
            lti.reload
            expect(lti.course).to be_nil
          end

          it 'responds with forbidden' do
            post_as instructor, :choose_course, params: { id: lti.id, course: course.id }
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when the user does not have permission to link' do
          let(:course2) { create(:course) }
          let(:instructor2) { create(:instructor, course: course2) }

          it 'does not allow users to link courses they are not instructors for' do
            post_as instructor2, :choose_course, params: { id: lti.id, course: course.id }
            post_as instructor2, :choose_course, params: { id: lti.id, course: course.id }
            expect(flash[:error]).not_to be_empty
          end
        end
      end
    end
  end

  describe '#create_course' do
    let(:test_rlid) { 'another-unique-rlid-67890' }
    let(:expected_name) { 'CSC108-20269' }
    let!(:lti_deployment) do
      create(:lti_deployment, lms_course_name: 'csc108', lms_term_name: 'Fall 2026', resource_link_id: test_rlid)
    end
    let(:course_params) do
      { id: lti_deployment.id, display_name: 'Introduction to Computer Science', name: lti_deployment.lms_course_name }
    end

    before do
      session[:lti_privileged_deployments] = [lti_deployment.id]
    end

    context 'as an instructor with a standard term' do
      before do
        post_as instructor, :create_course, params: course_params
      end

      it 'creates a course with the standardized year-month suffix' do
        expect(Course.find_by(name: expected_name)).not_to be_nil
      end

      it 'sets the course display name' do
        expect(Course.find_by(display_name: 'Introduction to Computer Science')).not_to be_nil
      end

      it 'creates an instructor role for the user' do
        course = Course.find_by(name: expected_name)
        expect(Role.find_by(user: instructor.user, course: course)).not_to be_nil
      end

      it 'retains the resource_link_id after course creation' do
        lti_deployment.reload
        expect(lti_deployment.resource_link_id).to eq(test_rlid)
      end

      it 'populates the course start date from the term' do
        expect(Course.find_by(name: expected_name).start_at).to eq(Time.zone.local(2026, 9, 1))
      end

      it 'populates the course end date from the term' do
        # Column is timestamp(6): end_of_day nanoseconds are truncated to microseconds on write
        expect(Course.find_by(name: expected_name).end_at)
          .to be_within(1.second).of(Time.zone.local(2026, 12, 31).end_of_day)
      end
    end

    context 'with a year-long term' do
      let!(:lti_deployment) do
        create(:lti_deployment, lms_course_name: 'csc108', lms_term_name: '2026 Fall-Winter')
      end

      before do
        session[:lti_deployment_id] = lti_deployment.id
        post_as instructor, :create_course, params: course_params
      end

      it 'starts the course in September' do
        expect(Course.find_by(name: expected_name).start_at).to eq(Time.zone.local(2026, 9, 1))
      end

      it 'ends the course in April of the following year' do
        expect(Course.find_by(name: expected_name).end_at)
          .to be_within(1.second).of(Time.zone.local(2027, 4, 30).end_of_day)
      end
    end

    context 'with an SCS term' do
      let!(:lti_deployment) { create(:lti_deployment, :scs_winter, lms_course_name: 'csc108') }

      it 'creates a course with the SCS-YYYYM suffix' do
        post_as instructor, :create_course, params: course_params
        expect(Course.find_by(name: 'CSC108-SCS-20261')).not_to be_nil
      end
    end

    context 'when the term is non-standard (Catch-all)' do
      let!(:lti_deployment) do
        create(:lti_deployment, lms_term_name: 'Default Term', lms_course_name: 'csc108')
      end

      it 'slugifies the term name as the suffix' do
        post_as instructor, :create_course, params: {
          id: lti_deployment.id,
          name: 'csc108',
          display_name: 'CSC108'
        }
        expect(Course.find_by(name: 'CSC108-DEFAULT-TERM')).not_to be_nil
      end

      it 'creates the course with unset dates' do
        post_as instructor, :create_course, params: {
          id: lti_deployment.id,
          name: 'csc108',
          display_name: 'CSC108'
        }
        course = Course.find_by(name: 'CSC108-DEFAULT-TERM')
        expect([course.start_at, course.end_at]).to eq([nil, nil])
      end
    end

    context 'when the adapter file does not implement get_course_dates' do
      before do
        allow(LtiConfig).to receive(:respond_to?).and_call_original
        allow(LtiConfig).to receive(:respond_to?).with(:get_course_dates).and_return(false)
        session[:lti_deployment_id] = lti_deployment.id
        post_as instructor, :create_course, params: course_params
      end

      it 'creates the course with unset dates' do
        course = Course.find_by(name: expected_name)
        expect([course.start_at, course.end_at]).to eq([nil, nil])
      end
    end

    context 'as an admin user' do
      before do
        post_as admin_user, :create_course, params: course_params
      end

      it 'creates a course' do
        expect(Course.find_by(name: expected_name)).not_to be_nil
      end

      it 'sets the course display name' do
        expect(Course.find_by(display_name: 'Introduction to Computer Science')).not_to be_nil
      end

      it 'creates an admin role for the user' do
        course = Course.find_by(name: expected_name)
        expect(Role.find_by(user: admin_user, course: course, type: 'AdminRole')).not_to be_nil
      end

      it 'populates the course dates from the term' do
        expect(Course.find_by(name: expected_name).start_at).to eq(Time.zone.local(2026, 9, 1))
      end
    end

    context 'when a default autotest url is configured' do
      before { allow(Settings.autotest).to receive(:default_url).and_return('http://autotest.example.com') }

      it 'enqueues a job to set the autotest url of the new course' do
        expect { post_as instructor, :create_course, params: course_params }.to(
          have_enqueued_job(AutotestResetUrlJob).with do |course, url, _host|
            expect(course.name).to eq(expected_name)
            expect(url).to eq('http://autotest.example.com')
          end
        )
      end

      it 'stores the job id in the session so its status is shown' do
        post_as instructor, :create_course, params: course_params
        expect(session[:job_id]).to be_present
      end

      it 'does not enqueue a job when the course already exists' do
        create(:course, name: expected_name)
        expect { post_as instructor, :create_course, params: course_params }.not_to have_enqueued_job
      end
    end

    context 'when no default autotest url is configured' do
      before { allow(Settings.autotest).to receive(:default_url).and_return(nil) }

      it 'does not enqueue a job to set the autotest url' do
        expect { post_as instructor, :create_course, params: course_params }.not_to have_enqueued_job
      end
    end

    context 'when a course already exists' do
      before do
        create(:course, name: expected_name)
      end

      it 'does not create a new course' do
        post_as instructor, :create_course, params: course_params
        expect(Course.count).to eq(1)
      end

      it 'does redirect to choose_course' do
        post_as instructor, :create_course, params: course_params
        expect(response).to have_http_status(:found)
      end

      it 'leaves the existing course dates untouched' do
        post_as instructor, :create_course, params: course_params
        course = Course.find_by(name: expected_name)
        expect([course.start_at, course.end_at]).to eq([nil, nil])
      end
    end

    context 'when the LTI deployment course name has invalid characters' do
      let!(:lti_deployment) do
        create(:lti_deployment, lms_course_name: 'csc108 fall 3000!', lms_term_name: 'Fall 2026')
      end

      it 'creates a new course with a sanitized name and appends suffix' do
        post_as instructor, :create_course, params: course_params
        expect(Course.exists?(name: 'CSC108-FALL-3000-20269')).not_to be_nil
      end
    end

    context 'when the course is rejected by the filter' do
      # NOTE: the default filter in config/dummy_lti_config.rb only accepts course names starting with 'csc'
      let!(:lti_deployment) { create(:lti_deployment, lms_course_name: 'sta130', lms_term_name: 'Fall 2026') }

      it 'does not create a new course' do
        post_as instructor, :create_course, params: course_params
        expect(Course.count).to eq(1)
      end

      it 'responds with an error message' do
        post_as instructor, :create_course, params: course_params
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'as a user with no existing courses' do
      let(:new_instructor_user) { create(:end_user) }

      before do
        post_as new_instructor_user, :create_course, params: course_params
      end

      it 'creates the course' do
        expect(Course.find_by(name: expected_name)).not_to be_nil
      end

      it 'creates an instructor role for the user' do
        course = Course.find_by(name: expected_name)
        expect(Role.find_by(user: new_instructor_user, course: course, type: 'Instructor')).not_to be_nil
      end
    end

    context 'when the user did not launch this deployment with a privileged LMS role' do
      before do
        session[:lti_privileged_deployments] = []
      end

      it 'does not create a course' do
        post_as instructor, :create_course, params: course_params
        expect(Course.find_by(name: expected_name)).to be_nil
      end

      it 'responds with forbidden' do
        post_as instructor, :create_course, params: course_params
        expect(response).to have_http_status(:forbidden)
      end

      it 'renders the launch required message' do
        post_as instructor, :create_course, params: course_params
        expect(response).to render_template('message')
      end
    end

    context 'when the course is created' do
      it 'clears the launch grant for the deployment' do
        post_as instructor, :create_course, params: course_params
        expect(session[:lti_privileged_deployments]).not_to include(lti_deployment.id)
      end
    end

    context 'when the deployment is already linked to a course' do
      let(:linked_course) { create(:course) }

      before do
        lti_deployment.update!(course: linked_course)
        post_as instructor, :create_course, params: course_params
      end

      it 'responds with not found' do
        expect(response).to have_http_status(:not_found)
      end

      it 'does not create a new course' do
        expect(Course.find_by(name: expected_name)).to be_nil
      end
    end
  end

  describe 'forgery protection' do
    let!(:lti) { create(:lti_deployment) }

    around do |example|
      original = ActionController::Base.allow_forgery_protection
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = original
    end

    before { session[:lti_privileged_deployments] = [lti.id] }

    %i[choose_course create_course].each do |action|
      it "rejects a #{action} post without a token" do
        expect { post_as instructor, action, params: { id: lti.id } }
          .to raise_error(ActionController::InvalidAuthenticityToken)
      end
    end
  end

  describe '#public_jwk' do
    let(:key) { OpenSSL::PKey::RSA.new(2048) }

    before do
      allow(LtiKeyStore).to receive(:public_jwks).and_return({ keys: [JWT::JWK.new(key).export] })
    end

    it 'responds with success when logged out' do
      get :public_jwk
      expect(subject).to respond_with(:success)
    end

    it 'responds with success when logged in' do
      get_as instructor, :public_jwk
      expect(subject).to respond_with(:success)
    end

    it 'responds with valid JSON' do
      jwk = get :public_jwk
      expect { JSON.parse(jwk.body) }.not_to raise_error
    end

    context 'a valid jwk set' do
      let(:pub_jwk) { get :public_jwk }
      let(:hash_jwk) { JSON.parse(pub_jwk.body) }

      it 'stores keys under the key parameter' do
        expect(hash_jwk).to have_key('keys')
      end

      it 'stores keys as a list' do
        expect(hash_jwk['keys']).to be_a(Array)
      end

      context 'an individual key' do
        let(:jwk_key) { hash_jwk['keys'][0] }

        it 'stores the correct signing algorithm' do
          expect(jwk_key['kty']).to eq('RSA')
        end

        it 'has a kid parameter' do
          expect(jwk_key).to have_key('kid')
        end

        it 'verifies a signed message' do
          payload = { test: 'data' }
          token = JWT.encode payload, key, 'RS256', { kid: jwk_key['kid'] }
          decoded = JWT.decode(token, nil, true, algorithms: ['RS256'], verify_iss: false, verify_aud: false,
                                                 jwks: hash_jwk)
          expect(decoded[0]['test']).to match('data')
        end
      end
    end

    context 'with multiple keys published' do
      let(:retired_key) { OpenSSL::PKey::RSA.new(2048) }
      let(:hash_jwk) { JSON.parse(get(:public_jwk).body) }

      before do
        allow(LtiKeyStore).to receive(:public_jwks).and_return(
          { keys: [JWT::JWK.new(key).export, JWT::JWK.new(retired_key).export] }
        )
      end

      it 'publishes every key in the set' do
        expect(hash_jwk['keys'].length).to eq(2)
      end

      it 'publishes a kid for each key' do
        kids = hash_jwk['keys'].pluck('kid')
        expect(kids).to contain_exactly(JWT::JWK.new(key).kid, JWT::JWK.new(retired_key).kid)
      end

      it 'verifies a message signed by a retired key' do
        token = JWT.encode({ test: 'data' }, retired_key, 'RS256', { kid: JWT::JWK.new(retired_key).kid })
        decoded = JWT.decode(token, nil, true, algorithms: ['RS256'], verify_iss: false, verify_aud: false,
                                               jwks: hash_jwk)
        expect(decoded[0]['test']).to match('data')
      end
    end
  end
end
