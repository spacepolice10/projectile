require "test_helper"

class MessageWorkflowsTest < ActionDispatch::IntegrationTest
  test "project members discuss records according to membership and authorship" do
    owner = users(:one)
    member = users(:two)
    project = owner.projects.create!(name: "Workspace", visibility: :public)
    record = project.records.create!(user: owner, recordable: Task.new(body: "Task"))
    discussion_path = project_record_messages_path(project, record)

    sign_in_as owner
    get project_task_path(project, record)
    assert_select "nav[data-tabs] a[href=?]", project_task_path(project, record, tab: "discussion"), text: "Discussion"
    post discussion_path, params: { message: { body: "<p>Owner message</p>" } }
    owner_message = record.messages.sole
    assert_equal owner, owner_message.user
    assert_redirected_to discussion_path

    sign_in_as member
    get discussion_path
    assert_response :forbidden
    post discussion_path, params: { message: { body: "Forbidden" } }
    assert_response :forbidden
    post project_following_path(project)
    membership = project.project_memberships.find_by!(user: member)

    get discussion_path
    assert_response :success
    assert_select ".task-rail"
    assert_select "p", text: "Owner message"
    assert_select "a[href=?]", project_task_path(project, record)
    post discussion_path, params: { message: { body: "" } }
    assert_response :unprocessable_entity
    assert_equal 1, record.messages.count

    post discussion_path, params: { message: { body: "Member reply" } }
    reply = record.messages.find_by!(user: member)
    assert_redirected_to discussion_path
    get edit_project_record_message_path(project, record, reply)
    assert_response :success
    patch project_record_message_path(project, record, reply), params: { message: { body: "Edited reply" } }
    assert_redirected_to discussion_path
    assert_equal "Edited reply", reply.reload.body.to_plain_text

    patch project_record_message_path(project, record, owner_message), params: { message: { body: "Forbidden" } }
    assert_response :forbidden
    delete project_record_message_path(project, record, owner_message)
    assert_response :forbidden

    sign_in_as owner
    patch project_membership_path(project, membership), params: { role: "viewer" }
    patch project_record_message_path(project, record, reply), params: { message: { body: "Forbidden" } }
    assert_response :forbidden

    sign_in_as member
    get discussion_path
    assert_response :success
    assert_select "form[action=?]", discussion_path, count: 0
    post discussion_path, params: { message: { body: "Forbidden" } }
    assert_response :forbidden
    patch project_record_message_path(project, record, reply), params: { message: { body: "Forbidden" } }
    assert_response :forbidden
    delete project_record_message_path(project, record, reply)
    assert_response :forbidden
    assert_equal "Edited reply", reply.reload.body.to_plain_text
    delete project_following_path(project)
    get discussion_path
    assert_response :forbidden

    sign_in_as owner
    delete project_record_message_path(project, record, reply)
    assert_redirected_to discussion_path
    assert_not Message.exists?(reply.id)
    delete project_task_path(project, record)
    assert_redirected_to inbox_project_tasks_path(project)
    assert_not Message.exists?(owner_message.id)
  end

  test "note discussions isolate messages by record and project" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    other = owner.projects.create!(name: "Other workspace")
    note = project.records.create!(user: owner, recordable: Note.new(body: "<p>Plan</p>"))
    task = project.records.create!(user: owner, recordable: Task.new(body: "Task"))
    message = note.messages.create!(user: owner, body: "<p>Note discussion</p>")

    sign_in_as owner
    get project_note_path(project, note)
    assert_select "a[href=?]", project_record_messages_path(project, note), text: "Discussion"
    get project_record_messages_path(project, note)
    assert_response :success
    assert_select ".note-card-title", text: "Plan"
    assert_select "p", text: "Note discussion"
    get project_record_messages_path(other, note)
    assert_response :not_found
    post project_record_messages_path(other, note), params: { message: { body: "Wrong project" } }
    assert_response :not_found
    patch project_record_message_path(project, task, message), params: { message: { body: "Wrong record" } }
    assert_response :not_found
    delete project_record_message_path(project, task, message)
    assert_response :not_found
    assert_equal "Note discussion", message.reload.body.to_plain_text

    delete project_record_message_path(project, note, message)
    assert_redirected_to project_record_messages_path(project, note)
    assert_not Message.exists?(message.id)
  end

  test "a message appends over turbo stream and broadcasts to the discussion" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    record = project.records.create!(user: owner, recordable: Post.new(body: "<p>Update</p>"))
    sign_in_as owner
    get project_record_messages_path(project, record)
    assert_response :success
    assert_select ".post-card .post-body", text: "Update"

    assert_turbo_stream_broadcasts record do
      post project_record_messages_path(project, record),
        params: { message: { body: "<p>Live reply</p>" } },
        as: :turbo_stream
    end

    message = record.messages.sole
    assert_response :success
    assert_equal Mime[:turbo_stream].to_s, response.media_type
    assert_select "turbo-stream[action='append'][target='messages']" do
      assert_select "li##{dom_id(message)} .message-body", text: "Live reply"
    end
    assert_select "turbo-stream[action='remove'][target='messages-empty']"
  end
end
