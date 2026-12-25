require "test_helper"

class JsonApiAuthenticationTest < ActionDispatch::IntegrationTest
  setup do
    @previous_forgery_protection = ApplicationController.allow_forgery_protection
    ApplicationController.allow_forgery_protection = true
  end

  teardown do
    ApplicationController.allow_forgery_protection = @previous_forgery_protection
  end

  test "unauthenticated JSON requests receive 401 with Bearer challenge" do
    get access_codes_path, headers: { "Accept" => "application/json" }

    assert_response :unauthorized
    assert_equal "Bearer", response.headers["WWW-Authenticate"]
    assert_equal({ "error" => "Unauthorized" }, response.parsed_body)
  end

  test "bearer access code authenticates JSON requests without CSRF and manages access codes" do
    user = users(:one)
    initial_code = user.access_codes.create!(description: "Initial CLI")
    headers = {
      "Accept" => "application/json",
      "Authorization" => "Bearer #{initial_code.code}"
    }

    get access_codes_path, headers: headers
    assert_response :ok
    assert_equal 1, response.parsed_body.size
    assert_equal initial_code.code_prefix, response.parsed_body.first["code_prefix"]
    assert_nil response.parsed_body.first["code"]

    post access_codes_path,
      params: { access_code: { description: "Agent token" } },
      headers: headers,
      as: :json

    assert_response :created
    assert_match "no-store", response.headers["Cache-Control"]
    created = response.parsed_body
    assert_equal "Agent token", created["description"]
    assert_predicate created["code"], :present?
    assert_equal user, AccessCode.authenticate(created["code"]).user

    get current_access_codes_path, headers: {
      "Accept" => "application/json",
      "Authorization" => "Bearer #{created['code']}"
    }
    assert_response :ok
    assert_equal created["id"], response.parsed_body["id"]

    delete access_code_path(created["id"]), headers: headers
    assert_response :no_content
    assert_nil AccessCode.authenticate(created["code"])
  end

  test "cookie-authenticated JSON writes still enforce CSRF protection" do
    sign_in_as users(:one)

    assert_no_difference -> { AccessCode.count } do
      post access_codes_path,
        params: { access_code: { description: "Cross-site" } },
        headers: { "Accept" => "application/json" },
        as: :json
    end

    assert_response :unprocessable_entity
  end

  test "un-onboarded user receives 403 JSON instead of HTML redirect" do
    user = User.create!(identity: Human.create!(email_address: "newbie@example.com"))
    access_code = user.access_codes.create!(description: "Premature")

    get access_codes_path, headers: {
      "Accept" => "application/json",
      "Authorization" => "Bearer #{access_code.code}"
    }

    assert_response :forbidden
    assert_equal({ "error" => "Onboarding required" }, response.parsed_body)
  end
end
