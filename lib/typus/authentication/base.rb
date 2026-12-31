module Typus
  module Authentication
    # Shared server-side authorization for Typus admin actions.
    # Prepended onto Base so legacy empty method stubs remain on Base unchanged.
    module ResourceAuthorization

      STANDARD_ACL_ACTIONS = %w[
        index show new create edit update destroy toggle search trash
      ].freeze

      # GET destroy only renders the confirmation page; the actual delete is DELETE.
      READ_ONLY_GET_ACTIONS = (STANDARD_ACL_ACTIONS & %w[index show new edit search trash destroy]).freeze
      GET_BLOCKED_ACTION_PREFIXES = %w[go_].freeze
      GET_BLOCKED_EXACT_ACTIONS = %w[create update toggle].freeze

      protected

      def reject_state_changing_get
        return unless request.get? || request.head?

        action = params[:action].to_s
        return if action.blank? || READ_ONLY_GET_ACTIONS.include?(action)
        return if action.start_with?('get_')

        blocked = GET_BLOCKED_EXACT_ACTIONS.include?(action) ||
          GET_BLOCKED_ACTION_PREFIXES.any? { |prefix| action.start_with?(prefix) }

        not_allowed('Not allowed! This action requires POST, PATCH, or DELETE.') if blocked
      end

      def check_if_user_can_perform_action_on_resources
        if managing_typus_user?
          check_if_user_can_perform_action_on_user
        else
          authorize_model_action!
        end
      end

      def check_if_user_can_perform_action_on_resource
        resource = params[:controller].remove_prefix.camelize
        action = params[:action].to_s
        not_allowed if admin_user.cannot?(action, resource, { special: true })
      end

      def check_resource_ownership
        if admin_user.is_not_root?

          condition_typus_users = @item.respond_to?(Typus.relationship) && !@item.send(Typus.relationship).include?(admin_user)
          condition_typus_user_id = @item.respond_to?(Typus.user_foreign_key) && !admin_user.owns?(@item)

          not_allowed if (condition_typus_users || condition_typus_user_id)
        end
      end

      def check_resources_ownership
        if admin_user.is_not_root? && @resource.typus_user_id?
          @resource = @resource.where(Typus.user_foreign_key => admin_user)
        end
      end

      def set_attributes_on_create
        @item.send("#{Typus.user_foreign_key}=", admin_user.id) if @resource.typus_user_id?
        strip_disallowed_typus_user_attributes_on_assign
      end

      def set_attributes_on_update
        if @resource.typus_user_id? && admin_user.is_not_root?
          @item.update(Typus.user_foreign_key => admin_user.id)
        end
        strip_disallowed_typus_user_attributes_on_assign
      end

      def check_if_user_can_perform_action_on_user
        is_current_user = (@item && admin_user == @item)
        current_user_is_root = admin_user.is_root? && is_current_user

        case params[:action].to_s
        when 'new', 'create'
          not_allowed if admin_user.is_not_root?
          reject_invalid_typus_user_role! if admin_user.is_root?
        when 'edit'
          not_allowed if admin_user.is_not_root? && !is_current_user
        when 'toggle', 'destroy'
          not_allowed if admin_user.is_not_root? || current_user_is_root
        when 'update'
          not_allowed if admin_user.is_not_root? && !is_current_user
          return unless @item && params[@object_name]

          reject_invalid_typus_user_role! if admin_user.is_root?

          status_present = params[@object_name].key?(:status)
          status_as_boolean = ['1', true, 'true'].include?(params[@object_name][:status])
          status_changed = status_present && !(@item.status == status_as_boolean)
          role_changed = params[@object_name].key?(:role) && !(@item.role == params[@object_name][:role])

          root_changed_his_status_or_role = current_user_is_root && (status_changed || role_changed)

          not_allowed if root_changed_his_status_or_role
        when 'show'
          authorize_model_action!
        else
          authorize_model_action!
        end
      end

      private

      def authorize_model_action!
        action = params[:action].to_s
        options = authorization_options_for(action)
        model_name = @resource.model_name.to_s
        not_allowed if admin_user.cannot?(action, model_name, options)
      end

      def authorization_options_for(action)
        return {} if STANDARD_ACL_ACTIONS.include?(action)

        { special: true }
      end

      def managing_typus_user?
        return false unless typus_user_class

        if typus_user_record?
          true
        elsif typus_user_resource? && %w[new create].include?(params[:action].to_s)
          true
        else
          false
        end
      end

      def typus_user_record?
        @item && @item.class == typus_user_class
      end

      def typus_user_resource?
        @resource == typus_user_class || @resource.name == typus_user_class.name
      end

      def typus_user_class
        Typus.user_class
      rescue
        nil
      end

      def reject_invalid_typus_user_role!
        user_params = params[Typus.user_class_as_symbol]
        return unless user_params

        role = user_params[:role].to_s
        return if role.blank?

        allowed_roles = Typus::Configuration.roles.keys.map(&:to_s)
        not_allowed unless allowed_roles.include?(role)
      end

      def strip_disallowed_typus_user_attributes_on_assign
        return unless typus_user_resource?
        return unless params[Typus.user_class_as_symbol]

        if admin_user.is_not_root?
          params[Typus.user_class_as_symbol].delete(:role)
          params[Typus.user_class_as_symbol].delete(:status)
        end
      end

    end

    Authorization = ResourceAuthorization

    module Base

      def admin_user
        @admin_user
      end

      def current_role
        admin_user.role.to_sym
      end

      def authenticate
      end

      def check_if_user_can_perform_action_on_user
      end

      def check_if_user_can_perform_action_on_resources
      end

      def check_if_user_can_perform_action_on_resource
      end

      def check_resource_ownership
      end

      def check_resources_ownership
      end

      def set_attributes_on_create
      end

      def set_attributes_on_update
      end

    end

    Base.prepend(ResourceAuthorization)
  end
end