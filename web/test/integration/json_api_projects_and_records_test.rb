require "test_helper"

class JsonApiProjectsAndRecordsTest < ActionDispatch::IntegrationTest
  setup do
    @creator = users(:one)
    @other = users(:two)
    @creator_headers = bearer_headers(@creator)
    @other_headers = bearer_headers(@other)
  end

  test "full project, task, note, and message lifecycle over JSON with authorization boundaries" do
    post projects_path,
      params: { project: { name: "Rocket", description: "<p>Build it</p>", visibility: "private" } },
      headers: @creator_headers,
      as: :json

    assert_response :created
    project = response.parsed_body
    assert_equal project_url(project["id"]), response.headers["Location"]
    assert_equal "Rocket", project["name"]
    assert_equal "Build it", project["description"]
    assert_includes project["description_html"], "Build it"
    assert_equal "private", project["visibility"]
    assert_equal "creator", project["role"]
    assert_equal 1, project["members_count"]

    get root_path, headers: @creator_headers
    assert_response :ok
    assert_includes response.parsed_body.map { |p| p["id"] }, project["id"]

    get project_path(project["id"]), headers: @other_headers
    assert_response :not_found

    patch project_path(project["id"]),
      params: { project: { name: "" } },
      headers: @creator_headers,
      as: :json
    assert_response :unprocessable_entity
    assert_predicate response.parsed_body["name"], :present?

    patch project_path(project["id"]),
      params: { project: { name: "Rocket v2" } },
      headers: @creator_headers,
      as: :json
    assert_response :ok
    assert_equal "Rocket v2", response.parsed_body["name"]

    post project_tasks_path(project["id"]),
      params: { task: { body: "<p>Ship API</p>", completed: false } },
      headers: @creator_headers,
      as: :json
    assert_response :created
    task = response.parsed_body
    assert_equal project_task_url(project["id"], task["id"]), response.headers["Location"]
    assert_equal "Ship API", task["body"]
    assert_equal false, task["completed"]
    assert_equal @creator.name, task.dig("user", "name")
    assert_nil task.dig("user", "email_address")

    get project_tasks_path(project["id"]), headers: @creator_headers
    assert_response :ok
    assert_equal [ task["id"] ], response.parsed_body.map { |t| t["id"] }

    patch project_task_path(project["id"], task["id"]),
      params: { task: { completed: true } },
      headers: @creator_headers,
      as: :json
    assert_response :ok
    assert_equal true, response.parsed_body["completed"]

    post project_notes_path(project["id"]),
      params: { note: { body: "<p>Spec</p><p>Details</p>" } },
      headers: @creator_headers,
      as: :json
    assert_response :created
    note = response.parsed_body
    assert_equal project_note_url(project["id"], note["id"]), response.headers["Location"]
    assert_equal "Spec", note["title"]
    assert_equal "Spec\n\nDetails", note["body"]

    get project_notes_path(project["id"]), headers: @creator_headers
    assert_response :ok
    assert_equal [ note["id"] ], response.parsed_body.map { |n| n["id"] }

    patch project_note_path(project["id"], note["id"]),
      params: { note: { body: "<p>Spec v2</p>" } },
      headers: @creator_headers,
      as: :json
    assert_response :ok
    assert_equal "Spec v2", response.parsed_body["title"]

    post project_record_messages_path(project["id"], task["id"]),
      params: { message: { body: "<p>Looks good</p>" } },
      headers: @creator_headers,
      as: :json
    assert_response :created
    message = response.parsed_body
    assert_equal "Looks good", message["body"]
    assert_equal task["id"], message["record_id"]

    get project_record_messages_path(project["id"], task["id"]), headers: @creator_headers
    assert_response :ok
    assert_equal [ message["id"] ], response.parsed_body.map { |m| m["id"] }

    patch project_record_message_path(project["id"], task["id"], message["id"]),
      params: { message: { body: "<p>Updated</p>" } },
      headers: @creator_headers,
      as: :json
    assert_response :ok
    assert_equal "Updated", response.parsed_body["body"]

    Project.find(project["id"]).project_memberships.create!(user: @other, role: :viewer)

    post project_tasks_path(project["id"]),
      params: { task: { body: "Blocked" } },
      headers: @other_headers,
      as: :json
    assert_response :forbidden
    assert_equal({ "error" => "Forbidden" }, response.parsed_body)

    post project_record_messages_path(project["id"], task["id"]),
      params: { message: { body: "Blocked" } },
      headers: @other_headers,
      as: :json
    assert_response :forbidden

    delete project_record_message_path(project["id"], task["id"], message["id"]), headers: @creator_headers
    assert_response :no_content

    delete project_task_path(project["id"], task["id"]), headers: @creator_headers
    assert_response :no_content

    delete project_note_path(project["id"], note["id"]), headers: @creator_headers
    assert_response :no_content

    delete project_path(project["id"]), headers: @creator_headers
    assert_response :no_content
  end

  test "deleting a personal project over JSON is forbidden" do
    personal = @creator.ensure_personal_project!

    delete project_path(personal), headers: @creator_headers
    assert_response :forbidden
    assert_equal({ "error" => "Forbidden" }, response.parsed_body)
  end

  private
    def bearer_headers(user)
      code = user.access_codes.create!(description: "Test CLI")
      {
        "Accept" => "application/json",
        "Authorization" => "Bearer #{code.code}"
      }
    end
end
