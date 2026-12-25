require "test_helper"

class WebhookIntakesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @project = @user.projects.create!(name: "Webhook project")
    @webhook = @project.webhooks.create!(name: "External")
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

  test "rejects unknown, paused, or revoked codes" do
    code = @webhook.code
    @webhook.update!(active: false)
    assert_no_difference -> { Record.count } do
      post webhook_intake_path(code), params: { type: "task", body: "Hello" }, as: :json
    end
    assert_response :not_found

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

  test "ignores supplied ownership parameters" do
    other = users(:two)
    post webhook_intake_path(@webhook.code), params: { type: "task", body: "Hello", user_id: other.id, project_id: 0 }, as: :json
    assert_response :created
    record = @project.records.find(response.parsed_body.fetch("id"))
    assert_equal @project, record.project
    assert_equal @user, record.user
  end
end
