# Model representing a user's role in a given course.
# rubocop:disable Layout/LineLength, Lint/RedundantCopDisableDirective
# == Schema Information
#
# Table name: roles
#
#  id                      :bigint           not null, primary key
#  grace_credits           :integer          default(0), not null
#  hidden                  :boolean          default(FALSE), not null
#  receives_invite_emails  :boolean          default(FALSE), not null
#  receives_results_emails :boolean          default(FALSE), not null
#  type                    :string           not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  course_id               :bigint           not null
#  section_id              :bigint
#  user_id                 :bigint           not null
#
# Indexes
#
#  index_roles_on_course_id              (course_id)
#  index_roles_on_section_id             (section_id)
#  index_roles_on_user_id_and_course_id  (user_id,course_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (course_id => courses.id)
#  fk_rails_...  (section_id => sections.id)
#  fk_rails_...  (user_id => users.id)
#
# rubocop:enable Layout/LineLength, Lint/RedundantCopDisableDirective
class Role < ApplicationRecord
  scope :active, -> { where(hidden: false) }
  scope :inactive, -> { where(hidden: true) }
  belongs_to :user, inverse_of: :roles
  belongs_to :course, inverse_of: :roles
  accepts_nested_attributes_for :user
  delegate_missing_to :user

  # Group relationships
  has_many :memberships
  has_many :groupings, through: :memberships
  has_many :notes, as: :noteable, dependent: :destroy
  has_many :annotations, as: :creator
  has_many :test_runs, dependent: :destroy
  has_many :split_pdf_logs
  has_many :assessments, through: :course
  has_many :tags
  has_many :last_updated_marks, class_name: 'Mark', foreign_key: 'last_updated_by_id', inverse_of: :last_updated_by,
                                dependent: :nullify
  has_many :last_updated_grades, class_name: 'Grade', foreign_key: 'last_updated_by_id', inverse_of: :last_updated_by,
                                 dependent: :nullify

  validates :type, presence: true, format: { with: /\AStudent|Instructor|Ta|AdminRole\z/ }
  validates :grace_credits, presence: true
  validates :hidden, inclusion: { in: [true, false] }
  validates :receives_invite_emails, inclusion: { in: [true, false] }
  validates :receives_results_emails, inclusion: { in: [true, false] }
  validates :user_id, uniqueness: { scope: :course_id }
  after_update_commit :update_repo_permissions
  after_create_commit :log_role_created
  after_update_commit :log_role_updated
  after_destroy_commit :log_role_deleted

  # The fields whose changes are written to the log. The email preferences are left out on purpose.
  AUDITED_FIELDS = %w[hidden section_id grace_credits].freeze

  # Helper methods -----------------------------------------------------

  def instructor?
    is_a?(Instructor)
  end

  def ta?
    is_a?(Ta)
  end

  def student?
    is_a?(Student)
  end

  def admin_role?
    is_a?(AdminRole)
  end

  # Submission helper methods -------------------------------------------------

  def grouping_for(aid)
    groupings.find { |g| g.assessment_id == aid }
  end

  def is_a_reviewer?(assignment)
    is_a?(Student) && !assignment.nil? && assignment.is_peer_review?
  end

  def is_reviewer_for?(assignment, result)
    # aid is the peer review assignment id, and result_id
    # is the peer review result
    if assignment.nil?
      return false
    end

    group = grouping_for(Integer(assignment.id))
    if group.nil?
      return false
    end

    prs = PeerReview.where(reviewer_id: group.id)
    if prs.first.nil?
      return false
    end

    pr = prs.find { |p| p.result_id == Integer(result.id) }

    is_a?(Student) && !pr.nil?
  end

  def is_a_reviewer_for_submission?(submission)
    # aid is the peer review assignment id, and result_id
    # is the peer review result

    # Check that the peer reviewed assignment exists
    if submission.assignment.pr_assignment.nil?
      return false
    end

    group = grouping_for(Integer(submission.assignment.pr_assignment.id))
    if group.nil?
      return false
    end

    prs = PeerReview.where(reviewer_id: group.id)

    is_a?(Student) && !prs.joins(:result).where(results: { submission_id: submission.id }).empty?
  end

  def visible_assessments(assessment_type: nil, assessment_id: nil)
    visible = self.assessments.where(type: assessment_type || Assessment.type)
    return visible.where(id: assessment_id) if assessment_id
    visible
  end

  private

  # Helper for TA and Student subclasses that validate if the user associated with the role
  # is an end user
  def associated_user_is_an_end_user
    unless self.user.nil? || self.user.end_user?
      errors.add(:base, :invalid_assignment, role_name: self.model_name.human)
    end
  end

  def update_repo_permissions
    Repository.get_class.update_permissions if saved_change_to_hidden?
  end

  def audit_payload
    { role_id: id, role_type: type, user_id: user_id, course_id: course_id }
  end

  # Extra details written when the role is created. Subclasses add their own.
  def creation_details
    {}
  end

  def log_role_created
    logger.info(Logging::Messages::ROLE_CREATED,
                **audit_payload, hidden: hidden, section_id: section_id, grace_credits: grace_credits,
                                 **creation_details)
  end

  def log_role_updated
    changes = saved_changes.slice(*AUDITED_FIELDS).transform_values { |old, new| { old: old, new: new } }
    logger.info(Logging::Messages::ROLE_UPDATED, **audit_payload, changes: changes) unless changes.empty?
  end

  def log_role_deleted
    logger.info(Logging::Messages::ROLE_DELETED, **audit_payload)
  end
end
