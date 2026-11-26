require "test_helper"

class RequestForgeryProtectionTest < ActionDispatch::IntegrationTest
  setup do
    @previous_forgery_protection = ApplicationController.allow_forgery_protection
    ApplicationController.allow_forgery_protection = true
  end

  teardown do
    ApplicationController.allow_forgery_protection = @previous_forgery_protection
  end

  test "rejects an unsafe request without a CSRF token" do
    sign_in_as users(:one)

    assert_no_difference -> { users(:one).sessions.count } do
      delete authentication_path, headers: { "Sec-Fetch-Site" => "cross-site" }
    end

    assert_response :unprocessable_entity
  end

  test "accepts an unsafe request with a valid CSRF token" do
    sign_in_as users(:one)
    get root_path
    token = css_select("meta[name='csrf-token']").first["content"]

    assert_difference -> { users(:one).sessions.count }, -1 do
      delete authentication_path, headers: { "X-CSRF-Token" => token }
    end

    assert_redirected_to new_authentication_path
  end
end
