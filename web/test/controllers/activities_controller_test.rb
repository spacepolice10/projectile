require "test_helper"

class ActivitiesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @project = Project.create!(name: "Joined", user: @user)
    @other = Project.create!(name: "Unjoined", user: users(:two), visibility: :public)
    @record = @project.records.create!(user: @user, recordable: Task.new(body: "Visible task"))
    @other.records.create!(user: users(:two), recordable: Note.new(body: "Hidden note"))
    sign_in_as @user
  end

  test "only shows activities from joined projects" do
    get activities_path
    assert_response :success
    assert_select "li", text: /Visible task/
    assert_select "li", text: /Hidden note/, count: 0

    get project_activities_path(@project)
    assert_response :success
    assert_select "a[href=?]", project_task_path(@project, @record), text: "Visible task"

    get project_activities_path(@other)
    assert_response :forbidden
  end

  test "aggregates activities across joined projects including personal projects" do
    personal = @user.ensure_personal_project!
    personal.records.create!(user: @user, recordable: Task.new(body: "Personal task"))
    shared = Project.create!(name: "Shared", user: users(:two))
    shared.project_memberships.create!(user: @user, role: :follower)
    shared.records.create!(user: users(:two), recordable: Note.new(body: "Shared note"))
    private_project = Project.create!(name: "Private project", user: users(:two))
    private_project.records.create!(user: users(:two), recordable: Task.new(body: "Private task"))

    get projects_path
    assert_select "nav.tabbar a[href=?]", activities_path

    get activities_path
    assert_response :success
    assert_select "nav.tabbar a[href=?][aria-current='page']", activities_path
    assert_select "li.activity-card", text: /Visible task/
    assert_select "li.activity-card", text: /Personal task/
    assert_select "li.activity-card", text: /Shared note/
    assert_select "li.activity-card", text: /Private task/, count: 0
    assert_select "li.activity-card", text: /Hidden note/, count: 0
    assert_select "li.activity-card a[href=?]", project_activities_path(shared), text: "Shared"
  end

  test "shows distinct completion and reopening descriptions" do
    patch project_task_path(@project, @record), params: { task: { completed: "1" } }
    patch project_task_path(@project, @record), params: { task: { completed: "0" } }

    get project_activities_path(@project)
    assert_response :success
    assert_select "li", text: /completed a task/
    assert_select "li", text: /reopened a task/
  end

  test "deleted records remain in the feed without links" do
    delete project_task_path(@project, @record)
    assert_redirected_to project_tasks_path(@project)

    get project_activities_path(@project)
    assert_response :success
    assert_select "li", text: /deleted a task/
    assert_select "a[href=?]", project_task_path(@project, @record), count: 0
  end

  test "followers see activity and lose access when leaving" do
    membership = @other.project_memberships.create!(user: @user, role: :follower)
    get project_activities_path(@other)
    assert_response :success
    assert_select "li", text: /Hidden note/
    membership.destroy!

    get activities_path
    assert_select "li", text: /Hidden note/, count: 0
  end

  test "paginates without repeating activities" do
    50.times do |i|
      @project.records.create!(user: @user, recordable: Note.new(body: "Note #{i}"))
    end

    get project_activities_path(@project)
    assert_response :success
    assert_select "li[id^='activity_']", count: 50
    get project_activities_path(@project, before: @project.activities.order(id: :desc).offset(49).first.id)
    assert_response :success
    assert_select "li[id^='activity_']", count: 1
    assert_select "li", text: /Visible task/
  end
end
