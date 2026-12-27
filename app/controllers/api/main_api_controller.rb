# Scripting API handlers for MarkUs
module Api
  # This is the parent class of all API controllers. Shared functionality of
  # all API controllers should go here.
  class MainApiController < ActionController::Base # rubocop:disable Rails/ApplicationController
    include SessionHandler
    include ActionPolicy::Controller

    before_action :check_format, :authenticate, :check_record
    # codeql[rb/csrf-protection-disabled] -- authenticated via header token, not cookies, so CSRF does not apply
    skip_before_action :verify_authenticity_token

    authorize :real_user, through: :real_user
    authorize :real_role, through: :real_role
    authorize :role, through: :current_role
    verify_authorized
    rescue_from ActionPolicy::Unauthorized, with: :user_not_authorized
    before_action { authorize! }
    # log access denials that an action responds to itself
    after_action :log_access_denied, if: :access_denied_response?

    AUTHTYPE = 'MarkUsAuth'.freeze
    AUTH_TOKEN_REGEX = /#{AUTHTYPE} ([^\s,]+)/

    def page_not_found(message = HttpStatusHelper::ERROR_CODE['message']['404'])
      render 'shared/http_status',
             locals: { code: '404', message: message },
             status: :not_found,
             formats: request.format.symbol
    end

    private

    # Auth handler for the MarkUs API. It uses the Authorization HTTP header to
    # determine the user who issued the request. With the Authorization
    # HTTP header comes a Base 64 encoded MD5 digest of the user's private key.
    # Note that remote authentication is not supported. API key must be used.
    def authenticate
      api_key = parse_auth_token(request.headers['HTTP_AUTHORIZATION'])
      return user_not_authorized if api_key.nil?
      @real_user = User.find_by(api_key: parse_auth_token(request.headers['HTTP_AUTHORIZATION']))
      user_not_authorized if @real_user.nil?
    end

    # Make sure that the passed format is either xml or json
    # If no format is provided, default to XML
    def check_format
      # This allows us to support content negotiation
      if request.headers['HTTP_ACCEPT'].nil? || request.format == '*/*'
        request.format = 'xml'
      end

      request_format = request.format.symbol
      if request_format != :xml && request_format != :json
        # 406 is the default status code when the format is not support
        head :not_acceptable
      end
    end

    # Helper method for parsing the authentication token
    def parse_auth_token(token)
      return if token.nil?
      if token =~ AUTH_TOKEN_REGEX
        Regexp.last_match(1) # return matched part
      end
    end

    # Helper method for filtering
    # Ignores default_scope order, always order by id to be consistent
    #
    # Renders an error message and returns false if the filters are malformed
    def get_collection(collection)
      return collection.order(:id) if params[:filter].blank?

      filter_params = params[:filter].permit(self.class::DEFAULT_FIELDS).to_h.symbolize_keys
                                     .slice(*self.class::DEFAULT_FIELDS)
      if filter_params.empty?
        render 'shared/http_status', locals: { code: '422', message:
          'Invalid or malformed parameter values' }, status: :unprocessable_content
        false
      else
        collection.order(:id).where(filter_params)
      end
    end

    def get_fields
      return self.class::DEFAULT_FIELDS if params[:fields].blank?

      fields = params.permit(fields: [])[:fields]&.map { |field| field.to_s.to_sym }
      fields = fields&.intersection(self.class::DEFAULT_FIELDS)
      if fields.blank?
        render 'shared/http_status', locals: { code: '422', message:
          'Invalid or malformed parameter values' }, status: :unprocessable_content
        false
      else
        fields
      end
    end

    # Checks that the symbols provided in the array aren't blank in the params
    def has_missing_params?(required_params)
      required_params.each do |param|
        return true if params[param].blank?
      end
      false
    end

    # Render a 403 error. The exception is nil when the API key is missing or unknown;
    # that case is logged without the key.
    def user_not_authorized(exception = nil)
      log_access_denied(**{ policy: exception&.policy&.name, rule: exception&.rule }.compact)
      render 'shared/http_status',
             locals: { code: '403', message: HttpStatusHelper::ERROR_CODE['message']['403'] },
             status: :forbidden,
             formats: request.format.symbol
    end

    protected

    def implicit_authorization_target
      PolicyTarget.new policy_class: MainApiPolicy
    end
  end
end
