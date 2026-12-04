module Typus
  module Authentication
    module Session

      protected

      include Base

      def authenticate
        unless session[:typus_user_id] && admin_user && admin_user.active?
          path = request.path != '/admin/dashboard' ? request.path : nil
          deauthenticate(path)
        end
      end

      def deauthenticate(return_to = nil)
        session.delete(:typus_user_id)
        redirect_to new_admin_session_path(return_to: return_to)
      end

      # Return the current user. If role does not longer exist on the system
      # admin_user will be signed out from the system.
      def admin_user
        @admin_user ||= Typus.user_class.find_by_id(session[:typus_user_id])
      end

    end
  end
end