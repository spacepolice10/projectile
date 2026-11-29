require "test_helper"

class ToastWorkflowsTest < ActionDispatch::IntegrationTest
  test "redirect notices and alerts appear once in the shared toast host" do
    user = users(:one)
    sign_in_as user

    post projects_path, params: { project: { name: "Toast project" } }
    project = user.projects.find_by!(name: "Toast project")
    assert_redirected_to project_path(project)
    follow_redirect!
    assert_select "#toasts[data-controller=toasts] .toasts--notify", text: "Project created.", count: 1
    assert_select "main", text: /Project created\./, count: 0

    sign_out
    post authentication_path, params: { email_address: user.email_address }
    assert_redirected_to new_authentication_confirmation_path
    post authentication_confirmation_path, params: { code: "WRONG1" }
    assert_redirected_to new_authentication_confirmation_path
    follow_redirect!
    assert_select "#toasts .toasts--errmsg", text: "Invalid or expired code.", count: 1
    assert_select "main [role=alert]", count: 0
  end

  test "a same-response alert is shown in the toast host" do
    previous = SessionMailer.perform_deliveries
    SessionMailer.perform_deliveries = false
    post authentication_path, params: { email_address: users(:one).email_address }

    assert_response :service_unavailable
    assert_select "#toasts .toasts--errmsg", text: /Email sign-in is unavailable/
    assert_select "main [role=alert]", count: 0
  ensure
    SessionMailer.perform_deliveries = previous
  end
end
