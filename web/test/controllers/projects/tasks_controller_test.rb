require "test_helper"

class Projects::TasksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @project = Project.create!(name: "Projectile", user: @user, visibility: :public)
    sign_in_as @user
  end

  test "creates reads updates completes reopens and deletes a task" do
    get project_path(@project)
    assert_response :success
    assert_select "a[href=?]", project_tasks_path(@project), text: "Tasks"

    get project_tasks_path(@project)
    assert_response :success
    assert_select "form.task-composer[action=?]", tasks_path
    assert_select "##{dom_id(@project, :tasks_empty)}", text: "No tasks yet."

    get new_project_task_path(@project)
    assert_response :success

    assert_difference [ "Record.count", "Task.count" ], 1 do
      post project_tasks_path(@project), params: { task: { body: "<p>First task</p>", completed: "0" } }
    end

    record = @project.records.tasks.sole
    assert_equal @user, record.user
    assert_redirected_to project_task_path(@project, record)
    assert_not record.task.completed?

    follow_redirect!
    assert_response :success
    assert_select "p", text: "First task"

    get project_tasks_path(@project)
    assert_response :success
    assert_select "a.task-link[href=?][data-turbo-frame='_top']", project_task_path(@project, record), text: "First task"
    assert_select "a.task-edit[href=?]", edit_project_task_path(@project, record)
    assert_select "a.task-edit[data-turbo-frame='_top']", count: 0

    get edit_project_task_path(@project, record)
    assert_response :success

    patch project_task_path(@project, record), params: { task: { body: "<p>Updated task</p>" } }
    assert_redirected_to project_task_path(@project, record)
    assert_equal "Updated task", record.task.reload.body.to_plain_text

    patch project_task_path(@project, record), params: { task: { completed: "1" } }
    assert_redirected_to project_task_path(@project, record)
    assert record.task.reload.completed?

    patch project_task_path(@project, record), params: { task: { completed: "0" } }
    assert_redirected_to project_task_path(@project, record)
    assert_not record.task.reload.completed?
    assert_equal "Updated task", record.task.body.to_plain_text

    assert_difference [ "Record.count", "Task.count" ], -1 do
      delete project_task_path(@project, record)
    end
    assert_redirected_to project_tasks_path(@project)
  end

  test "nonmembers cannot access tasks even in a public project" do
    record = create_task
    sign_out
    sign_in_as users(:two)

    get project_tasks_path(@project)
    assert_response :forbidden

    get project_task_path(@project, record)
    assert_response :forbidden
  end

  test "tasks remain read-only after a follower becomes a viewer" do
    record = create_task
    membership = @project.project_memberships.create!(user: users(:two), role: :follower)
    sign_out
    sign_in_as users(:two)

    get project_tasks_path(@project)
    assert_response :success
    assert_select "form.task-composer", count: 0
    assert_select "a.task-link[href=?][data-turbo-frame='_top']", project_task_path(@project, record), text: "First task"
    assert_select "a.task-edit", count: 0

    get project_task_path(@project, record)
    assert_response :success

    get new_project_task_path(@project)
    assert_response :forbidden

    get edit_project_task_path(@project, record)
    assert_response :forbidden

    assert_no_difference [ "Record.count", "Task.count" ] do
      post project_tasks_path(@project), params: { task: { body: "Forbidden" } }
      assert_response :forbidden
    end

    patch project_task_path(@project, record), params: { task: { completed: "1" } }
    assert_response :forbidden
    assert_not record.task.reload.completed?

    assert_no_difference [ "Record.count", "Task.count" ] do
      delete project_task_path(@project, record)
      assert_response :forbidden
    end

    sign_in_as @user
    patch project_membership_path(@project, membership), params: { role: "viewer" }
    assert_redirected_to project_people_path(@project)

    sign_in_as users(:two)
    get project_task_path(@project, record)
    assert_response :success
    patch project_task_path(@project, record), params: { task: { completed: "1" } }
    assert_response :forbidden
    assert_not record.task.reload.completed?
  end

  test "contributors can collaborate but only delete their own tasks" do
    shared_record = create_task
    @project.project_memberships.create!(user: users(:two), role: :contributor)
    sign_out
    sign_in_as users(:two)

    post project_tasks_path(@project), params: { task: { body: "Contributor task" } }
    record = @project.records.tasks.find_by!(user: users(:two))
    assert_redirected_to project_task_path(@project, record)
    assert_equal users(:two), record.user

    patch project_task_path(@project, shared_record), params: { task: { completed: "1" } }
    assert_redirected_to project_task_path(@project, shared_record)
    assert shared_record.task.reload.completed?

    get project_task_path(@project, shared_record)
    assert_select "button", text: "Delete task", count: 0
    delete project_task_path(@project, shared_record)
    assert_response :forbidden
    assert Record.exists?(shared_record.id)

    delete project_task_path(@project, record)
    assert_redirected_to project_tasks_path(@project)
    assert_not Record.exists?(record.id)

    post project_tasks_path(@project), params: { task: { body: "Another contributor task" } }
    record = @project.records.tasks.find_by!(user: users(:two))
    sign_in_as @user
    delete project_task_path(@project, record)
    assert_redirected_to project_tasks_path(@project)
    assert_not Record.exists?(record.id)
    assert Record.exists?(shared_record.id)
  end

  test "a task cannot be accessed through another project" do
    record = create_task
    other_project = Project.create!(name: "Other project", user: @user)

    get project_task_path(other_project, record)
    assert_response :not_found

    patch project_task_path(other_project, record), params: { task: { completed: "1" } }
    assert_response :not_found
    assert_not record.task.reload.completed?
  end

  test "creates a task via turbo stream and ignores blank bodies" do
    assert_no_difference [ "Record.count", "Task.count" ] do
      post project_tasks_path(@project),
           params: { task: { body: "<p>   </p>" } },
           as: :turbo_stream
      assert_response :unprocessable_entity
    end

    assert_difference [ "Record.count", "Task.count" ], 1 do
      post tasks_path,
           params: { project_id: @project.id, task: { body: "<p>Buy milk</p>" } },
           as: :turbo_stream
    end

    record = @project.records.tasks.sole
    assert_response :success
    assert_equal Mime[:turbo_stream].to_s, response.media_type
    assert_select "turbo-stream[action='prepend'][target='#{dom_id(@project, :tasks)}']" do
      assert_select "li##{dom_id(record)}[data-list-item]" do
        assert_select "turbo-frame##{dom_id(record, :rail)}" do
          assert_select "form.task-checkbox-form[action=?] button.task-checkbox:not([disabled])", project_task_path(@project, record)
          assert_select "turbo-frame##{dom_id(record, :favorite)} button.task-favorite[aria-pressed='false']"
          assert_select "a.task-link[href=?][data-turbo-frame='_top']", project_task_path(@project, record), text: "Buy milk"
          assert_select "a.task-edit[href=?]", edit_project_task_path(@project, record)
          assert_select "a.task-edit[data-turbo-frame='_top']", count: 0
        end
      end
    end
    assert_select "turbo-stream[action='remove'][target='#{dom_id(@project, :tasks_empty)}']"

    get edit_project_task_path(@project, record),
        headers: { "Turbo-Frame" => dom_id(record, :rail) }
    assert_response :success
    assert_select "turbo-frame##{dom_id(record, :rail)} form.task-inline-edit input[type='submit'][value='Save']"

    patch project_task_path(@project, record),
          params: { task: { completed: "1" } },
          headers: { "Turbo-Frame" => dom_id(record, :rail) },
          as: :turbo_stream
    assert_response :success
    assert_equal Mime[:turbo_stream].to_s, response.media_type
    assert record.task.reload.completed?
    assert_select "turbo-stream[action='replace'][target=?]", dom_id(record, :rail) do
      assert_select "turbo-frame##{dom_id(record, :rail)} .task-rail--completed button.task-checkbox--completed"
    end
  end

  private
    def create_task
      @project.records.create!(user: @user, recordable: Task.new(body: "First task"))
    end
end
