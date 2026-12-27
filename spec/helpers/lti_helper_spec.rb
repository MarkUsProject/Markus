describe LtiHelper do
  let(:scope) { LtiDeployment::LTI_SCOPES[:names_role] }
  let(:course) { create(:course) }
  let(:lti_deployment) { create(:lti_deployment, course: course) }
  let(:signing_key) { OpenSSL::PKey::RSA.new(2048) }

  before do
    allow(LtiKeyStore).to receive(:current_jwk).and_return(JWT::JWK.new(signing_key))
    stub_request(:post, Settings.lti.token_endpoint)
      .with(
        body: hash_including(
          { grant_type: 'client_credentials',
            client_assertion_type: 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer',
            scope: /.*/,
            client_assertion: /.*/ }
        ),
        headers: {
          Accept: '*/*'
        }
      ).to_return(status: :success, body: { access_token: 'access_token',
                                            scope: scope,
                                            token_type: 'Bearer',
                                            expires_in: 3600 }.to_json)
  end

  describe '#get_students' do
    let!(:lti_service_namesrole) { create(:lti_service_namesrole, lti_deployment: lti_deployment) }
    let!(:student) { create(:student, course: course) }
    let(:scope) { LtiDeployment::LTI_SCOPES[:names_role] }
    let(:memberships) do
      [{ status: 'Active', name: 'student.display_name',
         picture: 'http://example.com/picture.png',
         given_name: 'student.first_name',
         family_name: 'student.last_name',
         lis_person_sourcedid: student.user_name,
         email: 'student_email',
         user_id: 'lti_user_id',
         lti11_legacy_user_id: 'legacy_lti_user_id',
         roles:
           [
             LtiDeployment::LTI_ROLES[:learner]
           ],
         message: [{
           LtiDeployment::LTI_CLAIMS[:custom] => { 'student_number' => '999123456' }
         }] },
       { status: 'Active', name: 'second user',
         picture: 'http://example.com/picture.png',
         given_name: 'student.first_name',
         family_name: 'student.last_name',
         lis_person_sourcedid: 'second_username',
         email: 'test@example.com',
         user_id: 'another_user_id',
         lti11_legacy_user_id: 'legacy_lti_user_id',
         roles:
           [
             LtiDeployment::LTI_ROLES[:learner]
           ],
         message: [{
           LtiDeployment::LTI_CLAIMS[:custom] => { 'student_number' => '999654321' }
         }] },
       { status: 'Active', name: 'third user',
         picture: 'http://example.com/picture.png',
         given_name: 'student.first_name',
         family_name: 'student.last_name',
         lis_person_sourcedid: 'third_username',
         email: 'test2@example.com',
         user_id: 'third_user_id',
         lti11_legacy_user_id: 'legacy_lti_user_id',
         roles:
           [
             LtiDeployment::LTI_ROLES[:ta]
           ] },
       { status: 'Active', name: 'fourth user',
         picture: 'http://example.com/picture.png',
         given_name: 'student.first_name',
         family_name: 'student.last_name',
         lis_person_sourcedid: 'fourth_username',
         email: 'test3@example.com',
         user_id: 'fourth_user_id',
         lti11_legacy_user_id: 'legacy_lti_user_id',
         roles:
           [
             LtiDeployment::LTI_ROLES[:instructor]
           ] }]
    end
    let(:lti_students) do
      {
        id: 'http://test.host/api/lti/courses/1/names_and_roles?role=Learner',
        context: { id: '4dde05e8ca1973bcca9bffc13e1548820eee93a3',
                   label: 'tst1', title: 'test course' },
        members: memberships
      }.to_json
    end

    context 'when syncing only learners' do
      before do
        allow_any_instance_of(LtiDeployment).to(
          receive(:send_lti_request!).and_return(FakeHttpResponse.new(body: lti_students))
        )
      end

      context 'when run by an admin user' do
        subject do
          roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner]], can_create_users: true,
                                                                            can_create_roles: true
        end

        it 'creates a new user' do
          subject
          expect(EndUser.count).to eq(2)
        end

        it 'does not create tas' do
          subject
          expect(Ta.count).to eq(0)
        end

        it 'does not create instructors' do
          subject
          expect(Instructor.count).to eq(0)
        end

        it 'creates roles with an admin role' do
          subject
          expect(Student.count).to eq(2)
        end

        it 'creates lti users' do
          subject
          expect(LtiUser.count).to eq(2)
        end
      end

      context 'when run by an instructor' do
        subject do
          roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner]], can_create_users: true,
                                                                            can_create_roles: true
        end

        it 'does create users' do
          subject
          expect(EndUser.count).to eq(2)
        end

        it 'does not create tas' do
          subject
          expect(Ta.count).to eq(0)
        end

        it 'does not create instructors' do
          subject
          expect(Instructor.count).to eq(0)
        end

        context 'with a new enduser' do
          before { create(:end_user, user_name: 'second_username') }

          it 'creates roles' do
            subject
            expect(Student.count).to eq(2)
          end

          it 'creates lti users' do
            subject
            expect(LtiUser.count).to eq(2)
          end
        end

        context 'when handling user deactivation' do
          subject { roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner]], can_create_users: true, can_create_roles: true }

          let(:active_lti_user_id) { 'lti_user_id' }
          let(:inactive_lti_user_id) { 'inactive_user_id' }
          let(:missing_lti_user_id) { 'missing_user_id' }

          let!(:active_student) { create(:student, course: course) }
          let!(:inactive_student) { create(:student, course: course) }
          let!(:missing_student) { create(:student, course: course) }

          let(:memberships_with_inactives) do
            [
              # User 1: active
              {
                status: LtiDeployment::LTI_STATUSES[:active],
                user_id: active_lti_user_id,
                lis_person_sourcedid: active_student.user_name,
                given_name: active_student.first_name,
                family_name: active_student.last_name,
                email: active_student.email,
                name: 'Active Student',
                roles: [LtiDeployment::LTI_ROLES[:learner]]
              },
              # User 2: inactive
              {
                status: LtiDeployment::LTI_STATUSES[:inactive],
                user_id: inactive_lti_user_id,
                lis_person_sourcedid: inactive_student.user_name,
                given_name: inactive_student.first_name,
                family_name: inactive_student.last_name,
                email: inactive_student.email,
                name: 'Inactive Student',
                roles: [LtiDeployment::LTI_ROLES[:learner]]
              }
              # User 3: missing
            ]
          end

          before do
            create(:lti_user, user: active_student.user, lti_client: lti_deployment.lti_client,
                              lti_user_id: active_lti_user_id)
            create(:lti_user, user: inactive_student.user, lti_client: lti_deployment.lti_client,
                              lti_user_id: inactive_lti_user_id)
            create(:lti_user, user: missing_student.user, lti_client: lti_deployment.lti_client,
                              lti_user_id: missing_lti_user_id)

            lti_payload = { id: '...', context: { id: '...', label: 'tst', title: 'test' },
                            members: memberships_with_inactives }.to_json
            allow_any_instance_of(LtiDeployment).to(
              receive(:send_lti_request!).and_return(FakeHttpResponse.new(body: lti_payload))
            )
          end

          it 'keeps the active student visible' do
            subject
            expect(active_student.reload.hidden).to be false
          end

          it 'hides the student marked as Inactive in LMS' do
            subject
            expect(inactive_student.reload.hidden).to be true
          end

          it 'hides the student missing from the LMS payload' do
            subject
            expect(missing_student.reload.hidden).to be true
          end

          context 'when logging the hidden students' do
            let(:events) do
              capture_semantic_logger_events { sync }.select { |e| e.message == Logging::Messages::ROLES_HIDDEN }
            end

            def sync
              roster_sync(lti_deployment, [LtiDeployment::LTI_ROLES[:learner]],
                          can_create_users: true, can_create_roles: true)
            end

            it 'writes one entry with the ids of the hidden roles' do
              expect(events.size).to eq 1
              expect(events.first.payload).to match(course_id: course.id,
                                                    role_ids: contain_exactly(inactive_student.id, missing_student.id))
            end

            it 'leaves out a student who was already hidden' do
              inactive_student.update!(hidden: true)
              expect(events.first.payload[:role_ids]).to eq [missing_student.id]
            end

            it 'writes nothing when the sync is repeated' do
              sync
              expect(events).to be_empty
            end
          end

          it 'unhides a previously hidden student who becomes active again' do
            active_student.update!(hidden: true)
            subject
            expect(active_student.reload.hidden).to be false
          end

          it 'does not hide users who are not students (e.g., TAs) even if missing' do
            ta = create(:ta, course: course)
            create(:lti_user, user: ta.user, lti_client: lti_deployment.lti_client, lti_user_id: 'ta_lti_id')
            subject
            expect(Role.find(ta.id).hidden).to be false
          end
        end
      end

      context 'when updating existing users' do
        subject do
          roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner]],
                      can_create_users: true,
                      can_create_roles: true
        end

        let(:new_email) { 'updated_email@example.com' }
        let(:new_first) { 'UpdatedFirst' }
        let(:existing_id) { 'OLD_ID_123' }

        let(:memberships_with_updates) do
          [
            memberships[0].merge(
              email: new_email,
              given_name: new_first,
              message: [{
                LtiDeployment::LTI_CLAIMS[:custom] => { 'student_number' => '$Canvas.user.sisIntegrationId' }
              }]
            )
          ]
        end

        before do
          student.user.update!(id_number: existing_id)
          lti_payload = {
            id: '...',
            context: { id: '...', label: 'tst', title: 'test' },
            members: memberships_with_updates
          }.to_json

          allow_any_instance_of(LtiDeployment).to(
            receive(:send_lti_request!).and_return(FakeHttpResponse.new(body: lti_payload))
          )
        end

        it 'updates the first name of an existing user' do
          subject
          expect(student.user.reload.first_name).to eq(new_first)
        end

        it 'updates the email of an existing user' do
          subject
          expect(student.user.reload.email).to eq(new_email)
        end

        it 'does not overwrite an existing id_number with a Canvas placeholder' do
          subject
          expect(student.user.reload.id_number).to eq(existing_id)
        end

        context 'when the LMS provides a new valid id_number' do
          let(:new_valid_id) { 'NEW_ID_999' }
          let(:memberships_with_updates) do
            [
              memberships[0].merge(
                message: [{
                  LtiDeployment::LTI_CLAIMS[:custom] => { 'student_number' => new_valid_id }
                }]
              )
            ]
          end

          it 'updates the id_number with the new value' do
            subject
            expect(student.user.reload.id_number).to eq(new_valid_id)
          end
        end
      end

      context 'when handling student ID numbers' do
        subject do
          roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:ta], LtiDeployment::LTI_ROLES[:learner]],
                      can_create_users: true, can_create_roles: true
        end

        let(:placeholder_student_number) { '999111222' }
        let(:memberships_with_placeholder) do
          [
            { status: LtiDeployment::LTI_STATUSES[:active],
              name: student.user.display_name,
              given_name: student.user.first_name,
              family_name: student.user.last_name,
              lis_person_sourcedid: student.user.user_name,
              email: student.user.email,
              user_id: 'lti_user_id',
              roles: [LtiDeployment::LTI_ROLES[:learner]],
              message: [{
                LtiDeployment::LTI_CLAIMS[:custom] => { 'student_number' => placeholder_student_number }
              }] },
            memberships[1].merge(message: [{
              LtiDeployment::LTI_CLAIMS[:custom] => { 'student_number' => '$Canvas.user.sisIntegrationId' }
            }]),
            memberships[2].dup.except(:message)
          ]
        end

        before do
          lti_students_placeholder = { id: '...', context: { id: '...', label: 'tst1', title: 'test course' },
                                       members: memberships_with_placeholder }.to_json
          allow_any_instance_of(LtiDeployment).to(
            receive(:send_lti_request!).and_return(FakeHttpResponse.new(body: lti_students_placeholder))
          )
        end

        it 'correctly saves the student number for a valid user' do
          student.destroy!
          student.user.destroy!
          subject
          user = EndUser.find_by(user_name: student.user_name)
          expect(user.id_number).to eq(placeholder_student_number)
        end

        it 'sets the id_number to NULL for the LMS placeholder' do
          subject
          user = EndUser.find_by(user_name: 'second_username')
          expect(user.id_number).to be_nil
        end

        it 'sets the id_number to NULL when the custom claim is missing' do
          subject
          user = EndUser.find_by(user_name: 'third_username')
          expect(user.id_number).to be_nil
        end
      end

      context 'when the roster contains a Canvas Test Student' do
        subject do
          roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner]],
                      can_create_users: true,
                      can_create_roles: true
        end

        let(:test_student_lti_id) { 'canvas-test-student-id' }
        let(:memberships_with_test_student) do
          [
            {
              status: 'Active',
              name: 'Real Student',
              user_id: 'real-id',
              roles: [LtiDeployment::LTI_ROLES[:learner]],
              lis_person_sourcedid: 'real_student',
              given_name: 'Real',
              family_name: 'Student',
              email: 'real@example.com'
            },
            {
              status: 'Active',
              name: 'Test Student',
              user_id: test_student_lti_id,
              roles: [
                'http://purl.imsglobal.org/vocab/lis/v2/membership#Learner',
                'http://purl.imsglobal.org/vocab/lti/system/person#TestUser'
              ],
              lis_person_sourcedid: 'test_student',
              given_name: 'Test',
              family_name: 'Student',
              email: 'test@example.com'
            }
          ]
        end

        before do
          lti_payload = {
            id: '...',
            context: { id: '...', label: 'tst', title: 'test' },
            members: memberships_with_test_student
          }.to_json

          allow_any_instance_of(LtiDeployment).to(
            receive(:send_lti_request!).and_return(FakeHttpResponse.new(body: lti_payload))
          )
        end

        it 'syncs the real student' do
          subject
          expect(EndUser.exists?(user_name: 'real_student')).to be true
        end

        it 'filters out the Test Student' do
          subject
          expect(EndUser.exists?(user_name: 'test_student')).to be false
        end

        it 'does not create an LtiUser for the test student' do
          subject
          expect(LtiUser.exists?(lti_user_id: test_student_lti_id)).to be false
        end
      end
    end

    context 'when syncing learners and TAs' do
      before do
        allow_any_instance_of(LtiDeployment).to(
          receive(:send_lti_request!).and_return(FakeHttpResponse.new(body: lti_students))
        )
      end

      context 'when run by an admin user' do
        subject do
          roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner], LtiDeployment::LTI_ROLES[:ta]],
                      can_create_users: true, can_create_roles: true
        end

        it 'creates a new user' do
          subject
          expect(EndUser.count).to eq(3)
        end

        it 'does create tas' do
          subject
          expect(Ta.count).to eq(1)
        end

        it 'does not create instructors' do
          subject
          expect(Instructor.count).to eq(0)
        end

        it 'creates roles with an admin role' do
          subject
          expect(Student.count).to eq(2)
        end

        it 'creates lti users' do
          subject
          expect(LtiUser.count).to eq(3)
        end
      end

      context 'when run by an instructor' do
        subject do
          roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner], LtiDeployment::LTI_ROLES[:ta]],
                      can_create_users: true, can_create_roles: true
        end

        it 'does create users' do
          subject
          expect(EndUser.count).to eq(3)
        end

        it 'does create tas' do
          subject
          expect(Ta.count).to eq(1)
        end

        it 'does not create instructors' do
          subject
          expect(Instructor.count).to eq(0)
        end

        context 'with a new enduser' do
          before { create(:end_user, user_name: 'second_username') }

          it 'creates roles' do
            subject
            expect(Student.count).to eq(2)
          end

          it 'creates lti users' do
            subject
            expect(LtiUser.count).to eq(3)
          end
        end

        context 'when an enduser already exists' do
          let!(:existing_user) { create(:end_user, user_name: 'second_username', first_name: 'OldName') }

          it 'updates the existing user attributes' do
            subject
            expect(existing_user.reload.first_name).to eq('student.first_name')
          end
        end
      end
    end

    context 'when syncing learners, TAs, and instructors' do
      before do
        allow_any_instance_of(LtiDeployment).to(
          receive(:send_lti_request!).and_return(FakeHttpResponse.new(body: lti_students))
        )
      end

      context 'when run by an admin user' do
        subject do
          roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner], LtiDeployment::LTI_ROLES[:ta],
                                       LtiDeployment::LTI_ROLES[:instructor]],
                      can_create_users: true, can_create_roles: true
        end

        it 'creates a new user' do
          subject
          expect(EndUser.count).to eq(4)
        end

        it 'does create tas' do
          subject
          expect(Ta.count).to eq(1)
        end

        it 'does create instructors' do
          subject
          expect(Instructor.count).to eq(1)
        end

        it 'creates roles with an admin role' do
          subject
          expect(Student.count).to eq(2)
        end

        it 'creates lti users' do
          subject
          expect(LtiUser.count).to eq(4)
        end
      end

      context 'when run by an instructor' do
        subject do
          roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner], LtiDeployment::LTI_ROLES[:ta],
                                       LtiDeployment::LTI_ROLES[:instructor]],
                      can_create_users: true, can_create_roles: true
        end

        it 'does create users' do
          subject
          expect(EndUser.count).to eq(4)
        end

        it 'does create tas' do
          subject
          expect(Ta.count).to eq(1)
        end

        it 'does create instructors' do
          subject
          expect(Instructor.count).to eq(1)
        end

        context 'with a new enduser' do
          before { create(:end_user, user_name: 'second_username') }

          it 'creates roles' do
            subject
            expect(Student.count).to eq(2)
          end

          it 'creates lti users' do
            subject
            expect(LtiUser.count).to eq(4)
          end
        end
      end
    end

    context 'with paginated results' do
      subject do
        roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner], LtiDeployment::LTI_ROLES[:ta],
                                     LtiDeployment::LTI_ROLES[:instructor]],
                    can_create_users: true, can_create_roles: true
      end

      let(:url) { lti_service_namesrole.url }

      before do
        stub_request(:any, url).with(
          headers: {
            'Accept' => '*/*'
          }, body: {}
        ).to_return(body: { id: 'http://test.host/api/lti/courses/1/names_and_roles?role=Learner',
                            context: { id: '4dde05e8ca1973bcca9bffc13e1548820eee93a3',
                                       label: 'tst1', title: 'test course' }, members: memberships[0..1] }.to_json,
                    headers: { 'Link' => "<http://example.com?page=1>; rel='current',<#{url}?page=2>; rel='next',\
                      <#{url}?page=1>; rel='first',<#{url}?page=3>; rel='last'" })
        stub_request(:any, "#{url}?page=2").with(
          headers: {
            'Accept' => '*/*'
          }, body: {}
        ).to_return(body: { id: 'http://test.host/api/lti/courses/1/names_and_roles?role=Learner',
                            context: { id: '4dde05e8ca1973bcca9bffc13e1548820eee93a3',
                                       label: 'tst1', title: 'test course' }, members: [memberships[2]] }.to_json,
                    headers: { 'Link' => "<http://example.com?page=2>; rel='current',<#{url}?page=3>; rel='next',\
                      <#{url}?page=1>; rel='first',<#{url}?page=3>;" })
        stub_request(:any, "#{url}?page=3").with(
          headers: {
            'Accept' => '*/*'
          }, body: {}
        ).to_return(body: { id: 'http://test.host/api/lti/courses/1/names_and_roles?role=Learner',
                            context: { id: '4dde05e8ca1973bcca9bffc13e1548820eee93a3',
                                       label: 'tst1', title: 'test course' }, members: [memberships[3]] }.to_json,
                    headers: { 'Link' => "<http://example.com?page=3>; rel='current',<#{url}?page=1>;\
                      rel='first',<#{url}?page=3>; rel='last'" })
      end

      it 'does create users' do
        subject
        expect(EndUser.count).to eq(4)
      end

      it 'does create tas' do
        subject
        expect(Ta.count).to eq(1)
      end

      it 'does create instructors' do
        subject
        expect(Instructor.count).to eq(1)
      end

      context 'with a new enduser' do
        before { create(:end_user, user_name: 'second_username') }

        it 'creates roles' do
          subject
          expect(Student.count).to eq(2)
        end

        it 'creates lti users' do
          subject
          expect(LtiUser.count).to eq(4)
        end
      end
    end

    context 'with a next page link' do
      subject do
        roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner]], can_create_users: true, can_create_roles: true
      end

      let(:url) { lti_service_namesrole.url }
      let(:missing_student) { create(:student, course: course) }

      before do
        create(:lti_user, user: missing_student.user, lti_client: lti_deployment.lti_client)
        stub_request(:get, url).to_return(body: { members: [memberships[0]] }.to_json,
                                          headers: { 'Link' => "<#{next_url}>; rel=\"next\"" })
      end

      shared_examples 'a rejected next link' do
        it 'raises an error' do
          expect { subject }.to raise_error(RuntimeError, I18n.t('lti.roster_sync_invalid_next_link'))
        end

        it 'does not request the next link' do
          expect { subject }.to raise_error(RuntimeError)
          expect(a_request(:get, next_url)).not_to have_been_made
        end

        it 'does not hide students missing from the partial roster' do
          expect { subject }.to raise_error(RuntimeError)
          expect(missing_student.reload.hidden).to be false
        end
      end

      context 'when the link points to another host' do
        let(:next_url) { 'http://169.254.169.254/latest/meta-data' }

        it_behaves_like 'a rejected next link'
      end

      context 'when the link uses another scheme' do
        let(:next_url) { url.sub(/\Ahttps:/, 'http:') }

        it_behaves_like 'a rejected next link'
      end

      context 'when the link uses another port' do
        let(:next_url) { URI(url).tap { |uri| uri.port = 6379 }.to_s }

        it_behaves_like 'a rejected next link'
      end

      context 'when the link host is in upper case' do
        let(:next_url) { URI(url).tap { |uri| uri.host = uri.host.upcase }.to_s }

        # WebMock matches hosts in any case, so one stub serves both pages in turn.
        before do
          stub_request(:get, url).to_return({ body: { members: [memberships[0]] }.to_json,
                                              headers: { 'Link' => "<#{next_url}>; rel=\"next\"" } },
                                            { body: { members: [memberships[1]] }.to_json })
        end

        it 'follows the link' do
          subject
          expect(a_request(:get, url)).to have_been_made.twice
        end
      end

      context 'when the link always points back to the same page' do
        let(:next_url) { url }

        before { stub_const('LtiHelper::MAX_ROSTER_PAGES', 3) }

        it 'raises an error' do
          expect { subject }.to raise_error(RuntimeError, I18n.t('lti.roster_sync_too_many_pages', max: 3))
        end

        it 'stops after the maximum number of pages' do
          expect { subject }.to raise_error(RuntimeError)
          expect(a_request(:get, url)).to have_been_made.times(3)
        end
      end
    end

    context 'when the LMS host contains "next"' do
      subject do
        roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner]], can_create_users: true, can_create_roles: true
      end

      let(:url) { 'https://lms.nextu.example.com/api/names_and_roles' }
      let(:links) { "<#{url}>; rel=\"current\", <#{url}?page=2>; rel=\"next\"" }

      before do
        allow(Settings.lti).to receive(:domains).and_return(%w[lms.nextu.example.com])
        lti_service_namesrole.update!(url: url)
        stub_request(:get, url).to_return(body: { members: [memberships[0]] }.to_json, headers: { 'Link' => links })
        stub_request(:get, "#{url}?page=2").to_return(body: { members: [memberships[1]] }.to_json)
      end

      it 'follows the rel="next" link' do
        subject
        expect(a_request(:get, "#{url}?page=2")).to have_been_made.once
      end
    end

    context 'when the names and roles service url is outside the LMS domains' do
      subject { roster_sync lti_deployment, [LtiDeployment::LTI_ROLES[:learner]], can_create_users: true }

      let(:outside_url) { 'https://outside.example.com/api/lti/courses/1/names_and_roles' }

      before { lti_service_namesrole.update!(url: outside_url) }

      it 'raises an error and sends no request' do
        expect { subject }.to raise_error(LtiDeployment::UntrustedHostException)
        expect(a_request(:any, outside_url)).not_to have_been_made
      end
    end
  end

  describe '#get_assignment_grades' do
    let(:student1) { create(:student, course: course) }
    let!(:assessment) { create(:assignment_with_criteria_and_results, course: course) }
    let!(:assessment2) { create(:assignment_with_criteria_and_results, course: course) }

    context 'with lti user ids' do
      before do
        User.find_each do |usr|
          create :lti_user, user: usr, lti_client: lti_deployment.lti_client if LtiUser.find_by(user: usr).nil?
        end
        Result.joins(grouping: :assignment)
              .where('assignment.id': assessment.id).update!(released_to_students: true)
      end

      it 'successfully gets grades for an assignment with released grades' do
        expect(get_assignment_marks(lti_deployment, assessment)).not_to be_empty
      end

      it 'does not get unreleased grades' do
        expect(get_assignment_marks(lti_deployment, assessment2)).to be_empty
      end

      it 'does not get unreleased grades for an assignment with released grades' do
        Result.joins(grouping: :assignment)
              .where('assignment.id': assessment2.id).first.update!(released_to_students: true)
        expect(get_assignment_marks(lti_deployment, assessment2)).not_to be_empty
      end

      it 'does return a hash' do
        expect(get_assignment_marks(lti_deployment, assessment)).to be_instance_of(Hash)
      end

      it 'has float values' do
        expect(get_assignment_marks(lti_deployment, assessment).first[1]).to be_a(Numeric)
      end
    end

    context 'with some lti users' do
      before do
        create(:lti_user, user: User.first, lti_client: lti_deployment.lti_client)
        Result.joins(grouping: :assignment)
              .where('assignment.id': assessment.id).update!(released_to_students: true)
      end

      it 'does get grades for a user with an lti id' do
        expect(get_assignment_marks(lti_deployment, assessment)).not_to be_empty
      end
    end

    context 'when some students are inactive (hidden)' do
      let(:student1) { create(:student, course: course) }
      let(:student2) { create(:student, course: course) }
      let(:assignment) { create(:assignment, course: course) }

      let!(:grouping) do
        create(:grouping, assignment: assignment).tap do |g|
          create(:student_membership,
                 grouping: g,
                 role: student1,
                 membership_status: StudentMembership::STATUSES[:accepted])

          create(:student_membership,
                 grouping: g,
                 role: student2,
                 membership_status: StudentMembership::STATUSES[:accepted])
        end
      end

      before do
        create(:result,
               grouping: grouping,
               released_to_students: true,
               marking_state: Result::MARKING_STATES[:complete])

        student2.update!(hidden: true)

        [student1.user, student2.user].each do |usr|
          create(:lti_user, user: usr, lti_client: lti_deployment.lti_client)
        end
      end

      it 'does not include hidden students in the marks hash' do
        marks = get_assignment_marks(lti_deployment, assignment)

        id1 = student1.user.lti_users.first.lti_user_id
        id2 = student2.user.lti_users.first.lti_user_id

        expect(marks.keys).to include(id1)
        expect(marks.keys).not_to include(id2)
      end
    end
  end

  describe '#get_grade_entry_form_marks' do
    let!(:assessment) do
      create(:student, course: course)  # :grade_entry_form_with_data only populates marks for existing students
      create(:grade_entry_form_with_data, course: course)
    end

    context 'with lti user ids' do
      before do
        User.find_each { |usr| create(:lti_user, user: usr, lti_client: lti_deployment.lti_client) }
      end

      it 'does not get unreleased grades' do
        expect(get_grade_entry_form_marks(lti_deployment, assessment)).to be_empty
      end

      it 'does get released grades for an assignment with released grades' do
        assessment.grade_entry_students.first.update!(released_to_student: true)
        expect(get_grade_entry_form_marks(lti_deployment, assessment)).not_to be_empty
      end

      it 'does get all released grades' do
        assessment.grade_entry_students.all.update!(released_to_student: true)
        expect(get_grade_entry_form_marks(lti_deployment,
                                          assessment).length).to eq(assessment.grade_entry_students.count)
      end

      it 'does return a hash' do
        assessment.grade_entry_students.all.update!(released_to_student: true)
        expect(get_grade_entry_form_marks(lti_deployment, assessment)).to be_instance_of(Hash)
      end

      it 'has float values' do
        assessment.grade_entry_students.all.update!(released_to_student: true)
        expect(get_grade_entry_form_marks(lti_deployment, assessment).first[1]).to be_a(Numeric)
      end
    end

    context 'with students with no lti user' do
      it 'does not return any grades' do
        assessment.grade_entry_students.first.update!(released_to_student: true)
        expect(get_grade_entry_form_marks(lti_deployment, assessment)).to be_empty
      end
    end

    context 'with some lti users' do
      before { create(:lti_user, user: User.first, lti_client: lti_deployment.lti_client) }

      it 'does get grades for a user with an lti id' do
        assessment.grade_entry_students.first.update!(released_to_student: true)
        expect(get_grade_entry_form_marks(lti_deployment, assessment)).not_to be_empty
      end
    end
  end

  describe 'grade_sync' do
    let(:student) { create(:student) }
    let!(:assessment) { create(:assignment_with_criteria_and_results, course: course) }
    let(:scope) { [LtiDeployment::LTI_SCOPES[:score], LtiDeployment::LTI_SCOPES[:results]] }
    let(:result_score) { 0.83 }
    let(:result_max) { 1 }
    let(:user_id) { '5323497' }

    before do
      create(:lti_service_lineitem, lti_deployment: lti_deployment)
      create(:lti_line_item, assessment: assessment, lti_deployment: lti_deployment)

      Result.joins(grouping: :assignment)
            .where('assignment.id': assessment.id).update!(released_to_students: true)
      User.find_each { |usr| create(:lti_user, user: usr, lti_client: lti_deployment.lti_client) }
      allow_any_instance_of(LtiHelper).to(receive(:create_or_update_lti_assessment)
                                            .and_return(FakeHttpResponse.new(
                                                          body: { id: 'https://test.example.com/line_items/1' }.to_json
                                                        )))
      allow_any_instance_of(LtiHelper).to(receive(:get_current_results)).and_return(FakeHttpResponse.new(body: [{
        id: 'https://lms.example.com/context/2923/lineitems/1/results/5323497',
        scoreOf: 'https://lms.example.com/context/2923/lineitems/1',
        userId: user_id,
        resultScore: result_score,
        resultMaximum: result_max,
        comment: 'This is exceptional work.'
      }].to_json))
      allow(lti_deployment).to(
        receive(:send_lti_request!).and_return(
          FakeHttpResponse.new(body: { result: 'https://test.example.com/results/1' }.to_json)
        )
      )
    end

    it 'does send grades' do
      expect(grade_sync(lti_deployment, assessment)).not_to be_empty
    end

    context 'when there are already grades on the LMS' do
      let(:lti_user) { create(:lti_user, user: student.user, lti_client: LtiClient.first) }

      it 'does not send grades that are the same' do
        expect(lti_deployment).to receive(:send_lti_request!).exactly(3).times
        grade_sync(lti_deployment, assessment)
      end
    end

    context 'when the line item url is outside the LMS domains' do
      before do
        LtiLineItem.find_by(assessment: assessment).update!(lti_line_item_id: 'https://outside.example.com/lineitems/1')
        allow(lti_deployment).to receive(:send_lti_request!).and_call_original
      end

      it 'raises an error and sends no scores' do
        expect { grade_sync(lti_deployment, assessment) }.to raise_error(LtiDeployment::UntrustedHostException)
        expect(a_request(:any, /outside\.example\.com/)).not_to have_been_made
      end
    end
  end

  describe '#get_current_results' do
    let(:line_item) { create(:lti_line_item, lti_deployment: lti_deployment) }
    let(:auth_data) { { 'token_type' => 'Bearer', 'access_token' => 'access_token' } }

    context 'when the line item url is outside the LMS domains' do
      before { line_item.update!(lti_line_item_id: 'https://outside.example.com/lineitems/1') }

      it 'raises an error and sends no request' do
        expect { get_current_results(line_item, auth_data, [scope]) }.to raise_error(LtiDeployment::UntrustedHostException)
        expect(a_request(:any, /outside\.example\.com/)).not_to have_been_made
      end
    end
  end

  describe '#create_or_update_lti_assessment' do
    subject { create_or_update_lti_assessment(lti_deployment, assessment) }

    let(:assessment) { create(:assignment) }

    before do
      create(:lti_service_lineitem, lti_deployment: lti_deployment)
      allow(lti_deployment).to(receive(:send_lti_request!)
                                 .and_return(FakeHttpResponse.new(
                                               body: { id: 'https://test.example.com/lineitems/1' }.to_json
                                             )))
    end

    it 'does create a line item' do
      subject
      expect(LtiLineItem.count).to eq(1)
    end

    it 'sends JSON body with correct LTI AGS Content-Type' do
      allow(lti_deployment).to receive(:send_lti_request!) do |req, *|
        expect(req.content_type).to eq('application/vnd.ims.lis.v2.lineitem+json')
        body = JSON.parse(req.body)
        expect(body).to include(
          'label' => assessment.description,
          'resourceId' => assessment.short_identifier,
          'scoreMaximum' => assessment.max_mark.to_f
        )
        FakeHttpResponse.new(body: { id: 'https://test.example.com/lineitems/1' }.to_json)
      end
      subject
    end

    it 'includes endDateTime in the request payload' do
      allow(lti_deployment).to receive(:send_lti_request!) do |req, *|
        body = JSON.parse(req.body)
        expect(body).to include('endDateTime' => assessment.due_date.iso8601)
        FakeHttpResponse.new(body: { id: 'https://test.example.com/lineitems/1' }.to_json)
      end
      subject
    end

    context 'when the assessment has no due date' do
      let(:assessment) { create(:grade_entry_form, due_date: nil) }

      it 'does not include endDateTime in the payload' do
        allow(lti_deployment).to receive(:send_lti_request!) do |req, *|
          body = JSON.parse(req.body)
          expect(body).not_to have_key('endDateTime')
          FakeHttpResponse.new(body: { id: 'https://test.example.com/lineitems/1' }.to_json)
        end
        subject
      end
    end

    context 'when a line item already exists' do
      let!(:line_item) { create(:lti_line_item, lti_deployment: lti_deployment, assessment: assessment) }

      it 'sends the PUT request to the line item url' do
        expect(lti_deployment).to receive(:send_lti_request!)
          .with(an_instance_of(Net::HTTP::Put), URI(line_item.lti_line_item_id), anything, anything)
          .and_return(FakeHttpResponse.new(body: { id: line_item.lti_line_item_id }.to_json))
        subject
      end

      context 'when the line item url is outside the LMS domains' do
        before do
          line_item.update!(lti_line_item_id: 'https://outside.example.com/lineitems/1')
          allow(lti_deployment).to receive(:send_lti_request!).and_call_original
        end

        it 'raises an error and sends no request' do
          expect { subject }.to raise_error(LtiDeployment::UntrustedHostException)
          expect(a_request(:any, /outside\.example\.com/)).not_to have_been_made
        end
      end

      it 'does not create a new line item' do
        expect { subject }.not_to(change { LtiLineItem.count })
      end

      it 'does update the line item id' do
        subject
        expect(LtiLineItem.first.lti_line_item_id).to eq('https://test.example.com/lineitems/1')
      end

      it 'sends a PUT request with JSON body and endDateTime' do
        allow(lti_deployment).to receive(:send_lti_request!) do |req, *|
          expect(req).to be_a(Net::HTTP::Put)
          expect(req.content_type).to eq('application/vnd.ims.lis.v2.lineitem+json')
          body = JSON.parse(req.body)
          expect(body).to include('endDateTime' => assessment.due_date.iso8601)
          FakeHttpResponse.new(body: { id: 'https://test.example.com/lineitems/1' }.to_json)
        end
        subject
      end
    end

    context 'when updating a line item without a due date' do
      let(:assessment) { create(:grade_entry_form, due_date: nil) }

      before { create(:lti_line_item, lti_deployment: lti_deployment, assessment: assessment) }

      it 'sends a PUT request without endDateTime' do
        allow(lti_deployment).to receive(:send_lti_request!) do |req, *|
          expect(req).to be_a(Net::HTTP::Put)
          body = JSON.parse(req.body)
          expect(body).not_to have_key('endDateTime')
          FakeHttpResponse.new(body: { id: 'https://test.example.com/lineitems/1' }.to_json)
        end
        subject
      end
    end
  end
end
