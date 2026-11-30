require "test_helper"

class OnboardingWorkflowsTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  test "a new user gets a working project, completes their profile, and returns without another onboarding" do
    get access_codes_path
    assert_redirected_to new_authentication_path

    assert_no_difference [ "User.count", "Project.count", "ProjectMembership.count" ] do
      @code = request_code_for(" New@example.com ")
      post authentication_confirmation_path, params: { code: "invalid" }
    end
    assert_not User.exists?(email_address: "new@example.com")
    assert_difference [ "User.count", "Project.count", "ProjectMembership.count" ], 1 do
      post authentication_confirmation_path, params: { code: @code.downcase }
    end
    user = User.find_by!(email_address: "new@example.com")
    project = user.personal_project
    assert project.personal?
    assert_equal "Personal", project.name
    assert project.visibility_private?
    assert project.project_memberships.find_by!(user: user).creator?

    assert_redirected_to onboarding_path
    follow_redirect!
    assert_response :success
    assert_select "input[name='user[name]'][autocomplete='name']"
    assert_select "input[name='user[avatar]']:not([required])"

    get project_tasks_path(project)
    assert_redirected_to onboarding_path
    assert_not user.reload.onboarding_finished?

    patch onboarding_path, params: { user: { name: "   " } }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /Name can't be blank/
    assert_not user.reload.onboarding_finished?

    invalid_upload = Rack::Test::UploadedFile.new(StringIO.new("not an image"), "image/png", original_filename: "bad.png")
    patch onboarding_path, params: { user: { name: "Alex", avatar: invalid_upload } }
    assert_response :unprocessable_entity
    assert_nil user.reload.name
    assert_not user.onboarding_finished?

    patch onboarding_path, params: { user: {
      name: " Alex ", avatar: png_upload, id: users(:one).id, email_address: "hijacked@example.com"
    } }
    assert_redirected_to access_codes_path
    assert_equal "Alex", user.reload.name
    assert_equal "new@example.com", user.email_address
    assert user.onboarding_finished?
    assert user.avatar.attached?
    assert_equal "Alex", project.reload.name
    get user_avatar_path(user)
    assert_response :success
    assert_equal "image/webp", response.media_type
    get project_avatar_path(project)
    assert_response :success
    assert_equal "image/webp", response.media_type

    delete authentication_path
    assert_no_difference [ "User.count", "Project.count", "ProjectMembership.count" ] do
      @code = request_code_for("NEW@example.com")
      post authentication_confirmation_path, params: { code: @code }
    end
    assert_redirected_to root_path
    get onboarding_path
    assert_redirected_to root_path

    patch project_path(project), params: { project: { name: "My space", description: "My desk" } }
    assert_redirected_to project_path(project)
    assert_equal "Alex", project.reload.name
    assert_equal "My desk", project.description.to_plain_text
    get edit_profile_path
    assert_response :success
    assert_select "form[data-form][action=?]", profile_path do
      assert_select "input[name='user[name]'][value='Alex']"
      assert_select "input[name='user[avatar]']"
      assert_select "input[name='user[email_address]'][disabled][value='new@example.com']"
      assert_select "[data-upload] a[href=?][data-turbo-method='delete'][aria-label='Remove avatar']", user_avatar_path(user)
    end

    patch profile_path, params: { user: { name: "Alexandra" } }
    assert_redirected_to edit_profile_path
    assert_equal "Alexandra", user.reload.name
    assert_equal "Alexandra", project.reload.name
  end

  test "onboarding and profile changes require authentication" do
    get onboarding_path
    assert_redirected_to new_authentication_path
    patch onboarding_path, params: { user: { name: "Intruder" } }
    assert_redirected_to new_authentication_path
    get edit_profile_path
    assert_redirected_to new_authentication_path
    patch profile_path, params: { user: { name: "Intruder" } }
    assert_redirected_to new_authentication_path
    assert_equal "Alex", users(:one).reload.name
    assert_nil users(:two).reload.name
  end

  private
    def request_code_for(email_address)
      mail = capture_emails do
        perform_enqueued_jobs(only: SendAuthCodeJob) do
          post authentication_path, params: { email_address: email_address }
        end
      end.sole
      assert_redirected_to new_authentication_confirmation_path
      assert_equal [ email_address.strip.downcase ], mail.to
      mail.text_part.body.decoded.match(/is ([A-Z0-9]{6})\./)[1]
    end

    def png_upload
      image = Vips::Image.black(32, 32).pngsave_buffer
      Rack::Test::UploadedFile.new(StringIO.new(image), "image/png", original_filename: "avatar.png")
    end
end
