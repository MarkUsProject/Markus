# Contains the grader permissions for a particular grader
# rubocop:disable Layout/LineLength, Lint/RedundantCopDisableDirective
# == Schema Information
#
# Table name: grader_permissions
#
#  id                 :bigint           not null, primary key
#  manage_assessments :boolean          default(FALSE), not null
#  manage_submissions :boolean          default(FALSE), not null
#  run_tests          :boolean          default(FALSE), not null
#  created_at         :datetime
#  updated_at         :datetime
#  role_id            :bigint           not null
#
# Indexes
#
#  index_grader_permissions_on_role_id  (role_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (role_id => roles.id)
#
# rubocop:enable Layout/LineLength, Lint/RedundantCopDisableDirective
class GraderPermission < ApplicationRecord
  belongs_to :ta, class_name: 'Ta', foreign_key: :role_id, inverse_of: :grader_permission
  has_one :course, through: :ta

  validates :manage_assessments, inclusion: { in: [true, false] }
  validates :manage_submissions, inclusion: { in: [true, false] }
  validates :run_tests, inclusion: { in: [true, false] }

  AUDITED_FIELDS = %w[manage_assessments manage_submissions run_tests].freeze

  after_update_commit :log_permission_updated

  private

  def log_permission_updated
    changes = saved_changes.slice(*AUDITED_FIELDS).transform_values { |old, new| { old: old, new: new } }
    return if changes.empty?
    logger.info(Logging::Messages::GRADER_PERMISSION_UPDATED, role_id: role_id, course_id: ta.course_id,
                                                              changes: changes)
  end
end
