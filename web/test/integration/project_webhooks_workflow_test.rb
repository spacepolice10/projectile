require "test_helper"

class ProjectWebhooksWorkflowTest < ActionDispatch::IntegrationTest
  test "creator manages webhooks for a project through sidebar link, pause/resume, rename, and revoke" do
    creator = users(:one)
    project = creator.projects.create!(name: "Deployments")
    sign_in_as(creator)

    get project_path(project)
    assert_response :success
    assert_select ".project-navigation-actions a[href=?]", project_webhooks_path(project), text: "Webhooks"

    get project_webhooks_path(project)
    assert_response :success
    assert_select ".project-navigation-actions a[href=?][aria-current=page]", project_webhooks_path(project), text: "Webhooks"

    post project_webhooks_path(project), params: { webhook: { name: "CI alerts" } }
    assert_response :created
    assert_match "no-store", response.headers["Cache-Control"]
    intake_url = css_select(".management-secret").sole.text
    code = intake_url.split("/").last
    webhook = Webhook.authenticate(code)
    assert_equal project, webhook.project

    get project_webhooks_path(project)
    assert_response :success
    assert_select "strong", text: "CI alerts"
    assert_not_includes response.body, code

    post webhook_intake_path(code), params: { type: "task", body: "Check release" }, as: :json
    assert_response :created

    patch project_webhook_path(project, webhook), params: { webhook: { name: "Release bot", active: false } }
    assert_redirected_to project_webhooks_path(project)
    follow_redirect!
    assert_select "strong", text: "Release bot"
    assert_includes response.body, "Paused"

    post webhook_intake_path(code), params: { type: "task", body: "Should be blocked" }, as: :json
    assert_response :not_found

    patch project_webhook_path(project, webhook), params: { webhook: { active: true } }
    assert_redirected_to project_webhooks_path(project)

    post webhook_intake_path(code), params: { type: "note", body: "Resumed ok" }, as: :json
    assert_response :created

    delete project_webhook_path(project, webhook)
    assert_redirected_to project_webhooks_path(project)
    assert_nil Webhook.authenticate(code)

    post webhook_intake_path(code), params: { type: "task", body: "After revoke" }, as: :json
    assert_response :not_found
  end

  test "enforces creator, contributor, follower, and non-member boundaries on project webhooks" do
    creator = users(:one)
    contributor = users(:two)
    follower = User.create!(email_address: "follower@example.com", name: "Follower")
    project = creator.projects.create!(name: "Shared ops", visibility: :public)
    project.project_memberships.create!(user: contributor, role: :contributor)
    project.project_memberships.create!(user: follower, role: :follower)

    creator_hook = creator.webhooks.create!(project: project, name: "Creator hook")
    contributor_hook = contributor.webhooks.create!(project: project, name: "Contributor hook")

    sign_in_as(contributor)
    get project_path(project)
    assert_response :success
    assert_select ".project-navigation-actions a[href=?]", project_webhooks_path(project), text: "Webhooks"

    get project_webhooks_path(project)
    assert_response :success
    assert_includes response.body, "Contributor hook"
    assert_not_includes response.body, "Creator hook"

    patch project_webhook_path(project, creator_hook), params: { webhook: { name: "Hijacked" } }
    assert_response :not_found
    assert_equal "Creator hook", creator_hook.reload.name

    delete project_webhook_path(project, creator_hook)
    assert_response :not_found

    delete project_webhook_path(project, contributor_hook)
    assert_redirected_to project_webhooks_path(project)

    contributor_hook = contributor.webhooks.create!(project: project, name: "Contributor second hook")

    sign_in_as(follower)
    get project_path(project)
    assert_response :success
    assert_select ".project-navigation-actions a[href=?]", project_webhooks_path(project), count: 0

    get project_webhooks_path(project)
    assert_response :forbidden

    post project_webhooks_path(project), params: { webhook: { name: "Forbidden" } }
    assert_response :forbidden

    sign_in_as(creator)
    get project_webhooks_path(project)
    assert_response :success
    assert_includes response.body, "Creator hook"
    assert_includes response.body, "Contributor second hook"

    delete project_webhook_path(project, contributor_hook)
    assert_redirected_to project_webhooks_path(project)
    assert_not Webhook.exists?(contributor_hook.id)
  end

  test "supports full JSON API workflow for project webhooks without leaking secret or email" do
    creator = users(:one)
    contributor = users(:two)
    project = creator.projects.create!(name: "API webhooks", visibility: :public)
    project.project_memberships.create!(user: contributor, role: :contributor)
    creator_headers = { "Accept" => "application/json", "Authorization" => "Bearer #{creator.access_codes.create!.code}" }

    post project_webhooks_path(project), params: { webhook: { name: "" } }, headers: creator_headers, as: :json
    assert_response :unprocessable_entity
    assert response.parsed_body["errors"].key?("name")

    post project_webhooks_path(project), params: { webhook: { name: "GitHub Actions" } }, headers: creator_headers, as: :json
    assert_response :created
    assert_match "no-store", response.headers["Cache-Control"]
    created = response.parsed_body
    expected_url = project_webhook_url(project, created["id"])
    assert_equal expected_url, response.headers["Location"]
    assert_equal expected_url, created["url"]
    assert_equal project.id, created["project_id"]
    assert_match %r{/webhooks/wh_}, created["intake_url"]
    assert_not created["creator"].key?("email_address")
    assert_not_includes response.body, creator.email_address

    get project_webhooks_path(project), headers: creator_headers
    assert_response :ok
    listed = response.parsed_body.sole
    assert_equal created["id"], listed["id"]
    assert_nil listed["intake_url"]
    assert_not_includes response.body, created["intake_url"]
    assert_not_includes response.body, creator.email_address

    get project_webhook_path(project, created["id"]), headers: creator_headers
    assert_response :ok
    assert_equal created["id"], response.parsed_body["id"]
    assert_nil response.parsed_body["intake_url"]

    patch project_webhook_path(project, created["id"]), params: { webhook: { name: "Deploy Hook", active: false } }, headers: creator_headers, as: :json
    assert_response :ok
    assert_equal "Deploy Hook", response.parsed_body["name"]
    assert_equal false, response.parsed_body["active"]

    delete project_webhook_path(project, created["id"]), headers: creator_headers
    assert_response :no_content
  end
end
