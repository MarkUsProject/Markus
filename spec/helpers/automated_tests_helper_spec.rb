describe AutomatedTestsHelper do
  include ApplicationHelper

  describe '.update_test_groups_from_specs' do
    subject { update_test_groups_from_specs assignment, specs }

    let(:assignment) { create(:assignment) }
    let(:criterion) { build(:flexible_criterion, assignment: assignment) }
    let(:specs) do
      { 'testers' => [
        {
          'test_data' => [{
            'extra_info' => {
              'test_group_id' => test_group_id,
              'criterion' => nil
            }
          }]
        }
      ] }
    end

    context 'when the test group exists' do
      let!(:test_group_id) { create(:test_group, assignment: assignment).id }

      it 'should not create a new test group' do
        expect { subject }.not_to(change { assignment.test_groups.count })
      end

      it 'should use the existing test group id' do
        subject
        expect(specs['testers'][0]['test_data'][0]).to eq test_group_id
      end
    end

    context 'when the test group does not exist' do
      let(:test_group_id) { nil }

      it 'should create a new test group' do
        expect { subject }.to change { assignment.test_groups.count }.from(0).to(1)
      end

      it 'should use the newly created test group id' do
        subject
        expect(specs['testers'][0]['test_data'][0]).to eq assignment.test_groups.first.id
      end
    end

    context 'when the criterion exists' do
      let(:test_group_id) { create(:test_group, assignment: assignment).id }
      let(:specs) do
        { 'testers' => [
          {
            'test_data' => [{
              'extra_info' => {
                'test_group_id' => test_group_id,
                'criterion' => criterion.name
              }
            }]
          }
        ] }
      end

      before { criterion.save }

      it 'should use the criterion' do
        subject
        expect(assignment.test_groups.first.criterion).to eq criterion
      end
    end

    context 'when the criterion does not exist' do
      let!(:test_group_id) { create(:test_group, assignment: assignment).id }
      let(:specs_with_bad_criterion) do
        { 'testers' => [
          {
            'test_data' => [{
              'extra_info' => {
                'test_group_id' => test_group_id,
                'criterion' => 'nonexistent_criterion'
              }
            }]
          }
        ] }
      end

      it 'raises with the invalid criterion name' do
        expect { update_test_groups_from_specs(assignment, specs_with_bad_criterion) }
          .to raise_error(/Unable to find a criterion with name/)
      end

      it 'does not persist any changes' do
        begin
          update_test_groups_from_specs(assignment, specs_with_bad_criterion)
        rescue StandardError
          nil
        end
        expect(assignment.reload.autotest_settings).to be_nil
      end
    end
  end

  describe '.autotest_specs_errors' do
    subject { autotest_specs_errors assignment, specs }

    let(:assignment) { create(:assignment) }
    let(:schema) { file_fixture('automated_tests/py_custom_testers.json').read }
    let(:specs) do
      { 'testers' => [{ 'tester_type' => 'py',
                        'env_data' => { 'python_version' => '3.13' },
                        'test_data' => [{ 'category' => ['instructor'], 'script_files' => ['tests.py'],
                                          'extra_info' => { 'name' => 'Group 1' } }] }] }
    end

    before do
      allow_any_instance_of(AutotestSetting).to(
        receive(:send_request!).and_return(FakeHttpResponse.new(body: { api_key: 'someapikey' }.to_json))
      )
      assignment.course.update!(autotest_setting: create(:autotest_setting))
      assignment.course.autotest_setting.update!(schema: schema)
      FileUtils.mkdir_p assignment.autotest_files_dir
      File.write(File.join(assignment.autotest_files_dir, 'tests.py'), '')
    end

    it 'returns no errors for valid specs' do
      expect(subject).to be_empty
    end

    it 'fills in defaults before checking, like the autotester' do
      specs['testers'][0]['env_data'].delete('python_version')
      expect(subject).to be_empty
    end

    it 'leaves the given specs unchanged' do
      specs['testers'][0]['env_data'].delete('python_version')
      expect { subject }.not_to(change { specs })
    end

    it 'fills in empty lists and objects before checking, like the autotester' do
      specs['testers'][0]['test_data'][0].delete('category')
      expect(subject).to be_empty
    end

    it 'accepts any extra test group info, like the autotester' do
      specs['testers'][0]['test_data'][0]['extra_info'] = {}
      expect(subject).to be_empty
    end

    it 'checks with draft 7 rules, like the autotester' do
      specs['testers'][0]['test_data'][0].merge!('tester' => 'pytest', 'output_verbosity' => 2)
      expect(subject).to be_empty
    end

    it 'reports specs that are not an object' do
      expect(autotest_specs_errors(assignment, [])).to contain_exactly(include('root'))
    end

    it 'accepts any test category, like the autotester' do
      specs['testers'][0]['test_data'][0]['category'] = ['admin']
      expect(subject).to be_empty
    end

    it 'reports a value the schema does not allow' do
      specs['testers'][0]['env_data']['python_version'] = '3.8'
      expect(subject).to contain_exactly(include('/testers/0/env_data/python_version'))
    end

    it 'reports a script file that is not one of the assignment files' do
      specs['testers'][0]['test_data'][0]['script_files'] = ['other.py']
      expect(subject).to contain_exactly(include('/testers/0/test_data/0/script_files/0'))
    end

    it 'reports an unknown tester type' do
      specs['testers'][0]['tester_type'] = 'cobol'
      expect(subject).to contain_exactly(include('/testers/0/tester_type'))
    end

    it 'reports missing testers' do
      expect(autotest_specs_errors(assignment, {})).to contain_exactly(include('testers'))
    end

    it 'reports at most three errors' do
      specs['testers'] = Array.new(5) { { 'tester_type' => 'custom', 'test_data' => [] } }
      expect(subject.size).to eq 3
    end

    context 'when the course has no autotester' do
      before { assignment.course.update!(autotest_setting: nil) }

      it 'returns no errors' do
        expect(subject).to be_empty
      end
    end

    context 'when the schema is empty' do
      let(:schema) { '{}' }

      it 'returns no errors' do
        expect(subject).to be_empty
      end
    end

    context 'when the schema has no tester schemas' do
      let(:schema) { { definitions: { files_list: {}, test_data_categories: {} } }.to_json }

      it 'returns no errors' do
        expect(subject).to be_empty
      end
    end
  end
end
