describe AutotestResetUrlJob do
  include AutomatedTestsHelper

  let(:host_with_port) { 'http://localhost:3000' }
  let(:url) { 'http://example.com' }
  let(:course) { create(:course) }

  describe '.js_update_form' do
    it 'writes the url as a JSON string' do
      expect(AutotestResetUrlJob.js_update_form('http://example.com')).to include('.value="http://example.com"')
    end

    it 'writes an empty string for a blank url and hides the connection controls' do
      js = AutotestResetUrlJob.js_update_form('')
      expect(js).to include('.value=""')
      expect(js).to include("className='no-display'")
    end

    it 'escapes a double quote so the url cannot end the string' do
      js = AutotestResetUrlJob.js_update_form('x"; alert(1); //')
      expect(js).to include('.value="x\\"; alert(1); //"')
    end

    it 'escapes a closing script tag' do
      js = AutotestResetUrlJob.js_update_form('http://a.com/</script><script>alert(1)</script>')
      expect(js).not_to include('</script>')
      expect(js).to include('\\u003c/script\\u003e')
    end
  end

  context 'when running as a background job' do
    let(:job_args) { [course, url, host_with_port] }

    it_behaves_like 'background job'
  end

  context 'when running as a foreground job' do
    subject { AutotestResetUrlJob.perform_now(course, url, host_with_port, refresh: refresh) }

    let(:refresh) { false }

    before do
      allow_any_instance_of(AutotestSetting).to receive(:register).and_return(1)
      allow_any_instance_of(AutotestSetting).to receive(:get_schema).and_return('{}')
      allow_any_instance_of(AutotestSetting).to receive(:update_settings)
    end

    shared_examples 'resets test runs only for the course' do
      def create_test_run(test_run_course, autotest_test_id)
        create(:test_run, status: :in_progress, autotest_test_id: autotest_test_id,
                          grouping: create(:grouping, assignment: create(:assignment, course: test_run_course)),
                          role: create(:instructor, course: test_run_course))
      end

      let!(:test_run) { create_test_run(course, 1) }
      let!(:other_test_run) { create_test_run(create(:course), 2) }

      it 'should cancel in progress test runs for the course' do
        subject
        expect(test_run.reload.status).to eq 'cancelled'
      end

      it 'should reset the autotest_test_id of test runs for the course' do
        subject
        expect(test_run.reload.autotest_test_id).to be_nil
      end

      it 'should not change test runs for other courses' do
        subject
        expect(other_test_run.reload).to have_attributes(status: 'in_progress', autotest_test_id: 2)
      end
    end

    context 'when the url is not a web address' do
      let(:url) { 'file:///etc/passwd' }

      it 'raises an error and leaves the course setting unchanged' do
        expect { subject }.to raise_error(ActiveRecord::RecordInvalid)
        expect(course.reload.autotest_setting).to be_nil
      end
    end

    context 'when http is not allowed for the autotester' do
      let(:url) { 'http://example.com' }

      before { allow(Settings.autotest).to receive(:allow_http).and_return(false) }

      it 'raises an error for a new http url and leaves the course setting unchanged' do
        expect { subject }.to raise_error(ActiveRecord::RecordInvalid)
        expect(course.reload.autotest_setting).to be_nil
      end

      it 'links the course to an http autotester saved before the rule' do
        setting = build(:autotest_setting, url: url).tap { |s| s.save!(validate: false) }
        subject
        expect(course.reload.autotest_setting).to eq setting
      end
    end

    context 'when the url host is off the autotest domains list' do
      let(:old_setting) { create(:autotest_setting, url: 'http://autotest.example.com') }

      before do
        course.update!(autotest_setting: old_setting)
        allow(Settings.autotest).to receive(:domains).and_return(%w[autotest.example.com])
      end

      it 'raises an error and leaves the course setting unchanged' do
        expect { subject }.to raise_error(ActiveRecord::RecordInvalid)
        expect(course.reload.autotest_setting).to eq old_setting
      end
    end

    context 'when no autotest setting already exists for that url' do
      it 'should create a new autotest setting' do
        expect { subject }.to(change { AutotestSetting.where(url: url).count }.from(0).to(1))
      end

      it 'should associate the new setting with the course' do
        subject
        expect(course.reload.autotest_setting.url).to eq url
      end

      context 'when assignments exist for the course' do
        before do
          3.times do |i|
            create(:assignment, course: course, assignment_properties_attributes: { remote_autotest_settings_id: i })
          end
        end

        it 'should reset the remote_autotest_settings_id for all assignments' do
          subject
          expect(course.assignments.pluck(:remote_autotest_settings_id).compact).to be_empty
        end
      end
    end

    context 'when an autotest setting exists for that url' do
      let(:old_url) { url }

      before { course.update! autotest_setting_id: create(:autotest_setting, url: old_url).id }

      it 'should not create a new autotest setting' do
        expect { subject }.not_to(change { AutotestSetting.where(url: url).count })
      end

      it 'should not change the association' do
        subject
        expect(course.reload.autotest_setting.url).to eq url
      end

      context 'when assignments exist for the course' do
        before do
          3.times do |i|
            create(:assignment, course: course, assignment_properties_attributes: { remote_autotest_settings_id: i })
          end
        end

        it 'should not reset the remote_autotest_settings_id for all assignments' do
          subject
          expect(course.assignments.pluck(:remote_autotest_settings_id).to_set).to contain_exactly(0, 1, 2)
        end
      end

      context 'when refresh is true' do
        let(:refresh) { true }

        it 'should call update_credentials' do
          expect_any_instance_of(AutotestResetUrlJob).to receive(:update_credentials)
          subject
        end

        context 'when test runs exist' do
          before { allow_any_instance_of(AutotestResetUrlJob).to receive(:update_credentials) }

          it_behaves_like 'resets test runs only for the course'
        end

        context 'when assignments exist for the course and all have autotest settings' do
          before do
            allow_any_instance_of(AutotestResetUrlJob).to receive(:update_credentials)
            3.times do |i|
              create(:assignment, course: course, assignment_properties_attributes: { remote_autotest_settings_id: i,
                                                                                      autotest_settings: '{}' })
            end
          end

          it 'should update the remote_autotest_settings_id for all assignments' do
            expect(AutotestSpecsJob).to receive(:perform_now).exactly(3).times
            subject
          end

          it 'should updated call AutotestSpecsJob with the right arguments' do
            allow(AutotestSpecsJob).to receive(:perform_now) do |_url, assignment, test_specs|
              expect(test_specs).to eq autotest_settings_for(assignment)
            end
            subject
          end
        end

        context 'when assignments exist for the course and some have autotest settings' do
          before do
            allow_any_instance_of(AutotestResetUrlJob).to receive(:update_credentials)
            2.times do |i|
              create(:assignment, course: course, assignment_properties_attributes: { remote_autotest_settings_id: i,
                                                                                      autotest_settings: '{}' })
            end
            create(:assignment, course: course)
          end

          it 'should update the remote_autotest_settings_id for all assignments' do
            expect(AutotestSpecsJob).to receive(:perform_now).twice
            subject
          end
        end
      end

      context 'when the autotest setting is changed' do
        let(:old_url) { 'http://example.com/other' }

        it 'should associate the new setting with the course' do
          subject
          expect(course.reload.autotest_setting.url).to eq url
        end

        it_behaves_like 'resets test runs only for the course'

        context 'when assignments exist for the course and all have autotest settings' do
          before do
            3.times do |i|
              create(:assignment, course: course, assignment_properties_attributes: { remote_autotest_settings_id: i,
                                                                                      autotest_settings: '{}' })
            end
          end

          it 'should update the remote_autotest_settings_id for all assignments' do
            expect(AutotestSpecsJob).to receive(:perform_now).exactly(3).times
            subject
          end
        end

        context 'when updating the test settings for an assignment fails' do
          let!(:assignment) do
            create(:assignment, course: course, assignment_properties_attributes: { autotest_settings: '{}' })
          end
          let(:job) { AutotestResetUrlJob.new(course, url, host_with_port, refresh: refresh) }

          before { allow(AutotestSpecsJob).to receive(:perform_now).and_raise(StandardError, 'connection refused') }

          it 'stores the error in the job status' do
            message = I18n.t('automated_tests.job_messages.resetting_test_settings_error',
                             short_identifier: assignment.short_identifier, error: 'connection refused')
            expect { job.perform_now }.to raise_error(message)
            expect(job.status.to_h).to include(status: :failed, exception: { class: 'RuntimeError', message: message })
          end
        end

        context 'when assignments exist for the course and some have autotest settings' do
          before do
            2.times do |i|
              create(:assignment, course: course, assignment_properties_attributes: { remote_autotest_settings_id: i,
                                                                                      autotest_settings: '{}' })
            end
            create(:assignment, course: course)
          end

          it 'should update the remote_autotest_settings_id for all assignments' do
            expect(AutotestSpecsJob).to receive(:perform_now).twice
            subject
          end
        end

        context 'when the autotest setting is changed to a blank value' do
          let(:url) { '' }
          let(:old_url) { 'http://example.com' }

          it 'should associate the course with no autotest settings' do
            subject
            expect(course.reload.autotest_setting).to be_nil
          end

          it_behaves_like 'resets test runs only for the course'

          it 'should reset the remote_autotest_settings_id for all assignments' do
            subject
            expect(course.assignments.pluck(:remote_autotest_settings_id).compact).to be_empty
          end
        end
      end
    end
  end
end
