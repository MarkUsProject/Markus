describe LtiDeploymentPolicy do
  let(:deployment) { create(:lti_deployment) }
  let(:user) { create(:end_user) }
  let(:policy) { LtiDeploymentPolicy.new(deployment, real_user: user, user: user) }

  %i[choose_course? create_course?].each do |rule|
    describe rule.to_s do
      it 'allows a user for a deployment that is waiting for a course' do
        expect(policy.apply(rule)).to be true
      end

      it 'denies a deployment that is linked to a course already' do
        deployment.update!(course: create(:course))
        expect(policy.apply(rule)).to be false
      end

      it 'denies the autotest user' do
        policy = LtiDeploymentPolicy.new(deployment, real_user: create(:autotest_user))
        expect(policy.apply(rule)).to be false
      end
    end
  end
end
