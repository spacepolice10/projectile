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
    assert_select "form[action=?] .project-picker input[type='hidden'][name='project_id']", tasks_path
    assert_select "form[action=?] .deadline-picker input[type='hidden'][name='task[deadline]']", tasks_path
    assert_difference [ "Record.count", "Task.count" ], 1 do
      post tasks_path, params: { project_id: @project.id, composer: "1", task: { body: "A task", deadline: "2027-02-18" } }
    end
    assert_redirected_to project_tasks_path(@project)
    created = @project.records.tasks.sole.task
    assert_equal "A task", created.body.to_plain_text
    assert_equal Date.new(2027, 2, 18), created.deadline
  end

  test "note composer creates a note in the selected project" do
    get composer_note_path
    assert_response :success
    assert_select "form[action=?] .project-picker input[type='hidden'][name='project_id']", notes_path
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
    assert_select ".project-picker button[data-project-id=?]", other.id.to_s, count: 0
    assert_no_difference "Record.count" do
      post tasks_path, params: { project_id: other.id, task: { body: "Forbidden" } }
      assert_response :forbidden
    end
  end

  test "composers preselect the personal project by default" do
    personal = @user.ensure_personal_project!
    Project.create!(name: "AAA earlier project", user: @user)

    [ composer_task_path, composer_note_path, composer_post_path ].each do |path|
      get path
      assert_response :success
      assert_select ".project-picker input[type='hidden'][name='project_id'][value=?]", personal.id.to_s
      assert_select ".project-picker button[data-project-id=?][aria-pressed='true']", personal.id.to_s
    end
  end

  test "composers render into the dialog frame and create records over turbo stream with a toast" do
    get composer_task_path, headers: { "Turbo-Frame" => "composer_dialog_frame" }
    assert_response :success
    assert_select "turbo-frame#composer_dialog_frame .composer-dialog-body--task .task-composer"
    assert_select "turbo-frame#composer_dialog_frame .project-picker input[type='hidden'][name='project_id']"
    assert_select "turbo-frame#composer_dialog_frame .deadline-picker input[type='hidden'][name='task[deadline]']"

    assert_difference [ "Record.count", "Task.count" ], 1 do
      post tasks_path, params: { project_id: @project.id, composer: "1", task: { body: "Quick task" } }, as: :turbo_stream
    end
    assert_response :success
    assert_select "turbo-stream[action='prepend'][target=?]", dom_id(@project, :inbox_tasks)
    assert_select "turbo-stream[action='prepend'][target=?]", dom_id(@project, :all_tasks)
    assert_select "turbo-stream[action='append'][target='toasts']", text: /Task added/

    get composer_note_path, headers: { "Turbo-Frame" => "composer_dialog_frame" }
    assert_response :success
    assert_select "turbo-frame#composer_dialog_frame #composer-note-form"
    assert_select "turbo-frame#composer_dialog_frame .project-picker input[type='hidden'][name='project_id']"

    assert_difference [ "Record.count", "Note.count" ], 1 do
      post notes_path, params: { project_id: @project.id, composer: "1", note: { body: "Quick note" } }, as: :turbo_stream
    end
    assert_response :success
    assert_select "turbo-stream[action='prepend'][target='notes']"
    assert_select "turbo-stream[action='append'][target='toasts']", text: /Note created/

    get composer_post_path, headers: { "Turbo-Frame" => "composer_dialog_frame" }
    assert_response :success
    assert_select "turbo-frame#composer_dialog_frame .composer-dialog-body--task .post-composer"
    assert_select "turbo-frame#composer_dialog_frame .project-picker input[type='hidden'][name='project_id']"

    assert_difference [ "Record.count", "Post.count" ], 1 do
      post posts_path, params: { project_id: @project.id, composer: "1", post: { body: "Quick post" } }, as: :turbo_stream
    end
    assert_response :success
    assert_select "turbo-stream[action='prepend'][target='posts']"
    assert_select "turbo-stream[action='append'][target='toasts']", text: /Post published/
  end
end
