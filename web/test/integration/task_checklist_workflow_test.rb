require "test_helper"

class TaskChecklistWorkflowTest < ActionDispatch::IntegrationTest
  test "a contributor updates task details and a checklist without expanding its permissions" do
    owner = users(:one)
    contributor = users(:two)
    project = owner.projects.create!(name: "Workshop", visibility: :private)
    membership = project.project_memberships.create!(user: contributor, role: :contributor)
    headers = { "Accept" => "application/json", "Authorization" => "Bearer #{contributor.access_codes.create!.code}" }
    post project_tasks_path(project), params: { task: { body: "Prepare the workshop" } }, headers: headers, as: :json
    assert_response :created
    record = project.records.tasks.find(response.parsed_body.fetch("id"))

    patch project_task_path(project, record), headers: headers, as: :json,
      params: { task: { deadline: "2027-02-18", note: "<p>Confirm access with the <strong>venue</strong>.</p>" } }
    assert_response :ok
    assert_equal "2027-02-18", response.parsed_body["deadline"]
    assert_equal "Confirm access with the venue.", response.parsed_body["note"]
    assert_includes response.parsed_body["note_html"], "<strong>venue</strong>"
    assert_equal "Prepare the workshop", response.parsed_body["body"]

    collection = project_task_subtasks_path(project, record)
    post collection, headers: headers, as: :json, params: { subtask: { name: "  " } }
    assert_response :unprocessable_entity
    assert_predicate response.parsed_body["name"], :present?
    assert_nil record.task.reload.tasklist

    post collection, headers: headers, as: :json, params: { subtask: { name: "Ask about keys" } }
    assert_response :created
    first_url = response.headers["Location"]
    assert_equal first_url, response.parsed_body["url"]
    first_id = response.parsed_body["id"]

    post collection, headers: headers, as: :json, params: { subtask: { name: "Print the agenda" } }
    assert_response :created
    second_id = response.parsed_body["id"]

    8.times do |i|
      post collection, headers: headers, as: :json, params: { subtask: { name: "Extra step #{i + 1}" } }
      assert_response :created
    end
    post collection, headers: headers, as: :json, params: { subtask: { name: "Eleventh step" } }
    assert_response :unprocessable_entity
    assert_predicate response.parsed_body["base"], :present?
    record.task.subtasks.where("name LIKE ?", "Extra step %").destroy_all

    patch first_url, headers: headers, as: :json, params: { subtask: { name: "Collect the keys", completed: true } }
    assert_response :ok

    other_record = project.records.create!(user: owner, recordable: Task.new(body: "Send invitations"))
    patch project_task_subtask_path(project, other_record, first_id), headers: headers, as: :json,
      params: { subtask: { completed: false } }
    assert_response :not_found

    membership.update!(role: :viewer)
    get project_task_path(project, record), headers: headers
    assert_response :ok
    task = response.parsed_body
    assert_equal "2027-02-18", task["deadline"]
    assert_equal false, task["completed"]
    assert_equal [ [ first_id, "Collect the keys", true ], [ second_id, "Print the agenda", false ] ],
      task["subtasks"].map { |subtask| subtask.values_at("id", "name", "completed") }

    get collection, headers: headers
    assert_response :ok
    assert_equal task["subtasks"], response.parsed_body

    get first_url, headers: headers
    assert_response :ok
    assert_equal "Collect the keys", response.parsed_body["name"]

    delete first_url, headers: headers
    assert_response :forbidden

    membership.destroy!
    get first_url, headers: headers
    assert_response :not_found

    owner_headers = { "Accept" => "application/json", "Authorization" => "Bearer #{owner.access_codes.create!.code}" }
    delete first_url, headers: owner_headers
    assert_response :no_content
    delete project_task_path(project, record), headers: owner_headers
    assert_response :no_content
    assert_not Subtask.exists?(second_id)
  end

  test "completing a repeating task spawns the next occurrence anchored to its deadline" do
    owner = users(:one)
    project = owner.projects.create!(name: "Ops")
    headers = { "Accept" => "application/json", "Authorization" => "Bearer #{owner.access_codes.create!.code}" }

    post project_tasks_path(project), headers: headers, as: :json,
      params: { task: { body: "Weekly review", deadline: "2027-02-18", repeat_rule: "every:2:weeks:thu" } }
    assert_response :created
    original = project.records.tasks.find(response.parsed_body.fetch("id"))
    assert_equal "every:2:weeks:thu", response.parsed_body["repeat_rule"]
    assert_equal "Every 2 weeks on Thu", response.parsed_body["repeat_label"]

    post project_task_subtasks_path(project, original), headers: headers, as: :json,
      params: { subtask: { name: "Check metrics" } }
    assert_response :created
    patch response.headers["Location"], headers: headers, as: :json, params: { subtask: { completed: true } }
    assert_response :ok

    assert_difference -> { project.records.tasks.count }, 1 do
      patch project_task_path(project, original), headers: headers, as: :json,
        params: { task: { completed: true } }
      assert_response :ok
    end

    assert original.task.reload.completed?
    assert_nil original.task.repeat_rule

    spawned = project.records.open_tasks.sole
    assert_equal "Weekly review", spawned.task.body.to_plain_text
    assert_equal Date.new(2027, 3, 4), spawned.task.deadline
    assert_equal "every:2:weeks:thu", spawned.task.repeat_rule
    assert_equal [ [ "Check metrics", false ] ], spawned.task.subtasks.pluck(:name, :completed)
  end
end
