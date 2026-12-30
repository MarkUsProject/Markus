class JobMessagesController < ApplicationController
  before_action { authorize! }

  def get
    status = ActiveJob::Status.get(params[:job_id])
    # A job started by someone else answers as an unknown job (an unknown job has no user_id either)
    if status[:user_id].nil? || status[:user_id] != real_user&.id
      flash_message(:error, t('poll_job.failed'))
      session[:job_id] = nil
      render json: { code: '404', message: t('poll_job.not_enqueued') }, status: :not_found
      return
    end

    if status.failed?
      flash_message(:error, t('poll_job.failed')) if status[:exception].blank? || status[:exception][:message].blank?
      session[:job_id] = nil
    elsif status.completed?
      status[:progress] = status[:total]
      completed_message = (ApplicationJob.from_status(status) || ApplicationJob).completed_message(status)
      if completed_message.is_a?(Hash)
        flash_message(:success, **completed_message)
      else
        flash_message(:success, completed_message)
      end
      session[:job_id] = nil
    end
    flash_job_messages(status)
    render json: status.read
  end

  private

  def flash_job_messages(status)
    flash_message(:error, status[:exception][:message]) if status[:exception].present?
    flash_message(:warning, status[:warning_message]) if status[:warning_message].present?
    current_status = ApplicationJob.from_status(status)&.show_status(status)
    if current_status.nil? || session[:job_id].nil?
      hide_flash :notice
    else
      status.queued? ? flash_message(:notice, t('poll_job.queued')) : flash_message(:notice, current_status)
    end
  end

  protected

  def implicit_authorization_target
    PolicyTarget.new policy_class: JobMessagePolicy
  end

  def parent_params
    []
  end

  # Job messages are allowed while switching courses
  def check_course_switch; end
end
