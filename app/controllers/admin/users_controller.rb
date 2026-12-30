module Admin
  class UsersController < ApplicationController
    DEFAULT_FIELDS = [:id, :user_name, :email, :id_number, :type, :first_name, :last_name].freeze
    CREATE_FIELDS = (DEFAULT_FIELDS - [:id]).freeze
    SEARCHABLE_FIELDS = %w[user_name first_name last_name email id_number].freeze
    SORTABLE_FIELDS = %w[user_name first_name last_name email id_number type].freeze
    before_action { authorize! }

    respond_to :html
    layout 'assignment_content'

    def index
      respond_to do |format|
        format.html
        format.json do
          users_scope = sorted_users(filtered_users(visible_users))

          per_page = (params[:per_page] || 100).to_i
          current_page = (params[:page] || 1).to_i
          total_count = users_scope.count
          total_pages = [(total_count.to_f / per_page).ceil, 1].max
          offset_value = (current_page - 1) * per_page
          records = users_scope.limit(per_page).offset(offset_value)

          render json: {
            users: records.pluck_to_hash(*DEFAULT_FIELDS),
            total_pages: total_pages
          }
        end
      end
    end

    def new
      @user = User.new
    end

    def create
      user_params = params.require(:user)
      user_params[:type] = nil unless [EndUser.name, AdminUser.name].include? user_params[:type]
      @user = User.create(user_params.permit(*CREATE_FIELDS))
      respond_with @user, location: -> { admin_users_path }
    end

    def edit
      @user = record
    end

    def update
      @user = record
      user_params = params.require(@user.model_name.to_s.underscore)
      @user.update(user_params.permit(:user_name, :email, :id_number, :first_name, :last_name))
      respond_with @user, location: -> { edit_admin_user_path(@user) }
    end

    def upload
      begin
        data = process_file_upload(['.csv'])
      rescue StandardError => e
        flash_message(:error, e.message)
      else
        @current_job = UploadUsersJob.perform_later(EndUser,
                                                    data[:contents],
                                                    data[:encoding])
        session[:job_id] = @current_job.job_id
      end
      redirect_to action: 'index'
    end

    protected

    def implicit_authorization_target
      PolicyTarget.new policy_class: Admin::UserPolicy
    end

    private

    # Do not make AutotestUser users visible
    def visible_users
      User.where.not(type: :AutotestUser)
    end

    # Apply column/type filters from the `filtered` param to the given scope.
    def filtered_users(scope)
      return scope if params[:filtered].blank?

      JSON.parse(params[:filtered]).each do |f|
        next if f['value'].blank?

        if SEARCHABLE_FIELDS.include?(f['id'])
          term = "%#{User.sanitize_sql_like(f['value'].strip)}%"
          # codeql[rb/sql-injection] -- f['id'] is allow-listed against SEARCHABLE_FIELDS above
          scope = scope.where("#{f['id']} ILIKE ?", term)
        elsif f['id'] == 'type' && f['value'] != 'all'
          scope = scope.where(type: f['value'])
        end
      end

      scope
    end

    # Apply ordering from the `sorted` param to the given scope.
    # Falls back to ordering by user_name when no valid sort is provided.
    def sorted_users(scope)
      return scope.order(:user_name) if params[:sorted].blank?

      sort_configs = JSON.parse(params[:sorted])
      order_clauses = sort_configs.filter_map do |sort_config|
        next unless SORTABLE_FIELDS.include?(sort_config['id'])

        direction = sort_config['desc'] ? 'DESC' : 'ASC'
        "#{sort_config['id']} #{direction}"
      end

      return scope.order(:user_name) if order_clauses.empty?

      # codeql[rb/sql-injection] -- each clause's field name is allow-listed against SORTABLE_FIELDS above
      scope.order(Arel.sql(order_clauses.join(', ')))
    end

    def flash_interpolation_options
      { resource_name: @user.user_name.presence || @user.model_name.human,
        errors: @user.errors.full_messages.join('; ') }
    end
  end
end
