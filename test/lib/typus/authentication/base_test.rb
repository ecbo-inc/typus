require 'test_helper'

class TypusAuthenticationBaseTest < ActiveSupport::TestCase
  include Typus::Authentication::ResourceAuthorization

  test 'reject_state_changing_get blocks toggle via GET' do
    controller = ActionController::Base.new
    controller.request = ActionDispatch::TestRequest.create('REQUEST_METHOD' => 'GET')
    controller.params = ActionController::Parameters.new(action: 'toggle')
    controller.extend(Typus::Authentication::ResourceAuthorization)
    controller.define_singleton_method(:not_allowed) { |reason = nil| throw(:not_allowed, reason) }

    caught = catch(:not_allowed) { controller.send(:reject_state_changing_get) }

    assert_equal 'Not allowed! This action requires POST, PATCH, or DELETE.', caught.last
  end

  test 'reject_state_changing_get allows get_ prefixed read-only actions' do
    controller = ActionController::Base.new
    controller.request = ActionDispatch::TestRequest.create('REQUEST_METHOD' => 'GET')
    controller.params = ActionController::Parameters.new(action: 'get_failure_payouts')
    controller.extend(Typus::Authentication::ResourceAuthorization)
    controller.define_singleton_method(:not_allowed) { |_| throw(:not_allowed) }

    caught = catch(:not_allowed) { controller.send(:reject_state_changing_get) }

    assert_nil caught
  end

  test 'Authentication::Authorization aliases ResourceAuthorization for custom auth' do
    assert_equal Typus::Authentication::ResourceAuthorization, Typus::Authentication::Authorization
  end
end