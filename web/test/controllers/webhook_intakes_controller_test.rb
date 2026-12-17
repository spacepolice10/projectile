require "test_helper"

class WebhookIntakesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @project = @user.projects.create!(name: "Webhook project")
    @webhook = @user.webhooks.create!(project: @project, name: "External")
  end

  test "creates a task or note without a session" do
    %w[ task note ].each do |type|
      assert_difference -> { @project.records.count } do
        post webhook_intake_path(@webhook.code), params: { type: type, body: "Hello" }, as: :json
      end
      assert_response :created
      record = @project.records.find(response.parsed_body.fetch("id"))
      assert_equal type, record.recordable_type.downcase
      assert_equal @user, record.user
      assert_equal "Hello", record.recordable.body.to_plain_text
    end
  end

  test "rejects unknown or revoked codes" do
    code = @webhook.code
    @webhook.destroy!
    assert_no_difference -> { Record.count } do
      post webhook_intake_path(code), params: { type: "task", body: "Hello" }, as: :json
    end
    assert_response :not_found
  end

  test "rejects invalid types and empty bodies" do
    [ { type: "post", body: "Hello" }, { type: "note", body: "" } ].each do |payload|
      assert_no_difference -> { Record.count } do
        post webhook_intake_path(@webhook.code), params: payload, as: :json
      end
      assert_response :unprocessable_entity
    end
  end

  test "checks current membership and ignores supplied ownership" do
    contributor = users(:two)
    membership = @project.project_memberships.create!(user: contributor, role: :contributor)
    webhook = contributor.webhooks.create!(project: @project, name: "External")
    post webhook_intake_path(webhook.code), params: { type: "task", body: "Hello", user_id: @user.id, project_id: 0 }, as: :json
    assert_response :created
    assert_equal contributor, @project.records.find(response.parsed_body.fetch("id")).user

    membership.update!(role: :follower)
    assert_no_difference -> { Record.count } do
      post webhook_intake_path(webhook.code), params: { type: "task", body: "Hello" }, as: :json
    end
    assert_response :forbidden
  end
end
