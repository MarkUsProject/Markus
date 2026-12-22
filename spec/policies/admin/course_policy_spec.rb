describe Admin::CoursePolicy do
  let(:user) { role.user }
  let(:role) { nil }
  let(:context) { { role: role, real_user: user } }

  describe_rule :manage? do
    succeed 'user is an admin user' do
      let(:user) { build(:admin_user) }
    end
    failed 'role is an instructor' do
      let(:role) { build(:instructor) }
    end
    failed 'user is a test server' do
      let(:user) { build(:autotest_user) }
      let(:role) { nil }
    end
    failed 'role is a ta' do
      let(:role) { build(:ta) }
    end
    failed 'role is a student' do
      let(:role) { build(:student) }
    end
  end

  context 'when a rule has no admin check of its own' do
    subject { policy_class.new(**context).apply(:unchecked?) }

    let(:policy_class) do
      Class.new(described_class) do
        def unchecked?
          true
        end
      end
    end

    context 'when the user is an admin user' do
      let(:user) { build(:admin_user) }

      it { is_expected.to be true }
    end

    context 'when the user is an instructor' do
      let(:role) { build(:instructor) }

      it { is_expected.to be false }
    end
  end
end
