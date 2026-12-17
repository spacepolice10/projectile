require "test_helper"

class ActivityWorkflowsTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:one)
    @owner.update!(name: "Alex")
    @other = users(:two)
    @other.update!(name: "Sam")
    @project = @owner.projects.create!(name: "Launch")
  end

  test "records task, note, and webhook activities explicitly and deletes them when removed" do
    get activities_path
    assert_redirected_to new_authentication_path

    get activities_path, headers: { "Accept" => "application/json" }
    assert_response :unauthorized

    sign_in_as @owner
    get activities_path
    assert_response :success
    assert_select ".project-layout[data-mobile-view='content']"
    assert_select ".project-sidebar > nav.tabbar a[href=?][aria-current='page']", activities_path
    assert_select "#activities-empty", text: "No activity yet."

    post project_tasks_path(@project), params: { task: { body: "Ship v1" } }
    assert_response :see_other
    task = @project.records.tasks.sole

    patch project_task_path(@project, task), params: { task: { body: "Ship v1.0", deadline: "2026-12-31" } }
    assert_response :see_other

    patch project_task_path(@project, task), params: { task: { completed: true } }
    assert_response :see_other

    patch project_task_path(@project, task), params: { task: { completed: false } }
    assert_response :see_other

    post project_notes_path(@project), params: { note: { body: "Release plan\nStep one" } }
    assert_response :see_other
    note = @project.records.notes.sole

    patch project_note_path(@project, note), params: { note: { body: "Release plan\nStep one and two" } }
    assert_response :see_other

    get activities_path
    assert_response :success
    assert_select "#activities > li", count: 6
    assert_select "#activities > li:nth-child(1) a[href=?]", project_note_path(@project, note), text: /Alex updated a note: Release plan/
    assert_select "#activities > li:nth-child(2)", text: /Alex created a note: Release plan/
    assert_select "#activities > li:nth-child(3) a[href=?]", project_task_path(@project, task), text: /Alex reopened a task: Ship v1.0/
    assert_select "#activities > li:nth-child(4)", text: /Alex completed a task: Ship v1.0/
    assert_select "#activities > li:nth-child(5)", text: /Alex updated a task: Ship v1.0/
    assert_select "#activities > li:nth-child(6)", text: /Alex created a task: Ship v1.0/

    headers = { "Accept" => "application/json", "Authorization" => "Bearer #{@owner.access_codes.create!.code}" }
    get activities_path, headers: headers
    assert_response :ok
    items = response.parsed_body
    assert_equal %w[ note_updated note_created task_reopened task_completed task_updated task_created ], items.pluck("action")
    assert_equal %w[ body deadline ], items[4].dig("particulars", "fields")
    assert_equal "Alex updated a task: Ship v1.0", items[4]["description"]
    assert_equal project_task_url(@project, task), items[4].dig("activityable", "url")
    assert_nil items[0].dig("creator", "email_address")

    delete project_task_path(@project, task)
    assert_response :see_other

    get activities_path, headers: headers
    assert_response :ok
    assert_equal %w[ note_updated note_created ], response.parsed_body.pluck("action")

    webhook = @owner.webhooks.create!(project: @project, name: "CI")
    post webhook_intake_path(webhook.code), params: { type: "task", body: "From webhook" }, as: :json
    assert_response :created

    get activities_path, headers: headers
    assert_response :ok
    assert_equal "task_created", response.parsed_body.first["action"]
    assert_equal @owner.id, response.parsed_body.first.dig("creator", "id")
  end

  test "scopes activities to joined projects and hides them after membership removal" do
    private_project = @other.projects.create!(name: "Secret", visibility: :private)
    secret_task = private_project.records.create!(user: @other, recordable: Task.new(body: "Hidden"))
    secret_task.record_activity(:created, creator: @other)

    shared = @other.projects.create!(name: "Shared", visibility: :public)
    membership = shared.project_memberships.create!(user: @owner, role: :follower)
    shared_task = shared.records.create!(user: @other, recordable: Task.new(body: "Visible"))
    shared_task.record_activity(:created, creator: @other)

    sign_in_as @owner
    get activities_path
    assert_response :success
    assert_select "#activities > li", count: 1
    assert_select "#activities", text: /Visible/
    assert_select "#activities", text: /Hidden/, count: 0

    membership.destroy!
    get activities_path
    assert_response :success
    assert_select "#activities-empty", text: "No activity yet."
  end
end
