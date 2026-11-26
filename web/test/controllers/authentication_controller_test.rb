require "test_helper"

class AuthenticationControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  test "home requires authentication while the health endpoint stays public" do
    get root_path
    assert_redirected_to new_authentication_path

    get rails_health_check_path
    assert_response :success
  end

  test "a provisioned user can sign in with an emailed code and sign out" do
    user = users(:one)
    head access_codes_path
    assert_redirected_to new_authentication_path

    mail = request_code_for(" #{user.email_address.upcase} ")
    assert_redirected_to new_authentication_confirmation_path
    assert_equal [ user.email_address ], mail.to
    code = mail.text_part.body.decoded.match(/is ([A-Z0-9]{6})\./)[1]

    follow_redirect!
    assert_response :success
    assert_select "input[autocomplete='one-time-code']"

    post authentication_confirmation_path, params: { code: code.downcase }
    assert_redirected_to access_codes_path
    assert cookies[:session_id]
    follow_redirect!
    assert_select "h1", "Access codes"

    assert_difference -> { user.sessions.count }, -1 do
      delete authentication_path
    end
    assert_redirected_to new_authentication_path
    assert_empty cookies[:session_id]
  end

  test "a new user requests a code, signs in, and returns to the same account" do
    assert_difference -> { User.count }, 1 do
      @mail = request_code_for(" New@example.com ")
    end
    user = User.find_by!(email_address: "new@example.com")
    assert_equal [ user.email_address ], @mail.to
    code = @mail.text_part.body.decoded.match(/is ([A-Z0-9]{6})\./)[1]

    post authentication_confirmation_path, params: { code: code }
    assert_redirected_to root_path
    assert_equal 1, user.sessions.count

    delete authentication_path
    assert_no_difference -> { User.count } do
      request_code_for("NEW@example.com")
    end
  end

  test "an invalid address creates no account or sign-in email" do
    assert_no_difference -> { User.count } do
      assert_no_enqueued_jobs do
        post authentication_path, params: { email_address: "invalid" }
      end
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /Email address/
  end

  test "confirmation requires the browser that requested the code" do
    mail = request_code_for(users(:one).email_address)
    code = mail.text_part.body.decoded.match(/is ([A-Z0-9]{6})\./)[1]

    open_session do |other_browser|
      other_browser.post authentication_confirmation_path, params: { code: code }
      other_browser.assert_redirected_to new_authentication_path
    end
  end

  private
    def request_code_for(email_address)
      capture_emails do
        perform_enqueued_jobs(only: SendAuthCodeJob) do
          post authentication_path, params: { email_address: email_address }
        end
      end.sole
    end
end
