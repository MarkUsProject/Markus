class LtiDeploymentsController < ApplicationController
  skip_verify_authorized except: [:choose_course, :create_course]
  skip_forgery_protection except: [:choose_course, :create_course]

  before_action :authenticate, :check_course_switch, :check_record,
                except: [:get_config, :launch, :public_jwk, :redirect_login]
  before_action(except: [:get_config, :launch, :public_jwk, :redirect_login]) { authorize! }
  before_action :check_host, only: [:launch, :redirect_login]
  before_action :check_lti_launch_role, only: [:choose_course, :create_course]
  before_action :verify_link_account_token, only: :link_account

  USE_SECURE_COOKIES = !Rails.env.local?

  def launch
    if params[:client_id].blank? || params[:login_hint].blank? ||
      params[:target_link_uri].blank? || params[:lti_message_hint].blank? || params[:iss].blank?
      head :unprocessable_content
      return
    end
    nonce = SecureRandom.hex(32)
    session_nonce = SecureRandom.hex(32)
    lti_launch_data = {}
    lti_launch_data[:client_id] = params[:client_id]
    lti_launch_data[:iss] = params[:iss]
    lti_launch_data[:nonce] = nonce
    lti_launch_data[:state] = session_nonce
    cookies.encrypted[:lti_launch_data] =
      { value: JSON.generate(lti_launch_data), expires: 1.hour.from_now, same_site: :none, secure: USE_SECURE_COOKIES }
    auth_params = {
      scope: 'openid',
      response_type: 'id_token',
      client_id: params[:client_id],
      redirect_uri: params[:target_link_uri],
      lti_message_hint: params[:lti_message_hint],
      login_hint: params[:login_hint],
      response_mode: 'form_post',
      nonce: nonce,
      prompt: 'none',
      state: session_nonce
    }
    auth_request_uri = construct_redirect_with_port(request.referer, endpoint: self.class::LMS_REDIRECT_ENDPOINT)

    http = Net::HTTP.new(auth_request_uri.host, auth_request_uri.port)
    http.use_ssl = true if auth_request_uri.instance_of? URI::HTTPS
    req = Net::HTTP::Post.new(auth_request_uri)
    req.set_form_data(auth_params)

    res = http.request(req)
    location = URI(res['location'].to_s)
    unless location.is_a?(URI::HTTP) && known_lti_host?(location.host)
      render 'shared/http_status', locals: { code: '422', message: I18n.t('lti.config_error') },
                                   status: :unprocessable_content, layout: false
      return
    end
    location.query = auth_params.to_query
    redirect_to location.to_s, allow_other_host: true
  end

  def redirect_login
    if request.post?
      lti_launch_data = JSON.parse(cookies.encrypted[:lti_launch_data]).symbolize_keys

      # JWT.decode skips the issuer check when the expected issuer is nil
      if params[:id_token].blank? || params[:state] != lti_launch_data[:state] || lti_launch_data[:iss].blank?
        render 'shared/http_status', locals: { code: '422', message: I18n.t('lti.config_error') },
                                     layout: false
        return
      end
      # Get LMS JWK set
      jwk_url = construct_redirect_with_port(request.referer, endpoint: self.class::LMS_JWK_ENDPOINT)
      # A list of public keys and associated metadata for JWTs signed by the LMS
      lms_jwks = JSON.parse(Net::HTTP.get_response(jwk_url).body)
      begin
        decoded_token = JWT.decode(
          params[:id_token], # Encoded JWT signed by LMS
          nil, # If the token is passphrase-protected, set the passphrase here
          true, # Verify the signature of this token
          algorithms: ['RS256'],
          iss: lti_launch_data[:iss],
          verify_iss: true,
          aud: lti_launch_data[:client_id], # OpenID Connect uses client ID as the aud parameter
          verify_aud: true,
          jwks: lms_jwks # The correct JWK will be selected by matching jwk kid param with id_token kid
        )
        lti_params = decoded_token[0]
        unless lti_params['nonce'] == lti_launch_data[:nonce]
          render 'shared/http_status', locals: { code: '422', message: I18n.t('lti.config_error') },
                                       layout: false
          return
        end
      rescue JWT::DecodeError
        render 'shared/http_status', locals: { code: '422', message: I18n.t('lti.config_error') },
                                     layout: false
        return
      end

      lti_data = { host: construct_redirect_with_port(request.referer).to_s,
                   client_id: lti_launch_data[:client_id],
                   deployment_id: lti_params[LtiDeployment::LTI_CLAIMS[:deployment_id]],
                   lms_course_name: lti_params[LtiDeployment::LTI_CLAIMS[:context]]['title'],
                   lms_term_name: lti_params[LtiDeployment::LTI_CLAIMS[:custom]]['term_name'],
                   lms_course_label: lti_params[LtiDeployment::LTI_CLAIMS[:context]]['label'],
                   lms_course_id: lti_params[LtiDeployment::LTI_CLAIMS[:custom]]['course_id'],
                   lms_course_sourcedid: lti_params[LtiDeployment::LTI_CLAIMS[:lis]]&.[]('course_offering_sourcedid'),
                   user_roles: lti_params[LtiDeployment::LTI_CLAIMS[:roles]] }
      if lti_params.key?(LtiDeployment::LTI_CLAIMS[:rlid])
        rlid = lti_params[LtiDeployment::LTI_CLAIMS[:rlid]]['id']
        lti_data[:resource_link_id] = rlid
      end
      if lti_params.key?(LtiDeployment::LTI_CLAIMS[:names_role])
        name_and_roles_endpoint = lti_params[LtiDeployment::LTI_CLAIMS[:names_role]]['context_memberships_url']
        lti_data[:names_role_service] = name_and_roles_endpoint
      end
      if lti_params.key?(LtiDeployment::LTI_CLAIMS[:ags_lineitem])
        grades_endpoints = lti_params[LtiDeployment::LTI_CLAIMS[:ags_lineitem]]
        if grades_endpoints.key?('lineitems')
          lti_data[:line_items] = grades_endpoints['lineitems']
        end
      end
      lti_data[:lti_user_id] = lti_params[LtiDeployment::LTI_CLAIMS[:user_id]]
      unless logged_in?
        lti_data[:lti_redirect] = request.url
        cookies.encrypted[:lti_data] =
          { value: JSON.generate(lti_data), expires: 10.minutes.from_now, same_site: :none, secure: USE_SECURE_COOKIES }
        redirect_to root_path
        return
      end
    elsif logged_in? && cookies.encrypted[:lti_data].present?
      # The launch started before the user logged in, so the user confirms the link first (see #link_account)
      @lti_data = JSON.parse(cookies.encrypted[:lti_data]).symbolize_keys
      render 'confirm_link'
      return
    else
      render 'shared/http_status', locals: { code: '422', message: I18n.t('lti.config_error') },
                                   layout: false
      return
    end
    link_lti_launch(lti_data)
  ensure
    cookies.delete(:lti_launch_data)
  end

  # Links the LMS account of a launch that started before the user logged in, once the user confirms it
  def link_account
    lti_data = cookies.encrypted[:lti_data]
    cookies.delete(:lti_data)
    if lti_data.blank? || params[:confirm].blank?
      redirect_to root_path
      return
    end
    link_lti_launch(JSON.parse(lti_data).symbolize_keys)
  end

  # Records the deployment and links the LMS account to the current user, then sends the user on
  def link_lti_launch(lti_data)
    lti_client = LtiClient.find_or_create_by(client_id: lti_data[:client_id], host: lti_data[:host])
    lti_deployment = LtiDeployment.find_or_initialize_by(lti_client: lti_client,
                                                         external_deployment_id: lti_data[:deployment_id],
                                                         lms_course_id: lti_data[:lms_course_id])
    lti_deployment.update!(
      lms_course_name: lti_data[:lms_course_name],
      lms_course_sourcedid: lti_data[:lms_course_sourcedid],
      lms_term_name: lti_data[:lms_term_name],
      resource_link_id: lti_data[:resource_link_id]
    )
    session[:lti_course_label] = lti_data[:lms_course_label]
    if lti_data.key?(:names_role_service)
      names_service = LtiService.find_or_initialize_by(lti_deployment: lti_deployment, service_type: 'namesrole')
      names_service.update!(url: lti_data[:names_role_service])
    end
    if lti_data.key?(:line_items)
      lineitem_service = LtiService.find_or_initialize_by(lti_deployment: lti_deployment, service_type: 'agslineitem')
      lineitem_service.update!(url: lti_data[:line_items])
    end
    LtiUser.find_or_create_by(user: @real_user, lti_client: lti_client,
                              lti_user_id: lti_data[:lti_user_id])
    if lti_deployment.course.nil?
      # Check if the user has any of the privileged roles
      has_privileged_role = lti_data[:user_roles].intersect?(LtiDeployment::LTI_PRIVILEGED_ROLES)
      has_ta_role = lti_data[:user_roles].include?(LtiDeployment::LTI_ROLES[:ta])
      if has_privileged_role && !has_ta_role
        session[:lti_privileged_deployments] = Array(session[:lti_privileged_deployments]) | [lti_deployment.id]
        redirect_to choose_course_lti_deployment_path(lti_deployment)
      else
        redirect_to course_not_set_up_lti_deployment_path(lti_deployment)
      end
    else
      # Course is linked, proceed to the course path
      redirect_to course_path(lti_deployment.course)
    end
  end
  private :link_lti_launch

  # LtiDeployment for every subclass, such as CanvasController
  def implicit_authorization_target
    LtiDeployment.find_or_initialize_by(id: params[:id])
  end
  protected :implicit_authorization_target

  def public_jwk
    response.set_header('Cache-Control', 'public, max-age=300')
    render json: LtiKeyStore.public_jwks
  end

  def course_not_set_up
    render 'course_not_set_up', status: :not_found
  end

  def choose_course
    @lti_deployment = record
    if request.post?
      begin
        course = Course.find(params[:course])
        unless allowed_to?(:manage_lti_deployments?, course, with: CoursePolicy)
          flash_message(:error, t('lti.course_link_error'))
          render 'choose_course'
          return
        end
        @lti_deployment.update!(course: course)
        clear_lti_launch_grant
      rescue StandardError
        flash_message(:error, t('lti.course_link_error'))
        render 'choose_course'
      else
        flash_message(:success, t('lti.course_link_success', markus_course_name: course.name))
        redirect_to course_path(course)
      end
    end
  end

  # The LMS signing keys come from this host, so it must use https unless lti.allow_http is true
  def check_host
    referer = URI(request.referer)
    if !known_lti_host?(referer.host) || !(referer.is_a?(URI::HTTPS) || Settings.lti.allow_http)
      render 'shared/http_status', locals: { code: '422', message: I18n.t('lti.config_error') },
                                   status: :unprocessable_content, layout: false
      nil
    end
  end

  def known_lti_host?(host)
    (Settings.lti.domains + [URI(root_url).host]).include?(host)
  end

  def create_course
    if LtiConfig.respond_to?(:allowed_to_create_course?) && !LtiConfig.allowed_to_create_course?(record)
      @title = I18n.t('lti.course_creation_denied')
      @message = format(
        Settings.lti.unpermitted_new_course_message,
        course_name: record.lms_course_name
      )
      render 'message', status: :forbidden
      return
    end

    course_code = params['name'].gsub(/[^a-zA-Z0-9\-_]/, '-') # Sanitize name to comply with Course name validation
    full_name = LtiConfig.get_course_name(record, course_code)
    new_course = Course.find_or_initialize_by(name: full_name)
    unless new_course.new_record?
      flash_message(:error, I18n.t('lti.course_exists'))
      redirect_to choose_course_lti_deployment_path
      return
    end
    start_at, end_at = LtiConfig.respond_to?(:get_course_dates) ? LtiConfig.get_course_dates(record) : nil
    new_course.update!(display_name: params['display_name'], is_hidden: true,
                       start_at: start_at, end_at: end_at)
    if current_user.admin_user?
      AdminRole.find_or_create_by(user: current_user, course: new_course)
    else
      Instructor.find_or_create_by(user: current_user, course: new_course)
    end
    lti_deployment = record
    lti_deployment.update!(course: new_course)
    clear_lti_launch_grant
    if Settings.autotest.default_url.present?
      current_job = AutotestResetUrlJob.perform_later(new_course, Settings.autotest.default_url,
                                                      request.protocol + request.host_with_port)
      session[:job_id] = current_job.job_id if current_job
    end
    redirect_to edit_course_path(new_course)
  end

  def get_config
    raise NotImplementedError
  end

  # Define default URL options to not include locale
  def default_url_options(_options = {})
    {}
  end

  private

  # A callback with its own name, because a second :verify_authenticity_token callback would replace the one that
  # skip_forgery_protection keeps for choose_course and create_course
  def verify_link_account_token
    verify_authenticity_token
  end

  # Takes a string and returns a URI corresponding to the redirect
  # endpoint for the lms
  def construct_redirect_with_port(url, endpoint: nil)
    referer = URI(url)
    referer_host = "#{referer.scheme}://#{referer.host}"
    referer_host_with_port = "#{referer_host}:#{referer.port}"
    referer_host = referer_host_with_port if referer.to_s.start_with?(referer_host_with_port)
    URI("#{referer_host}#{endpoint}")
  end

  # Only allow linking or creating a course for LTI deployments that the current
  # user launched from the LMS with a privileged (non-TA) role. The launch role
  # is recorded in the session by #redirect_login.
  def check_lti_launch_role
    return if Array(session[:lti_privileged_deployments]).include?(record&.id)

    @title = I18n.t('lti.launch_required_title')
    @message = I18n.t('lti.launch_required')
    render 'message', status: :forbidden
  end

  # A launch grant is used up once its deployment is linked to a course
  def clear_lti_launch_grant
    session[:lti_privileged_deployments] = Array(session[:lti_privileged_deployments]) - [record.id]
  end
end
