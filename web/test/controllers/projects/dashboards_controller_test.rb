require "test_helper"

class Projects::DashboardsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @project = Project.create!(name: "Projectile", user: @user, visibility: :public)
    sign_in_as @user
  end

  test "renders posts and activities together in reverse chronological order on both routes" do
    first = @project.records.create!(user: @user, recordable: Post.new(body: "First post"))
    task = nil
    last = nil

    travel 1.minute do
      task = @project.records.create!(user: @user, recordable: Task.new(body: "Task update"))
    end
    activity = @project.activities.sole
    travel 2.minutes do
      last = @project.records.create!(user: @user, recordable: Post.new(body: "Latest post"))
    end

    other = Project.create!(name: "Other", user: @user)
    other.records.create!(user: @user, recordable: Note.new(body: "Other note"))

    [ project_path(@project), project_dashboard_path(@project) ].each do |path|
      get path
      assert_response :success
      assert_select "#posts > li" do |items|
        assert_equal [ dom_id(last), dom_id(activity), dom_id(first) ], items.map { |item| item["id"] }
      end
      assert_select "li.activity-card a[href=?]", project_task_path(@project, task), text: "Task update"
      assert_select "#posts-empty", count: 0
    end
  end

  test "shows deleted activity without a record link and keeps post composer available" do
    note = @project.records.create!(user: @user, recordable: Note.new(body: "Deleted note"))
    note.destroy!

    get project_dashboard_path(@project)
    assert_response :success
    assert_select "#posts li.activity-card", count: 2
    assert_select "#posts li.activity-card", text: /deleted a note/
    assert_select "#posts a[href=?]", project_note_path(@project, note), count: 0
    assert_select "form.post-composer"
    assert_select "#posts-empty", count: 0

    post project_posts_path(@project), params: { post: { body: "New post" } }, as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action='prepend'][target='posts']"
  end

  test "does not expose dashboard activities to nonmembers" do
    @project.records.create!(user: @user, recordable: Note.new(body: "Members only"))
    sign_in_as users(:two)

    [ project_path(@project), project_dashboard_path(@project) ].each do |path|
      get path
      assert_response :success
      assert_select "li.activity-card", count: 0
      assert_select "#posts", count: 0
    end

    @project.project_memberships.create!(user: users(:two), role: :follower)
    get project_dashboard_path(@project)
    assert_response :success
    assert_select "li.activity-card", text: /Members only/
    assert_select "form.post-composer", count: 0
  end
end
