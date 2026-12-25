require "test_helper"

class TaskListWorkflowsTest < ActionDispatch::IntegrationTest
  test "organizes tasks across built-in Inbox, Favorites, Completed, and All views in HTML and JSON" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")

    sign_in_as owner
    post project_tasks_path(project), params: { task: { body: "Plan release" } }, as: :turbo_stream
    assert_response :success
    plan = project.records.tasks.sole
    assert_select "turbo-stream[action='prepend'][target='#{dom_id(project, :inbox_tasks)}']"
    assert_select "turbo-stream[action='update'][target='task_list_inbox_count'] template", text: "1"
    assert_select "turbo-stream[action='update'][target='task_list_all_count'] template", text: "1"

    post project_tasks_path(project), params: { task: { body: "Ship release" } }, as: :turbo_stream
    assert_response :success
    ship = project.records.tasks.order(:id).last

    post project_record_favorite_path(project, plan), as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action='update'][target='task_list_favorites_count'] template", text: "1"

    patch project_task_path(project, ship),
      params: { task: { completed: true } },
      headers: { "Turbo-Frame" => dom_id(ship) },
      as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action='update'][target='task_list_inbox_count'] template", text: "1"
    assert_select "turbo-stream[action='update'][target='task_list_favorites_count'] template", text: "1"
    assert_select "turbo-stream[action='update'][target='task_list_completed_count'] template", text: "1"
    assert_select "turbo-stream[action='update'][target='task_list_all_count'] template", text: "2"

    get inbox_project_tasks_path(project)
    assert_response :success
    assert_select "#task_list_inbox a[aria-current='page']"
    assert_select "#task_list_favorites"
    assert_select "#task_list_completed"
    assert_select "#task_list_all"
    assert_select "turbo-frame#task_pane ##{dom_id(project, :inbox_tasks)} li", text: /Plan release/, count: 1
    assert_select "turbo-frame#task_pane ##{dom_id(project, :inbox_tasks)} li", text: /Ship release/, count: 0

    get favorites_project_tasks_path(project)
    assert_response :success
    assert_select "#task_list_favorites a[aria-current='page']"
    assert_select "turbo-frame#task_pane form.task-composer", count: 0
    assert_select "turbo-frame#task_pane ##{dom_id(project, :favorites_tasks)} li", text: /Plan release/, count: 1
    assert_select "turbo-frame#task_pane ##{dom_id(project, :favorites_tasks)} li", text: /Ship release/, count: 0

    get completed_project_tasks_path(project)
    assert_response :success
    assert_select "#task_list_completed a[aria-current='page']"
    assert_select "turbo-frame#task_pane form.task-composer", count: 0
    assert_select "turbo-frame#task_pane ##{dom_id(project, :completed_tasks)} li", text: /Ship release/, count: 1
    assert_select "turbo-frame#task_pane ##{dom_id(project, :completed_tasks)} li", text: /Plan release/, count: 0

    get all_project_tasks_path(project)
    assert_response :success
    assert_select "#task_list_all a[aria-current='page']"
    assert_select "turbo-frame#task_pane ##{dom_id(project, :all_tasks)} li", text: /Plan release/, count: 1
    assert_select "turbo-frame#task_pane ##{dom_id(project, :all_tasks)} li", text: /Ship release/, count: 1

    get inbox_project_tasks_path(project), as: :json
    assert_response :ok
    assert_equal [ plan.id ], response.parsed_body.map { |item| item["id"] }

    get favorites_project_tasks_path(project), as: :json
    assert_response :ok
    assert_equal [ plan.id ], response.parsed_body.map { |item| item["id"] }

    get completed_project_tasks_path(project), as: :json
    assert_response :ok
    assert_equal [ ship.id ], response.parsed_body.map { |item| item["id"] }

    get all_project_tasks_path(project), as: :json
    assert_response :ok
    assert_equal [ ship.id, plan.id ], response.parsed_body.map { |item| item["id"] }
  end
end
