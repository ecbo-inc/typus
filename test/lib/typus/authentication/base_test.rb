require "test_helper"

class Typus::Authentication::BaseTest < ActiveSupport::TestCase

  test "Base defines empty ACL stubs on the module itself" do
    base_only = Typus::Authentication::Base.protected_instance_methods(false)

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

end