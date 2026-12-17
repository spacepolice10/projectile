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

  test "manages webhooks over JSON without leaking the secret after creation" do
    user = users(:one)
    project = user.projects.create!(name: "API webhook project")
    headers = { "Accept" => "application/json", "Authorization" => "Bearer #{user.access_codes.create!.code}" }

    post webhooks_path, params: { webhook: { name: "Zapier", project_id: project.id } }, headers: headers, as: :json
    assert_response :created
    assert_match "no-store", response.headers["Cache-Control"]
    created = response.parsed_body
    assert_equal project.id, created["project_id"]
    assert_equal webhook_url(created["id"]), created["url"]
    assert_match %r{/webhooks/wh_}, created["intake_url"]

    get webhooks_path, headers: headers
    assert_response :ok
    listed = response.parsed_body.sole
    assert_equal created["id"], listed["id"]
    assert_equal webhook_url(created["id"]), listed["url"]
    assert_nil listed["intake_url"]
    assert_not_includes response.body, created["intake_url"]

    delete webhook_path(created["id"]), headers: headers
    assert_response :no_content
  end
end
