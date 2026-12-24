require "test_helper"

class SearchWorkflowsTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:one)
    @owner.update!(name: "Alex")
    @other = users(:two)
    @other.update!(name: "Sam")
    @project = @owner.projects.create!(name: "Launch")
  end

  test "indexes tasks, notes, posts, and subtasks across HTML and JSON with typo fallback and recent selections" do
    get search_path
    assert_redirected_to new_authentication_path

    get search_path, headers: { "Accept" => "application/json" }
    assert_response :unauthorized

    sign_in_as @owner
    get search_path
    assert_response :success
    assert_select ".project-layout[data-mobile-view='content']"
    assert_select ".project-sidebar > header.project-sidebar-heading a[href=?][aria-current='page']", search_path
    assert_select ".project-sidebar > nav.tabbar[data-mobile-hidden]", count: 1
    assert_select "#search-empty", text: "Type to search tasks, notes, and posts."

    post project_tasks_path(@project), params: { task: { body: "Deploy release pipeline", note: "Verify staging canary" } }
    assert_response :see_other
    task_record = @project.records.tasks.sole

    post project_task_subtasks_path(@project, task_record), params: { subtask: { name: "Warmup CDN cache" } }
    assert_response :see_other
    subtask = task_record.task.subtasks.sole

    post project_notes_path(@project), params: { note: { body: "Café roadmap\nMilestones for autumn" } }
    assert_response :see_other
    note_record = @project.records.notes.sole

    post project_posts_path(@project), params: { post: { body: "Weekly kickoff update" } }
    assert_response :see_other
    post_record = @project.records.posts.sole

    get search_path, params: { search_term: "release" }
    assert_response :success
    assert_select "#search-results > li", count: 1
    assert_select "#search-results a[href=?]", project_task_path(@project, task_record)
    assert_select "#search-results mark", text: "release"

    get search_path, params: { search_term: "canary" }
    assert_response :success
    assert_select "#search-results a[href=?]", project_task_path(@project, task_record)

    get search_path, params: { search_term: "warmup" }
    assert_response :success
    assert_select "#search-results a[href=?]", project_task_path(@project, task_record)

    get search_path, params: { search_term: "cafe" }
    assert_response :success
    assert_select "#search-results a[href=?]", project_note_path(@project, note_record)

    get search_path, params: { search_term: "relese" }
    assert_response :success
    assert_select "#search-results a[href=?]", project_task_path(@project, task_record)

    get search_path, params: { search_term: "kickoff" }
    assert_response :success
    assert_select "#search-results a[href=?]", project_dashboard_path(@project, anchor: dom_id(post_record))

    headers = { "Accept" => "application/json", "Authorization" => "Bearer #{@owner.access_codes.create!.code}" }
    get search_path, params: { search_term: "roadmap" }, headers: headers
    assert_response :ok
    results = response.parsed_body
    assert_equal [ note_record.id ], results.pluck("id")
    assert_equal "note", results.first["type"]
    assert_equal "Café roadmap", results.first["name"]
    assert_equal project_note_url(@project, note_record), results.first["url"]
    assert_nil results.first.dig("user", "email_address")

    patch project_task_path(@project, task_record), params: { task: { body: "Ship production cluster" } }
    assert_response :see_other
    patch project_task_subtask_path(@project, task_record, subtask), params: { subtask: { name: "Prime edge nodes" } }
    assert_response :see_other

    get search_path, params: { search_term: "pipeline" }, headers: headers
    assert_response :ok
    assert_empty response.parsed_body

    get search_path, params: { search_term: "cluster" }, headers: headers
    assert_response :ok
    assert_equal [ task_record.id ], response.parsed_body.pluck("id")

    get search_path, params: { search_term: "prime" }, headers: headers
    assert_response :ok
    assert_equal [ task_record.id ], response.parsed_body.pluck("id")

    post search_selection_path, params: { searchable_type: "Record", searchable_id: note_record.id }, headers: headers
    assert_response :no_content
    post search_selection_path, params: { searchable_type: "Record", searchable_id: task_record.id }, headers: headers
    assert_response :no_content

    get search_path, headers: headers
    assert_response :ok
    assert_equal [ task_record.id, note_record.id ], response.parsed_body.pluck("id")

    delete project_task_path(@project, task_record)
    assert_response :see_other

    get search_path, params: { search_term: "cluster" }, headers: headers
    assert_response :ok
    assert_empty response.parsed_body

    get search_path, headers: headers
    assert_response :ok
    assert_equal [ note_record.id ], response.parsed_body.pluck("id")

    Search::Record.delete_all
    SearchReindexJob.perform_now
    get search_path, params: { search_term: "kickoff" }, headers: headers
    assert_response :ok
    assert_equal [ post_record.id ], response.parsed_body.pluck("id")

    Search::Record.connection.execute("DROP TRIGGER IF EXISTS search_records_ai")
    assert_not Search::Record.fts5_trigger_installed?
    get search_path, params: { search_term: "kickoff" }, headers: headers
    assert_response :ok
    assert Search::Record.fts5_trigger_installed?
    assert_equal [ post_record.id ], response.parsed_body.pluck("id")
  end

  test "isolates search results, typo vocabulary, and recent selections to joined projects" do
    private_project = @other.projects.create!(name: "Secret", visibility: :private)
    secret_record = private_project.records.create!(user: @other, recordable: Task.new(body: "Zephyrsecret blueprint"))

    public_project = @other.projects.create!(name: "Open", visibility: :public)
    public_record = public_project.records.create!(user: @other, recordable: Task.new(body: "Publicunjoined milestone"))

    sign_in_as @owner

    get search_path, params: { search_term: "zephyrsecret" }
    assert_response :success
    assert_select "#search-empty", text: /No results/

    get search_path, params: { search_term: "zephyrsecrt" }
    assert_response :success
    assert_select "#search-empty", text: /No results/

    get search_path, params: { search_term: "publicunjoined" }
    assert_response :success
    assert_select "#search-empty", text: /No results/

    post search_selection_path, params: { searchable_type: "Record", searchable_id: secret_record.id }
    assert_response :not_found
    post search_selection_path, params: { searchable_type: "Record", searchable_id: public_record.id }
    assert_response :not_found
    assert_equal 0, Search::Selection.count

    membership = public_project.project_memberships.create!(user: @owner, role: :follower)

    get search_path, params: { search_term: "publicunjoined" }
    assert_response :success
    assert_select "#search-results a[href=?]", project_task_path(public_project, public_record)

    post search_selection_path, params: { searchable_type: "Record", searchable_id: public_record.id }
    assert_response :no_content

    get search_path
    assert_response :success
    assert_select "#search-results a[href=?]", project_task_path(public_project, public_record)

    membership.destroy!

    get search_path, params: { search_term: "publicunjoined" }
    assert_response :success
    assert_select "#search-empty", text: /No results/

    get search_path
    assert_response :success
    assert_select "#search-empty", text: "Type to search tasks, notes, and posts."

    get search_path, params: { search_term: "favorites" }
    assert_response :success
    assert_select "#search-jumps a[href=?]", favorites_path

    headers = { "Accept" => "application/json", "Authorization" => "Bearer #{@owner.access_codes.create!.code}" }
    get search_path, params: { search_term: "favorites" }, headers: headers
    assert_response :ok
    assert_empty response.parsed_body
  end
end
