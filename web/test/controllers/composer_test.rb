require "test_helper"

class ComposerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @project = Project.create!(name: "Composer destination", user: @user)
    sign_in_as @user
  end

  test "task composer creates a task in the selected project" do
    get composer_task_path
    assert_response :success
    assert_select "form[action=?] select[name='project_id']", tasks_path
    assert_difference [ "Record.count", "Task.count" ], 1 do
      post tasks_path, params: { project_id: @project.id, composer: "1", task: { body: "A task" } }
    end
    assert_redirected_to project_tasks_path(@project)
    assert_equal "A task", @project.records.tasks.sole.task.body.to_plain_text
  end

  test "note composer creates a note in the selected project" do
    get composer_note_path
    assert_response :success
    assert_select "form[action=?] select[name='project_id']", notes_path
    assert_difference [ "Record.count", "Note.count" ], 1 do
      post notes_path, params: { project_id: @project.id, composer: "1", note: { body: "A note" } }
    end
    assert_redirected_to project_notes_path(@project)

    post notes_path, params: { project_id: @project.id, note: { body: "A follow-up note" } }, as: :json
    assert_response :created
    note = response.parsed_body
    assert_equal @project.id, note["project_id"]
    assert_equal project_note_url(@project, note["id"]), response.headers["Location"]
  end

  test "followers cannot select or create records in a project" do
    other = Project.create!(name: "Read only", user: users(:two), visibility: :public)
    other.project_memberships.create!(user: @user, role: :follower)
    get composer_task_path
    assert_select "select[name='project_id'] option[value=?]", other.id.to_s, count: 0
    assert_no_difference "Record.count" do
      post tasks_path, params: { project_id: other.id, task: { body: "Forbidden" } }
      assert_response :forbidden
    end
  end

  test "composers preselect the personal project by default" do
    personal = @user.ensure_personal_project!
    Project.create!(name: "AAA earlier project", user: @user)

    [ composer_task_path, composer_note_path ].each do |path|
      get path
      assert_response :success
      assert_select "select[name='project_id'] option[selected][value=?]", personal.id.to_s
    end
  end
end
