require "test_helper"

class TaskListWorkflowsTest < ActionDispatch::IntegrationTest
  test "tasks stay unlisted unless filed, and deleting a list only deletes its own tasks" do
    owner = users(:one)
    project = owner.projects.create!(name: "Release")
    sign_in_as owner

    post project_tasks_path(project), params: { task: { body: "Plan release" } }
    assert_response :see_other
    plan = project.records.tasks.sole
    assert_nil plan.task.list_id

    get project_tasks_path(project)
    assert_select "##{dom_id(project, :tasks)} li", text: /Plan release/
    assert_select "h2", text: "Unlisted tasks", count: 0

    post project_task_lists_path(project), params: { list: { name: "Launch" } }
    assert_response :see_other
    launch = project.lists.task.sole
    follow_redirect!
    assert_select "h1", "Launch"
    assert_select "form.task-composer input[name='task[list_id]'][value=?]", launch.id.to_s

    post project_tasks_path(project), params: { task: { body: "Publish release", list_id: launch.id } },
      headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_select "turbo-stream[action='prepend'][target=?]", "tasks_list_#{launch.id}", text: /Publish release/
    publish = launch.tasks.sole.record

    get project_tasks_path(project)
    assert_select "h2 a[href=?]", project_task_list_path(project, launch), text: "Launch"
    assert_select "##{dom_id(project, :tasks)} li", text: /Plan release/, count: 1
    assert_select "#tasks_list_#{launch.id} li", text: /Publish release/, count: 1

    get edit_project_task_path(project, plan)
    assert_select "select[name='task[list_id]'] option[value=?]", launch.id.to_s, text: "Launch"
    patch project_task_path(project, plan), params: { task: { list_id: launch.id } }
    assert_redirected_to project_task_path(project, plan)
    assert_equal launch.id, plan.task.reload.list_id
    patch project_task_path(project, plan), params: { task: { list_id: "" } }
    assert_redirected_to project_task_path(project, plan)

    delete project_task_list_path(project, launch)
    assert_redirected_to project_tasks_path(project)
    follow_redirect!
    assert_select "##{dom_id(project, :tasks)} li", text: /Plan release/, count: 1
    refute Record.exists?(publish.id)
    assert_nil plan.task.reload.list_id
  end

  test "notes and tasks have separate lists and contributors cannot file items across types or projects" do
    owner = users(:one)
    contributor = users(:two)
    project = owner.projects.create!(name: "Release")
    other_project = owner.projects.create!(name: "Private plans")
    other_list = other_project.lists.create!(name: "Private list", content_type: :task)
    project.project_memberships.create!(user: contributor, role: :contributor)
    sign_in_as owner

    post project_task_lists_path(project), params: { list: { name: "Launch" } }, as: :json
    assert_response :created
    tasks = response.parsed_body
    assert_equal project_task_list_url(project, tasks["id"]), response.headers["Location"]
    post project_note_lists_path(project), params: { list: { name: "Launch" } }, as: :json
    assert_response :created
    notes = response.parsed_body
    assert_equal project_note_list_url(project, notes["id"]), response.headers["Location"]
    assert_equal "note", notes["content_type"]
    assert_equal [], notes["notes"]

    sign_in_as contributor
    get project_task_lists_path(project), as: :json
    assert_response :ok
    assert_equal [ tasks["id"] ], response.parsed_body.pluck("id")
    get project_note_lists_path(project), as: :json
    assert_response :ok
    assert_equal [ notes["id"] ], response.parsed_body.pluck("id")
    get project_note_list_path(project, tasks["id"]), as: :json
    assert_response :not_found
    patch project_note_list_path(project, notes["id"]), params: { list: { name: "Renamed" } }, as: :json
    assert_response :forbidden

    post project_tasks_path(project), params: { task: { body: "Blocked", list_id: other_list.id } }, as: :json
    assert_response :unprocessable_entity
    assert_predicate response.parsed_body.dig("errors", "list_id"), :present?
    post project_tasks_path(project), params: { task: { body: "Blocked", list_id: notes["id"] } }, as: :json
    assert_response :unprocessable_entity
    assert_predicate response.parsed_body.dig("errors", "list_id"), :present?

    get new_project_note_path(project, list_id: notes["id"])
    assert_select "select[name='note[list_id]'] option[selected][value=?]", notes["id"].to_s, text: "Launch"
    post project_notes_path(project), params: { note: { body: "Draft release notes", list_id: notes["id"] } }, as: :json
    assert_response :created
    note = response.parsed_body
    post project_record_messages_path(project, note["id"]), params: { message: { body: "Ready to review" } }, as: :json
    assert_response :created

    get project_notes_path(project)
    assert_select "h2 a[href=?]", project_note_list_path(project, notes["id"]), text: "Launch"
    assert_select "section[aria-labelledby=?] a[href=?]", "heading_list_#{notes['id']}", project_note_path(project, note["id"])
    patch project_note_path(project, note["id"]), params: { note: { list_id: tasks["id"] } }, as: :json
    assert_response :unprocessable_entity
    assert_predicate response.parsed_body.dig("errors", "list_id"), :present?
    get project_note_list_path(project, notes["id"]), as: :json
    assert_equal [ note["id"] ], response.parsed_body["notes"].pluck("id")

    patch project_note_path(project, note["id"]), params: { note: { list_id: nil } }, as: :json
    assert_response :ok
    assert_nil response.parsed_body["list_id"]
    assert_equal note["url"], response.parsed_body["url"]
    get project_record_messages_path(project, note["id"]), as: :json
    assert_equal [ "Ready to review" ], response.parsed_body.pluck("body")

    post project_notes_path(project), params: { note: { body: "Superseded draft", list_id: notes["id"] } }, as: :json
    assert_response :created
    filed_note = response.parsed_body

    sign_in_as owner
    delete project_note_list_path(project, notes["id"]), as: :json
    assert_response :no_content
    get project_note_path(project, filed_note["id"]), as: :json
    assert_response :not_found
    get project_notes_path(project), as: :json
    assert_equal [ note["id"] ], response.parsed_body.pluck("id")
    get project_task_list_path(project, tasks["id"]), as: :json
    assert_response :ok
  end
end
