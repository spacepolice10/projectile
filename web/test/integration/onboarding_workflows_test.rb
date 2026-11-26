require "test_helper"

class OnboardingWorkflowsTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  test "a new user gets a working project, completes their profile, and returns without another onboarding" do
    get access_codes_path
    assert_redirected_to new_authentication_path

    assert_difference [ "User.count", "Project.count", "ProjectMembership.count" ], 1 do
      @code = request_code_for(" New@example.com ")
    end
    user = User.find_by!(email_address: "new@example.com")
    project = user.default_project
    assert_equal "Личное", project.name
    assert project.visibility_private?
    assert project.project_memberships.find_by!(user: user).creator?

    post authentication_confirmation_path, params: { code: @code.downcase }
    assert_redirected_to onboarding_path
    follow_redirect!
    assert_response :success
    assert_select "input[name='user[name]'][autocomplete='name']"
    assert_select "input[name='user[avatar]']:not([required])"

    # Onboarding is a suggestion, so the project is usable before completing it.
    get project_tasks_path(project)
    assert_response :success
    post project_tasks_path(project), params: { task: { body: "My first task" } }
    assert_redirected_to project_task_path(project, project.records.sole)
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
    assert_equal "Личное", project.reload.name
    get user_avatar_path(user)
    assert_response :success
    assert_equal "image/webp", response.media_type

    delete authentication_path
    assert_no_difference [ "User.count", "Project.count", "ProjectMembership.count" ] do
      @code = request_code_for("NEW@example.com")
    end
    post authentication_confirmation_path, params: { code: @code }
    assert_redirected_to root_path
    get onboarding_path
    assert_redirected_to root_path

    patch project_path(project), params: { project: { name: "My space" } }
    assert_redirected_to project_path(project)
    patch profile_path, params: { user: { name: "Alexandra" } }
    assert_redirected_to profile_path
    assert_equal "Alexandra", user.reload.name
    assert_equal "My space", project.reload.name
  end

  test "an existing user can skip onboarding, return to their destination, and fill their profile later" do
    user = users(:two)
    user.update!(onboarding_finished_at: nil)
    get access_codes_path
    assert_redirected_to new_authentication_path
    code = request_code_for(user.email_address)
    post authentication_confirmation_path, params: { code: code }
    assert_redirected_to onboarding_path

    post skip_onboarding_path, params: { user: { name: "Ignored" }, return_to: "https://evil.example" }
    assert_redirected_to access_codes_path
    assert user.reload.onboarding_finished?
    assert_nil user.name
    assert_not user.avatar.attached?
    finished_at = user.onboarding_finished_at

    # Old forms cannot overwrite a profile after the onboarding has finished.
    patch onboarding_path, params: { user: { name: "Stale form" } }
    assert_redirected_to root_path
    assert_nil user.reload.name
    assert_equal finished_at, user.onboarding_finished_at

    delete authentication_path
    code = request_code_for(user.email_address)
    post authentication_confirmation_path, params: { code: code }
    assert_redirected_to root_path

    patch profile_path, params: { user: { name: "Sam", id: users(:one).id, email_address: "changed@example.com" } }
    assert_redirected_to profile_path
    assert_equal "Sam", user.reload.name
    assert_equal "two@example.com", user.email_address
    assert_equal "Alex", users(:one).reload.name
    patch user_avatar_path(user), params: { avatar: png_upload }
    assert_redirected_to profile_path
    assert user.reload.avatar.attached?
    assert_equal finished_at, user.onboarding_finished_at
  end

  test "onboarding and profile changes require authentication" do
    get onboarding_path
    assert_redirected_to new_authentication_path
    patch onboarding_path, params: { user: { name: "Intruder" } }
    assert_redirected_to new_authentication_path
    post skip_onboarding_path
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
