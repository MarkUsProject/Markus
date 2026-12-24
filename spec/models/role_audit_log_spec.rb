describe 'Role audit logging' do
  let(:course) { create(:course) }

  # The log entries with the given message written while running the block
  def events_for(message, &)
    capture_semantic_logger_events(&).select { |event| event.message == message }
  end

  describe 'creating a role' do
    it 'logs one entry with the ids and the audited fields' do
      user = create(:end_user)
      events = events_for(Logging::Messages::ROLE_CREATED) { create(:student, user: user, course: course, grace_credits: 2) }
      expect(events.size).to eq 1
      expect(events.first.payload).to eq(role_id: Role.last.id, role_type: 'Student', user_id: user.id,
                                         course_id: course.id, hidden: false, section_id: nil, grace_credits: 2)
    end

    it 'includes the first permissions of a new TA' do
      events = events_for(Logging::Messages::ROLE_CREATED) { create(:ta, course: course) }
      expect(events.first.payload[:grader_permission])
        .to eq('manage_assessments' => false, 'manage_submissions' => false, 'run_tests' => false)
    end
  end

  describe 'updating a role' do
    let!(:student) { create(:student, course: course) }

    it 'logs the old and new values of a changed audited field' do
      events = events_for(Logging::Messages::ROLE_UPDATED) { student.update!(hidden: true) }
      expect(events.size).to eq 1
      expect(events.first.payload).to eq(role_id: student.id, role_type: 'Student', user_id: student.user_id,
                                         course_id: course.id, changes: { 'hidden' => { old: false, new: true } })
    end

    it 'logs a change of grace credits and of section' do
      section = create(:section, course: course)
      events = events_for(Logging::Messages::ROLE_UPDATED) { student.update!(grace_credits: 3, section: section) }
      expect(events.first.payload[:changes].keys).to contain_exactly('grace_credits', 'section_id')
    end

    it 'writes nothing when only an email preference changes' do
      events = events_for(Logging::Messages::ROLE_UPDATED) { student.update!(receives_results_emails: true) }
      expect(events).to be_empty
    end

    it 'writes nothing when nothing changes' do
      events = events_for(Logging::Messages::ROLE_UPDATED) { student.save! }
      expect(events).to be_empty
    end
  end

  describe 'deleting a role' do
    %i[student instructor ta].each do |kind|
      it "logs one entry for a #{kind}" do
        role = create(kind, course: course)
        events = events_for(Logging::Messages::ROLE_DELETED) { role.destroy! }
        expect(events.size).to eq 1
        expect(events.first.payload).to eq(role_id: role.id, role_type: role.type, user_id: role.user_id,
                                           course_id: course.id)
      end
    end
  end

  describe 'changing the permissions of a TA' do
    let!(:ta) { create(:ta, course: course) }

    it 'logs the old and new values of the changed flags' do
      events = events_for(Logging::Messages::GRADER_PERMISSION_UPDATED) do
        ta.grader_permission.update!(run_tests: true)
      end
      expect(events.size).to eq 1
      expect(events.first.payload).to eq(role_id: ta.id, course_id: course.id,
                                         changes: { 'run_tests' => { old: false, new: true } })
    end

    it 'logs once when the change comes through the nested attributes of the TA' do
      events = events_for(Logging::Messages::GRADER_PERMISSION_UPDATED) do
        ta.update!(grader_permission_attributes: { id: ta.grader_permission.id, manage_submissions: true })
      end
      expect(events.size).to eq 1
    end

    it 'writes nothing when no flag changes' do
      events = events_for(Logging::Messages::GRADER_PERMISSION_UPDATED) { ta.grader_permission.save! }
      expect(events).to be_empty
    end
  end
end
