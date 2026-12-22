# Policy for LTI controller
class LtiDeploymentPolicy < ApplicationPolicy
  skip_pre_check :role_exists?

  default_rule :manage?
  alias_rule :create_course?, to: :choose_course?

  def manage?
    real_user.end_user? || real_user.admin_user?
  end

  # A course is linked to, or created for, a deployment that has none yet. The controller also checks that the user
  # launched the deployment from the LMS with a privileged role (see LtiDeploymentsController#check_lti_launch_role).
  def choose_course?
    check?(:manage?) && record.course.nil?
  end
end
