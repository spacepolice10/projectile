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

    personal_project = user.ensure_personal_project!
    delete project_path(personal_project)
    assert_redirected_to project_path(personal_project)
    follow_redirect!
    assert_select "#toasts .toasts--errmsg li", text: "Your personal project cannot be deleted.", count: 1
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
