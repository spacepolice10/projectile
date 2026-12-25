require "test_helper"

class NoteWorkflowsTest < ActionDispatch::IntegrationTest
  test "members collaborate on notes according to their project role" do
    owner = users(:one)
    member = users(:two)
    project = owner.projects.create!(name: "Workspace", visibility: :public)

    sign_in_as owner
    get project_path(project)
    assert_select "a[href=?]", project_notes_path(project), text: "Notes"
    get new_project_note_path(project)
    assert_response :success
    post project_notes_path(project), params: { note: { body: "<p>Plan</p><p>Initial plan details</p><p>Next steps</p>" } }
    record = project.records.notes.sole
    assert_equal owner, record.user
    assert_redirected_to project_note_path(project, record)
    follow_redirect!
    assert_select "header.page-header h1", text: "Plan"
    assert_select "form#note-form[data-controller='auto-save'][action=?]", project_note_path(project, record) do
      assert_select "lexxy-editor.note-editor"
    end
    assert_select "footer.record-detail-footer"
    assert_select "a[href=?]", edit_project_note_path(project, record), count: 0

    sign_in_as member
    get project_notes_path(project)
    assert_response :forbidden
    get project_note_path(project, record)
    assert_response :forbidden
    post project_following_path(project)
    assert_redirected_to project_path(project)
    membership = project.project_memberships.find_by!(user: member)

    get project_notes_path(project)
    assert_select "a.note-card[href=?][data-dialog='true'][data-dialog-position='bottom']", project_note_path(project, record) do
      assert_select ".note-card-title", text: "Plan"
      assert_select ".note-card-excerpt", text: "Initial plan details Next steps"
    end
    assert_select "a[href=?]", new_project_note_path(project), count: 0
    get project_note_path(project, record)
    assert_response :success
    assert_select "form#note-form", count: 0
    assert_select ".note-detail-body p", text: "Initial plan details"
    get new_project_note_path(project)
    assert_response :forbidden
    get edit_project_note_path(project, record)
    assert_response :forbidden
    post project_notes_path(project), params: { note: { body: "<p>Forbidden</p>" } }
    assert_response :forbidden
    patch project_note_path(project, record), params: { note: { body: "<p>Forbidden</p>" } }
    assert_response :forbidden
    delete project_note_path(project, record)
    assert_response :forbidden
    assert_equal "Plan", record.note.reload.name

    sign_in_as owner
    patch project_membership_path(project, membership), params: { role: "contributor" }
    assert_redirected_to project_people_path(project)

    sign_in_as member
    get edit_project_note_path(project, record)
    assert_response :success
    patch project_note_path(project, record), params: { note: { body: "<p>Shared plan</p><p>Updated plan</p>" } }
    assert_redirected_to project_note_path(project, record)
    assert_equal "Shared plan", record.note.reload.name
    assert_equal "Updated plan", record.note.excerpt
    delete project_note_path(project, record)
    assert_response :forbidden

    post project_notes_path(project), params: { note: { body: "<p>My note</p>" } }
    own_record = project.records.notes.find_by!(user: member)
    assert_redirected_to project_note_path(project, own_record)
    delete project_note_path(project, own_record)
    assert_redirected_to project_notes_path(project)
    assert_not Record.exists?(own_record.id)

    sign_in_as owner
    patch project_membership_path(project, membership), params: { role: "viewer" }
    sign_in_as member
    patch project_note_path(project, record), params: { note: { body: "<p>Forbidden</p>" } }
    assert_response :forbidden
    delete project_following_path(project)
    get project_note_path(project, record)
    assert_response :forbidden

    sign_in_as owner
    note_id = record.note.id
    delete project_note_path(project, record)
    assert_redirected_to project_notes_path(project)
    assert_not Record.exists?(record.id)
    assert_not Note.exists?(note_id)
  end

  test "note routes never expose tasks or notes from another project" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    other = owner.projects.create!(name: "Another workspace")
    note = project.records.create!(user: owner, recordable: Note.new(body: "<p>Private note</p>"))
    task = project.records.create!(user: owner, recordable: Task.new(body: "Task"))

    sign_in_as owner
    get project_note_path(project, task)
    assert_response :not_found
    get project_task_path(project, note)
    assert_response :not_found
    get project_note_path(other, note)
    assert_response :not_found
    patch project_note_path(other, note), params: { note: { body: "<p>Wrong project</p>" } }
    assert_response :not_found
    delete project_note_path(other, note)
    assert_response :not_found
    assert_equal "Private note", note.note.reload.name
  end

  test "moving tasks and notes between projects enforces permissions and updates project links" do
    owner = users(:one)
    other_user = users(:two)
    source = owner.projects.create!(name: "Source")
    destination = owner.projects.create!(name: "Destination")
    outsider_project = other_user.projects.create!(name: "Outsider", visibility: :public)
    outsider_project.project_memberships.create!(user: owner, role: :follower)
    list = source.lists.create!(name: "Launch")

    task_record = source.records.create!(user: owner, list: list, recordable: Task.new(body: "Move me"))
    task_record.record_activity(:created, creator: owner)
    note_record = source.records.create!(user: owner, recordable: Note.new(body: "<p>Move note</p>"))
    note_record.record_activity(:created, creator: owner)

    sign_in_as owner
    patch project_task_path(source, task_record), params: { project_id: outsider_project.id }
    assert_response :unprocessable_entity
    assert_equal source.id, task_record.reload.project_id

    patch project_task_path(source, task_record), params: { project_id: destination.id }
    assert_redirected_to project_task_path(destination, task_record)
    assert_equal destination.id, task_record.reload.project_id
    assert_nil task_record.list_id
    assert task_record.activities.all? { |activity| activity.project_id == destination.id }

    follow_redirect!
    assert_select ".project-picker > button.picker-trigger", text: /Destination/

    patch project_note_path(source, note_record), params: { project_id: destination.id }
    assert_redirected_to project_note_path(destination, note_record)
    assert_equal destination.id, note_record.reload.project_id
    assert note_record.activities.all? { |activity| activity.project_id == destination.id }

    follow_redirect!
    assert_select ".project-picker > button.picker-trigger", text: /Destination/
  end
end
