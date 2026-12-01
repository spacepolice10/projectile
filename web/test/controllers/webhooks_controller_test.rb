require "test_helper"

class WebhooksControllerTest < ActionDispatch::IntegrationTest
  test "creates and revokes a webhook and only reveals its secret once" do
    user = users(:one)
    project = user.projects.create!(name: "Webhook project")
    sign_in_as(user)
    post webhooks_path, params: { webhook: { name: "External", project_id: project.id } }
    assert_response :created
    assert_match "no-store", response.headers["Cache-Control"]
    url = css_select("code").sole.text
    code = url.split("/").last
    webhook = Webhook.authenticate(code)
    assert_equal project, webhook.project
    get webhooks_path
    assert_response :success
    assert_not_includes response.body, code
    delete webhook_path(webhook)
    assert_redirected_to webhooks_path
    assert_nil Webhook.authenticate(code)
  end

  test "cannot create a webhook for a project without permission" do
    project = users(:two).projects.create!(name: "Private")
    sign_in_as(users(:one))
    assert_no_difference -> { Webhook.count } do
      post webhooks_path, params: { webhook: { name: "External", project_id: project.id } }
    end
    assert_response :unprocessable_entity
  end
end
