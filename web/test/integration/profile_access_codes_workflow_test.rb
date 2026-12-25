require "test_helper"

class ProfileAccessCodesWorkflowTest < ActionDispatch::IntegrationTest
  test "user navigates from profile settings to access codes, creates one for CLI use, authenticates, and revokes it" do
    user = users(:one)
    sign_in_as(user)

    get edit_profile_path
    assert_response :success
    assert_select "a[href=?]", access_codes_path, text: "Manage"

    get access_codes_path
    assert_response :success
    assert_select "a[href=?]", edit_profile_path

    get new_access_code_path
    assert_response :success
    assert_select "a[href=?]", access_codes_path

    post access_codes_path, params: { access_code: { description: "Work laptop CLI" } }
    assert_response :created
    assert_match "no-store", response.headers["Cache-Control"]
    code = css_select("code.management-secret").sole.text
    record = AccessCode.authenticate(code)
    assert_equal user, record.user

    get access_codes_path
    assert_response :success
    assert_select "strong", text: "Work laptop CLI"
    assert_select "code", text: "#{record.code_prefix}…"
    assert_not_includes response.body, code

    headers = { "Accept" => "application/json", "Authorization" => "Bearer #{code}" }
    get current_access_codes_path, headers: headers
    assert_response :ok
    assert_equal record.code_prefix, response.parsed_body["code_prefix"]

    get profile_path, headers: headers
    assert_response :ok
    assert_equal user.id, response.parsed_body["id"]

    delete access_code_path(record)
    assert_redirected_to access_codes_path
    assert_nil AccessCode.authenticate(code)

    get current_access_codes_path, headers: headers
    assert_response :unauthorized
  end
end
