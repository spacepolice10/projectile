require "test_helper"

class TaskAssignmentWorkflowsTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:one)
    @owner.update!(name: "Alex")
    @contributor = users(:two)
    @contributor.update!(name: "Sam")
    @follower = User.create!(email_address: "follower@example.com", name: "Pat", onboarding_finished_at: 1.day.ago)
    @viewer = User.create!(email_address: "viewer@example.com", name: "Lee", onboarding_finished_at: 1.day.ago)
    @outsider = User.create!(email_address: "outsider@example.com", name: "Jo", onboarding_finished_at: 1.day.ago)

    @project = @owner.projects.create!(name: "Launch")
    @contributor_membership = @project.project_memberships.create!(user: @contributor, role: :contributor)
    @project.project_memberships.create!(user: @follower, role: :follower)
    @project.project_memberships.create!(user: @viewer, role: :viewer)

    @other_project = @owner.projects.create!(name: "Solo")
  end

  test "assigning tasks enforces assignable roles, shows in Upcoming, carries over on repeat, and clears on role change or move" do
    sign_in_as @owner

    today = Date.current
    record = @project.records.create!(
      user: @owner,
      recordable: Task.new(body: "Ship release", deadline: today + 1.day, repeat_rule: "weekly")
    )

    get project_task_path(@project, record)
    assert_response :success
    assert_select "[data-controller='assignee-picker']" do
      assert_select "button[data-assignee-id='#{@owner.id}']"
      assert_select "button[data-assignee-id='#{@contributor.id}']"
      assert_select "button[data-assignee-id='#{@follower.id}']", count: 0
      assert_select "button[data-assignee-id='#{@viewer.id}']", count: 0
    end

    [ @follower, @viewer, @outsider ].each do |invalid_user|
      patch project_task_path(@project, record),
        params: { task: { assignee_id: invalid_user.id } },
        headers: { "Accept" => "application/json" }
      assert_response :unprocessable_entity
      errors = JSON.parse(response.body).fetch("errors")
      assert errors["assignee_id"].present?
      assert_nil record.reload.task.assignee_id
    end

    patch project_task_path(@project, record),
      params: { task: { assignee_id: @contributor.id } },
      headers: { "Accept" => "application/json" }
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal @contributor.id, payload["assignee_id"]
    assert_equal @contributor.id, payload.dig("assignee", "id")
    assert_equal "Sam", payload.dig("assignee", "name")
    assert_not payload["assignee"].key?("email_address")

    assert @project.activities.where(activityable: record, action: "task_updated").any? { |a| Array(a.particulars["fields"]).include?("assignee") }

    @project.records.create!(user: @owner, recordable: Task.new(body: "Unassigned task", deadline: today + 1.day))

    sign_in_as @contributor
    get upcoming_path
    assert_response :success
    assert_select "li", text: /Ship release/
    assert_select "li .task-pill--assignee", text: /Sam/
    assert_select "li", text: /Unassigned task/, count: 0

    get upcoming_path, headers: { "Accept" => "application/json" }
    assert_response :success
    upcoming_payload = JSON.parse(response.body)
    assert_equal [ record.id ], upcoming_payload.map { |item| item["id"] }
    assert_equal @contributor.id, upcoming_payload.first["assignee_id"]

    sign_in_as @owner
    assert_difference -> { @project.records.tasks.count }, 1 do
      patch project_task_path(@project, record),
        params: { task: { completed: true } },
        headers: { "Accept" => "application/json" }
      assert_response :success
    end
    spawned = @project.records.tasks.order(:id).last
    assert_not_equal record.id, spawned.id
    assert_equal @contributor.id, spawned.task.assignee_id

    patch project_membership_path(@project, @contributor_membership), params: { role: "follower" }
    assert_response :see_other
    assert_nil record.reload.task.assignee_id
    assert_nil spawned.reload.task.assignee_id

    sign_in_as @contributor
    get upcoming_path, headers: { "Accept" => "application/json" }
    assert_response :success
    assert_equal [], JSON.parse(response.body)

    sign_in_as @owner
    @contributor_membership.update!(role: :contributor)
    patch project_task_path(@project, spawned),
      params: { task: { assignee_id: @contributor.id } },
      headers: { "Accept" => "application/json" }
    assert_response :success
    assert_equal @contributor.id, spawned.reload.task.assignee_id

    patch project_task_path(@project, spawned),
      params: { project_id: @other_project.id },
      headers: { "Accept" => "application/json" }
    assert_response :success
    assert_equal @other_project.id, spawned.reload.project_id
    assert_nil spawned.task.assignee_id
  end
end
