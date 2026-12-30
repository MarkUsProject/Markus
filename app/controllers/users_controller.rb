# Users controller used to handle universal "Settings" page for all users
class UsersController < ApplicationController
  before_action { authorize! }

  layout 'assignment_content'

  responders :flash, :collection

  def settings; end

  def reset_api_key
    @token = @current_user.reset_api_key
  end

  def update_settings
    user = current_user
    user.update!(settings_params)
    I18n.locale = user.locale if user.saved_change_to_attribute? :locale
    update_success
  end

  private

  def update_success
    flash_message(:success, t('users.verify_settings_update'))
    redirect_to action: 'settings'
  end

  def settings_params
    params.require(:user).permit(:display_name, :locale, :theme, :time_zone)
  end

  protected

  def implicit_authorization_target
    PolicyTarget.new policy_class: UserPolicy
  end
end
