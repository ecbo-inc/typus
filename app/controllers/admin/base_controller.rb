class Admin::BaseController < ActionController::Base

  # Prevent CSRF attacks by raising an exception.
  # For APIs, you may want to use :null_session instead.
  protect_from_forgery with: :exception

  include Admin::Hooks
  include Admin::RoutesHelper
  include Typus::Authentication::const_get(Typus.authentication.to_s.classify)

  before_action :verify_remote_ip, :reload_config_and_roles, :authenticate, :reject_state_changing_get, :set_locale

  helper_method :admin_user, :current_role

  protected

  def verify_remote_ip
    if !request.local? && Typus.ip_whitelist.any?
      unless Typus.ip_whitelist.include?(request.ip)
        render text: 'IP not in our whitelist.'
      end
    end
  end

  def reload_config_and_roles
    Typus.reload! if Rails.env.development?
  end

  def set_locale
    I18n.locale = admin_user.respond_to?(:locale) ? admin_user.locale : Typus.default_locale
  end

  def zero_users
    Typus.user_class.count.zero?
  end

  def not_allowed(reason = 'Not allowed!')
    respond_to do |format|
      format.html { render plain: reason, status: :forbidden }
      format.json { render json: { error: reason }, status: :forbidden }
      format.xml  { render xml: { error: reason }, status: :forbidden }
      format.any  { render plain: reason, status: :forbidden }
    end
  end

  def admin_user_params
    params[Typus.user_class_as_symbol]
  end

end
