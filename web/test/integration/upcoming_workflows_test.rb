require "test_helper"

class UpcomingWorkflowsTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:one)
    @owner.update!(name: "Alex")
    @other = users(:two)
    @other.update!(name: "Sam")
    @project = @owner.projects.create!(name: "Launch")
  end

  test "lists only the signed-in user's incomplete tasks due within the next 5 days" do
    get upcoming_path
    assert_redirected_to new_authentication_path

    get upcoming_path, headers: { "Accept" => "application/json" }
    assert_response :unauthorized

    today = Date.current
    due_today = @project.records.create!(user: @owner, recordable: Task.new(body: "Due today", deadline: today))
    due_in_5 = @project.records.create!(user: @owner, recordable: Task.new(body: "Due in 5 days", deadline: today + 5.days))
    @project.records.create!(user: @owner, recordable: Task.new(body: "Due in 6 days", deadline: today + 6.days))
    @project.records.create!(user: @owner, recordable: Task.new(body: "Overdue task", deadline: today - 1.day))
    @project.records.create!(user: @owner, recordable: Task.new(body: "Completed soon", deadline: today + 1.day, completed: true))
    @project.records.create!(user: @other, recordable: Task.new(body: "Other user task", deadline: today + 1.day))

    sign_in_as @owner
    get upcoming_path
    assert_response :success
    assert_select "nav.tabbar a[href=?][data-workspace-dialog='true'][data-workspace-dialog-label='Upcoming']", upcoming_path
    assert_select "turbo-frame#workspace_dialog_frame" do
      assert_select "li", text: /Due today/
      assert_select "li", text: /Due in 5 days/
      assert_select "li", text: /Due in 6 days/, count: 0
      assert_select "li", text: /Overdue task/, count: 0
      assert_select "li", text: /Completed soon/, count: 0
      assert_select "li", text: /Other user task/, count: 0
    end

    get upcoming_path, headers: { "Accept" => "application/json" }
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal [ due_today.id, due_in_5.id ], payload.map { |item| item["id"] }
    assert_equal [ "Due today", "Due in 5 days" ], payload.map { |item| item["body"] }
  end
end
