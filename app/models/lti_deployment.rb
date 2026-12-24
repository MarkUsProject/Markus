# rubocop:disable Layout/LineLength, Lint/RedundantCopDisableDirective
# == Schema Information
#
# Table name: lti_deployments
#
#  id                     :bigint           not null, primary key
#  lms_course_name        :string           not null
#  lms_course_sourcedid   :string
#  lms_term_name          :string
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  course_id              :bigint
#  external_deployment_id :string           not null
#  lms_course_id          :integer          not null
#  lti_client_id          :bigint           not null
#  resource_link_id       :string
#
# Indexes
#
#  index_lti_deployments_on_course_id                        (course_id)
#  index_lti_deployments_on_lms_course_id                    (lms_course_id)
#  index_lti_deployments_on_lti_client_id_and_lms_course_id  (lti_client_id,lms_course_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (course_id => courses.id)
#  fk_rails_...  (lti_client_id => lti_clients.id)
#
# rubocop:enable Layout/LineLength, Lint/RedundantCopDisableDirective
class LtiDeployment < ApplicationRecord
  belongs_to :course, optional: true
  belongs_to :lti_client
  has_many :lti_services, dependent: :destroy
  has_many :lti_line_items, dependent: :destroy
  validates :external_deployment_id, presence: true
  validates :lms_course_id, presence: true, uniqueness: { scope: :lti_client }
  validates :lms_course_name, presence: true
  # See LTI documentation for full lists of scopes/claims/roles
  # https://www.imsglobal.org/spec/lti/v1p3
  LTI_SCOPES = { names_role: 'https://purl.imsglobal.org/spec/lti-nrps/scope/contextmembership.readonly',
                 ags_lineitem: 'https://purl.imsglobal.org/spec/lti-ags/scope/lineitem',
                 score: 'https://purl.imsglobal.org/spec/lti-ags/scope/score',
                 results: 'https://purl.imsglobal.org/spec/lti-ags/scope/result.readonly' }.freeze
  LTI_CLAIMS = { context: 'https://purl.imsglobal.org/spec/lti/claim/context',
                 custom: 'https://purl.imsglobal.org/spec/lti/claim/custom',
                 lis: 'https://purl.imsglobal.org/spec/lti/claim/lis',
                 names_role: 'https://purl.imsglobal.org/spec/lti-nrps/claim/namesroleservice',
                 ags_lineitem: 'https://purl.imsglobal.org/spec/lti-ags/claim/endpoint',
                 deployment_id: 'https://purl.imsglobal.org/spec/lti/claim/deployment_id',
                 user_id: 'sub',
                 roles: 'https://purl.imsglobal.org/spec/lti/claim/roles',
                 rlid: 'https://purl.imsglobal.org/spec/lti/claim/resource_link' }.freeze
  LTI_ROLES = { learner: 'http://purl.imsglobal.org/vocab/lis/v2/membership#Learner',
                test_user: 'http://purl.imsglobal.org/vocab/lti/system/person#TestUser',
                ta: 'http://purl.imsglobal.org/vocab/lis/v2/membership/Instructor#TeachingAssistant',
                instructor: 'http://purl.imsglobal.org/vocab/lis/v2/membership#Instructor',
                admin: 'http://purl.imsglobal.org/vocab/lis/v2/institution/person#Administrator',
                sysadmin: 'http://purl.imsglobal.org/vocab/lis/v2/system/person#SysAdmin',
                account_admin: 'http://purl.imsglobal.org/vocab/lis/v2/system/person#AccountAdmin' }.freeze
  LTI_STATUSES = { active: 'Active',
                   inactive: 'Inactive' }.freeze
  LTI_PRIVILEGED_ROLES = [LTI_ROLES[:instructor],
                          LTI_ROLES[:admin],
                          LTI_ROLES[:sysadmin],
                          LTI_ROLES[:account_admin]].freeze

  # Gets a list of all users in the LMS course associated with this deployment
  # with the learner role and creates roles and LTI IDs for each user.
  class LimitExceededException < StandardError; end
  class UnauthorizedException < StandardError; end

  class LtiCannotConnectException < StandardError; end
  class UntrustedHostException < StandardError; end

  def send_lti_request(req, uri, auth_data)
    raise UntrustedHostException, I18n.t('lti.untrusted_lms_host', host: uri.host) unless lms_url?(uri)

    req['Authorization'] = "#{auth_data['token_type']} #{auth_data['access_token']}"
    Net::HTTP.start(uri.hostname, uri.port, use_ssl: uri.scheme == 'https') do |http|
      http.request(req)
    end
  end

  def send_lti_request!(req, uri, auth_data, scopes)
    conn_attempts = 0
    token_resets = 0
    res = send_lti_request(req, uri, auth_data)
    unless res.is_a?(Net::HTTPSuccess)
      raise LimitExceededException if res.code == '429'
      raise UnauthorizedException if res.code == '401'
      raise StandardError, " uri: #{uri} body: #{JSON.parse(res.body)}"
    end
    res
  rescue LimitExceededException
    conn_attempts += 1
    raise LtiCannotConnectException if conn_attempts >= 5
    sleep(10)
    retry
  rescue UnauthorizedException
    token_resets += 1
    raise LtiCannotConnectException if token_resets >= 5
    lti_client.get_oauth_token(scopes)
    retry
  end

  private

  # True when +uri+ uses the scheme and port of the LMS host and its host is one of the LMS domains in the settings.
  def lms_url?(uri)
    lms_uri = URI(lti_client.host)
    lms_domains = Settings.lti.domains.map(&:downcase)
    (uri.scheme == 'https' || Settings.lti.allow_http) &&
      uri.scheme == lms_uri.scheme && uri.port == lms_uri.port && lms_domains.include?(uri.host&.downcase)
  end
end
