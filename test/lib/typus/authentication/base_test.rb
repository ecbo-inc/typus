require "test_helper"

class Typus::Authentication::BaseTest < ActiveSupport::TestCase

  test "Base defines empty ACL stubs on the module itself" do
    base_only = Typus::Authentication::Base.instance_methods(false)

    %i[
      check_if_user_can_perform_action_on_user
      check_if_user_can_perform_action_on_resources
      check_if_user_can_perform_action_on_resource
      check_resource_ownership
      check_resources_ownership
      set_attributes_on_create
      set_attributes_on_update
    ].each do |method_name|
      assert_includes base_only, method_name
    end
  end

  test "ResourceAuthorization is prepended before Base in the ancestor chain" do
    ancestors = Typus::Authentication::Base.ancestors

    assert ancestors.index(Typus::Authentication::ResourceAuthorization) <
           ancestors.index(Typus::Authentication::Base)
  end

  test 'Authentication::Authorization aliases ResourceAuthorization for custom auth' do
    assert_equal Typus::Authentication::ResourceAuthorization, Typus::Authentication::Authorization
  end

  test 'reject_state_changing_get blocks go_* via GET' do
    controller = build_controller_for_get('go_force_payout')

    caught = catch(:not_allowed) { controller.send(:reject_state_changing_get) }

    assert_equal 'Not allowed! This action requires POST, PATCH, or DELETE.', caught
  end

  test 'reject_state_changing_get blocks destroy via GET' do
    controller = build_controller_for_get('destroy')

    caught = catch(:not_allowed) { controller.send(:reject_state_changing_get) }

    assert_equal 'Not allowed! This action requires POST, PATCH, or DELETE.', caught
  end

  test 'check_if_user_can_perform_action_on_user edit allows non-root self' do
    editor = typus_users(:editor)
    controller = build_typus_user_authorization_controller(
      action: 'edit',
      admin_user: editor,
      item: editor,
    )

    caught = catch(:not_allowed) { controller.send(:check_if_user_can_perform_action_on_user) }

    assert_nil caught
  end

  test 'reject_state_changing_get allows index via GET' do
    controller = build_controller_for_get('index')

    caught = catch(:not_allowed) { controller.send(:reject_state_changing_get) }

    assert_nil caught
  end

  test 'authorization_options_for marks non-standard actions as special' do
    controller = ActionController::Base.new
    controller.extend(Typus::Authentication::ResourceAuthorization)

    assert_equal({ special: true }, controller.send(:authorization_options_for, 'go_force_payout'))
    assert_equal({ special: true }, controller.send(:authorization_options_for, 'schedules'))
    assert_equal({}, controller.send(:authorization_options_for, 'index'))
    assert_equal({}, controller.send(:authorization_options_for, 'search'))
    assert_equal({}, controller.send(:authorization_options_for, 'update'))
  end

  test 'check_if_user_can_perform_action_on_user show enforces YAML ACL' do
    editor = typus_users(:editor)
    other = typus_users(:admin)
    controller = build_typus_user_authorization_controller(
      action: 'show',
      admin_user: editor,
      item: other,
    )
    fake_user = Minitest::Mock.new
    fake_user.expect(:==, false, [other])
    fake_user.expect(:is_root?, false)
    fake_user.expect(:cannot?, true, ['show', 'TypusUser', {}])
    controller.define_singleton_method(:admin_user) { fake_user }

    caught = catch(:not_allowed) { controller.send(:check_if_user_can_perform_action_on_user) }

    assert_equal :denied, caught
    fake_user.verify
  end

  test 'check_if_user_can_perform_action_on_user update denies non-root other user without nested params' do
    editor = typus_users(:editor)
    other = typus_users(:admin)
    controller = build_typus_user_authorization_controller(
      action: 'update',
      admin_user: editor,
      item: other,
    )

    caught = catch(:not_allowed) { controller.send(:check_if_user_can_perform_action_on_user) }

    assert_equal :denied, caught
  end

  test 'check_if_user_can_perform_action_on_user update allows root profile change without status key' do
    admin = typus_users(:admin)
    controller = build_typus_user_authorization_controller(
      action: 'update',
      admin_user: admin,
      item: admin,
      user_params: { first_name: 'Jane' },
    )

    caught = catch(:not_allowed) { controller.send(:check_if_user_can_perform_action_on_user) }

    assert_nil caught
  end

  test 'check_if_user_can_perform_action_on_user update rejects invalid role for root' do
    admin = typus_users(:admin)
    other = typus_users(:editor)
    controller = build_typus_user_authorization_controller(
      action: 'update',
      admin_user: admin,
      item: other,
      user_params: { role: 'not_a_real_role' },
    )

    caught = catch(:not_allowed) { controller.send(:check_if_user_can_perform_action_on_user) }

    assert_equal :denied, caught
  end

  test 'authorize_model_action! calls not_allowed when admin_user cannot perform action' do
    controller = ActionController::Base.new
    controller.extend(Typus::Authentication::ResourceAuthorization)
    controller.params = ActionController::Parameters.new(action: 'destroy')
    controller.instance_variable_set(:@resource, Post)
    fake_user = Minitest::Mock.new
    fake_user.expect(:cannot?, true, ['destroy', 'Post', {}])
    controller.define_singleton_method(:admin_user) { fake_user }
    controller.define_singleton_method(:not_allowed) { |_reason = nil| throw(:not_allowed, :denied) }

    caught = catch(:not_allowed) { controller.send(:authorize_model_action!) }

    assert_equal :denied, caught
    fake_user.verify
  end

  test 'authorize_model_action! allows search when role has read permission' do
    editor = typus_users(:editor)
    controller = ActionController::Base.new
    controller.extend(Typus::Authentication::ResourceAuthorization)
    controller.params = ActionController::Parameters.new(action: 'search')
    controller.instance_variable_set(:@resource, Post)
    controller.define_singleton_method(:admin_user) { editor }
    controller.define_singleton_method(:not_allowed) { |_reason = nil| throw(:not_allowed, :denied) }

    caught = catch(:not_allowed) { controller.send(:authorize_model_action!) }

    assert_nil caught
  end

  test 'authorize_model_action! denies search when role lacks read permission' do
    editor = typus_users(:editor)
    controller = ActionController::Base.new
    controller.extend(Typus::Authentication::ResourceAuthorization)
    controller.params = ActionController::Parameters.new(action: 'search')
    controller.instance_variable_set(:@resource, TypusUser)
    controller.define_singleton_method(:admin_user) { editor }
    controller.define_singleton_method(:not_allowed) { |_reason = nil| throw(:not_allowed, :denied) }

    caught = catch(:not_allowed) { controller.send(:authorize_model_action!) }

    assert_equal :denied, caught
  end

  private

  def build_typus_user_authorization_controller(action:, admin_user:, item: nil, user_params: nil)
    param_hash = { action: action, controller: 'admin/typus_users' }
    param_hash[:typus_user] = user_params if user_params

    controller = ActionController::Base.new
    controller.extend(Typus::Authentication::ResourceAuthorization)
    controller.params = ActionController::Parameters.new(param_hash)
    controller.instance_variable_set(:@resource, TypusUser)
    controller.instance_variable_set(:@item, item) if item
    controller.instance_variable_set(:@object_name, :typus_user)
    controller.define_singleton_method(:admin_user) { admin_user }
    controller.define_singleton_method(:not_allowed) { |_reason = nil| throw(:not_allowed, :denied) }
    controller
  end

  def build_controller_for_get(action)
    controller = ActionController::Base.new
    controller.request = ActionDispatch::TestRequest.create('REQUEST_METHOD' => 'GET')
    controller.params = ActionController::Parameters.new(action: action)
    controller.extend(Typus::Authentication::ResourceAuthorization)
    controller.define_singleton_method(:not_allowed) { |reason = nil| throw(:not_allowed, reason) }
    controller
  end
end
