require "test_helper"

class MessageWorkflowsTest < ActionDispatch::IntegrationTest
  test "project members discuss records according to membership and authorship" do
    owner = users(:one)
    member = users(:two)
    project = owner.projects.create!(name: "Workspace", visibility: :public)
    record = project.records.create!(user: owner, recordable: Task.new(body: "Task"))
    discussion_path = project_record_messages_path(project, record)

    sign_in_as owner
    get project_tasks_path(project)
    assert_select "a.record-discussion[href=?][data-dialog='true'][data-dialog-position='side'][data-dialog-mobile-position='center'][aria-label='Discussion']", discussion_path
    get project_task_path(project, record)
    assert_select "nav[data-tabs]", count: 0
    assert_select "a[href=?]", discussion_path, count: 0
    get discussion_path, headers: { "Turbo-Frame" => "dialog_frame" }
    assert_response :success
    assert_select "turbo-frame#dialog_frame article.discussion-detail" do
      assert_select ".discussion-detail-header a", count: 0
      assert_select ".discussion-detail-header h2.utility-line-clamped", text: "Task"
      assert_select ".task-rail", count: 0
    end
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
    assert_select "header.page-header h1", text: "Task"
    assert_select ".task-rail", count: 0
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
    get project_notes_path(project)
    assert_select "a.record-discussion[href=?][data-dialog='true'][data-dialog-position='side'][data-dialog-mobile-position='center'][aria-label='Discussion, 1']", project_record_messages_path(project, note) do
      assert_select ".record-discussion-count", text: "1"
    end
    get project_note_path(project, note)
    assert_select "a[href=?]", project_record_messages_path(project, note), count: 0
    get project_record_messages_path(project, note)
    assert_response :success
    assert_select "header.page-header h1", text: "Plan"
    assert_select ".note-card-title", count: 0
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
    assert_select ".post-card", count: 0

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

  test "discussion pages paginate messages with before and after cursors in html and json" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    record = project.records.create!(user: owner, recordable: Post.new(body: "<p>Update</p>"))
    discussion_path = project_record_messages_path(project, record)

    base_time = Time.current.change(usec: 0) - 2.hours
    messages = 45.times.map do |index|
      record.messages.create!(
        user: owner,
        body: "<p>Message #{index + 1}</p>",
        created_at: base_time + index.seconds
      )
    end

    sign_in_as owner
    get discussion_path
    assert_response :success
    assert_select "[data-controller='messages'][data-messages-page-url-value=?]", discussion_path
    assert_select ".post-card", count: 0
    assert_select "ul#messages > li.message-item", count: Message::Pagination::PAGE_SIZE
    assert_select "li##{dom_id(messages[4])}", count: 0
    assert_select "li##{dom_id(messages[5])}[data-message-id='#{messages[5].id}']"
    assert_select "li##{dom_id(messages.last)}[data-message-id='#{messages.last.id}']"

    get discussion_path, params: { before: messages[5].id }
    assert_response :success
    assert_select "main", count: 0
    assert_select "li.message-item", count: 5
    assert_select "li##{dom_id(messages[0])}"
    assert_select "li##{dom_id(messages[4])}"

    get discussion_path, params: { before: messages[0].id }
    assert_response :no_content

    get discussion_path, params: { after: messages[4].id }
    assert_response :success
    assert_select "main", count: 0
    assert_select "li.message-item", count: Message::Pagination::PAGE_SIZE
    assert_select "li##{dom_id(messages[5])}"
    assert_select "li##{dom_id(messages.last)}"

    get discussion_path, params: { after: messages.last.id }
    assert_response :no_content

    get discussion_path, params: { fragment: "1" }
    assert_response :success
    assert_select "main", count: 0
    assert_select "li.message-item", count: Message::Pagination::PAGE_SIZE

    get discussion_path, headers: { "Accept" => "application/json" }
    assert_response :success
    last_page_ids = response.parsed_body.map { |item| item["id"] }
    assert_equal messages.last(Message::Pagination::PAGE_SIZE).map(&:id), last_page_ids

    get discussion_path, params: { before: messages[5].id }, headers: { "Accept" => "application/json" }
    assert_response :success
    older_ids = response.parsed_body.map { |item| item["id"] }
    assert_equal messages.first(5).map(&:id), older_ids
  end
end
