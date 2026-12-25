require "test_helper"

class TaskListWorkflowsTest < ActionDispatch::IntegrationTest
  test "manages inbox, all, completed, and custom lists with live counts, pagination, and mobile navigation" do
    owner = users(:one)
    project = owner.projects.create!(name: "Release")
    sign_in_as owner

    post project_tasks_path(project), params: { task: { body: "Plan release" } }
    assert_response :see_other
    plan = project.records.tasks.sole
    assert_nil plan.list_id

    get project_tasks_path(project)
    assert_response :success
    assert_select "turbo-frame#task_list_sidebar" do
      assert_select "#task_list_inbox a[aria-current='page'][data-turbo-action='replace']"
      assert_select "#task_list_inbox_count", text: "1"
      assert_select "#task_list_all_count", text: "1"
      assert_select "#task_list_completed_count", text: "0"
    end
    assert_select "turbo-frame#task_pane ##{dom_id(project, :inbox_tasks)} li", text: /Plan release/

    post project_task_lists_path(project), params: { list: { name: "Launch" } }, as: :turbo_stream
    assert_response :success
    launch = project.lists.sole
    assert_select "turbo-stream[action='append'][target='task_lists'] li##{dom_id(launch)}", text: /Launch/

    post project_tasks_path(project), params: { task: { body: "Publish release", list_id: launch.id } }, as: :turbo_stream
    assert_response :success
    publish = launch.records.sole
    assert_select "turbo-stream[action='prepend'][target=?]", dom_id(launch, :tasks), text: /Publish release/
    assert_select "turbo-stream[action='update'][target=?]", dom_id(launch, :count), text: "1"
    assert_select "turbo-stream[action='update'][target='task_list_all_count']", text: "2"

    get project_task_list_path(project, launch)
    assert_response :success
    assert_select "turbo-frame#task_list_sidebar ##{dom_id(launch)} a[aria-current='page']"
    assert_select "turbo-frame#task_pane ##{dom_id(launch, :tasks)} li", text: /Publish release/, count: 1
    assert_select "turbo-frame#task_pane li", text: /Plan release/, count: 0

    patch project_task_list_path(project, launch), params: { list: { name: "Launch Day" } }, as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action='replace'][target=?]", dom_id(launch), text: /Launch Day/

    patch project_task_path(project, publish),
      params: { task: { completed: "1" } },
      headers: { "Accept" => "text/vnd.turbo-stream.html", "Turbo-Frame" => dom_id(publish, :rail) }
    assert_response :success
    assert_select "turbo-stream[action='replace'][targets=?]", "##{dom_id(publish, :rail)}"
    assert_select "turbo-stream[action='update'][target='task_list_all_count']", text: "1"
    assert_select "turbo-stream[action='update'][target='task_list_completed_count']", text: "1"
    assert_select "turbo-stream[action='update'][target=?]", dom_id(launch, :count), text: "0"

    get all_project_tasks_path(project)
    assert_response :success
    assert_select "turbo-frame#task_pane ##{dom_id(project, :all_tasks)} li", text: /Plan release/, count: 1
    assert_select "turbo-frame#task_pane li", text: /Publish release/, count: 0

    get completed_project_tasks_path(project)
    assert_response :success
    assert_select "turbo-frame#task_pane form.task-composer", count: 0
    assert_select "turbo-frame#task_pane ##{dom_id(project, :completed_tasks)} li", text: /Publish release/, count: 1

    mobile_headers = { "User-Agent" => "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) Mobile/15E148" }
    get project_tasks_path(project), headers: mobile_headers
    assert_response :success
    assert_select "header.page-header button[aria-label='Task lists'][aria-controls='workspace_sidebar_dialog']"
    assert_select "turbo-frame#task_list_sidebar button.workspace-sidebar-trigger", text: "Task lists"
    assert_select "main[data-controller='workspace-sidebar'][data-workspace-sidebar-src-value=?]", project_task_lists_path(project, active: "inbox")
    assert_select "#dialog_area.dialog-area"
    assert_select "turbo-frame#task_pane ##{dom_id(project, :inbox_tasks)} li", text: /Plan release/, count: 1

    get project_task_lists_path(project, active: "inbox"), headers: { "Turbo-Frame" => "workspace_sidebar_dialog_frame" }
    assert_response :success
    assert_select "turbo-frame#workspace_sidebar_dialog_frame" do
      assert_select "#task_list_inbox a[aria-current='page']"
      assert_select "##{dom_id(launch)} a", text: /Launch Day/
    end

    delete project_task_list_path(project, launch)
    assert_redirected_to project_tasks_path(project)
    refute Record.exists?(publish.id)
    assert Record.exists?(plan.id)
  end

  test "enforces tasks-only lists, cross-project boundaries, and JSON endpoints" do
    owner = users(:one)
    contributor = users(:two)
    project = owner.projects.create!(name: "Release")
    other_project = owner.projects.create!(name: "Private plans")
    other_list = other_project.lists.create!(name: "Private list")
    project.project_memberships.create!(user: contributor, role: :contributor)
    sign_in_as owner

    post project_task_lists_path(project), params: { list: { name: "Launch" } }, as: :json
    assert_response :created
    launch_json = response.parsed_body
    assert_equal project_task_list_url(project, launch_json["id"]), response.headers["Location"]
    assert_equal 0, launch_json["task_number"]
    assert_equal [], launch_json["tasks"]

    sign_in_as contributor
    get project_task_lists_path(project), as: :json
    assert_response :ok
    assert_equal [ launch_json["id"] ], response.parsed_body.pluck("id")

    patch project_task_list_path(project, launch_json["id"]), params: { list: { name: "Renamed" } }, as: :json
    assert_response :forbidden

    post project_tasks_path(project), params: { task: { body: "Blocked", list_id: other_list.id } }, as: :json
    assert_response :unprocessable_entity
    assert_predicate response.parsed_body.dig("errors", "list_id"), :present?

    post project_tasks_path(project), params: { task: { body: "Inbox task" } }, as: :json
    assert_response :created
    inbox_task = response.parsed_body

    post project_tasks_path(project), params: { task: { body: "Launch task", list_id: launch_json["id"] } }, as: :json
    assert_response :created
    launch_task = response.parsed_body

    get inbox_project_tasks_path(project), as: :json
    assert_response :ok
    assert_equal [ inbox_task["id"] ], response.parsed_body.pluck("id")

    get all_project_tasks_path(project), as: :json
    assert_response :ok
    assert_equal [ launch_task["id"], inbox_task["id"] ], response.parsed_body.pluck("id")

    get project_task_list_path(project, launch_json["id"]), as: :json
    assert_response :ok
    assert_equal 1, response.parsed_body["task_number"]
    assert_equal [ launch_task["id"] ], response.parsed_body["tasks"].pluck("id")

    patch project_task_path(project, launch_task["id"]), params: { task: { completed: true } }, as: :json
    assert_response :ok

    get completed_project_tasks_path(project), as: :json
    assert_response :ok
    assert_equal [ launch_task["id"] ], response.parsed_body.pluck("id")

    get project_task_list_path(project, launch_json["id"]), as: :json
    assert_response :ok
    assert_equal 0, response.parsed_body["task_number"]
    assert_equal [], response.parsed_body["tasks"]

    note_record = project.records.build(user: contributor, list_id: launch_json["id"], recordable: Note.new(body: "Note"))
    assert_not note_record.valid?
    assert_predicate note_record.errors[:list_id], :present?
  end
end
