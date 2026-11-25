require "test_helper"

class AccessCodesControllerTest < ActionDispatch::IntegrationTest
  test "a session can create, display once, and revoke an access code" do
    sign_in_as(users(:one))
    post access_codes_path, params: { access_code: { description: "CLI" } }

    assert_response :created
    assert_match "no-store", response.headers["Cache-Control"]
    code = css_select("code").sole.text
    record = AccessCode.authenticate(code)
    assert_equal users(:one), record.user

    get access_codes_path
    assert_select "code", "#{record.code_prefix}…"
    assert_not_includes response.body, code

    get current_access_codes_path
    assert_response :unauthorized

    delete access_code_path(record)
    assert_redirected_to access_codes_path
    assert_nil AccessCode.authenticate(code)
  end

  test "a bearer can check its credential without a browser session" do
    access_code = users(:one).access_codes.create!(description: "CLI")
    headers = { "Authorization" => "Bearer #{access_code.code}" }

    get current_access_codes_path, headers: headers
    assert_response :success
    assert_equal access_code.code_prefix, response.parsed_body.fetch("code_prefix")
    assert_not_includes response.body, access_code.code_digest

    post access_codes_path, params: { access_code: { description: "Another" } }, headers: headers
    assert_redirected_to new_authentication_path
  end

  test "revocation is scoped to the signed-in user" do
    access_code = users(:two).access_codes.create!
    sign_in_as(users(:one))

    assert_no_difference -> { AccessCode.count } do
      delete access_code_path(access_code)
    end
    assert_response :not_found
  end
end
