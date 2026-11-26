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
    post project_notes_path(project), params: { note: { title: "Plan", body: "<p>Initial plan</p>" } }
    record = project.records.notes.sole
    assert_equal owner, record.user
    assert_redirected_to project_note_path(project, record)
    follow_redirect!
    assert_select "h1", text: "Plan"
    assert_select "p", text: "Initial plan"

    sign_in_as member
    get project_notes_path(project)
    assert_response :not_found
    get project_note_path(project, record)
    assert_response :not_found
    post project_following_path(project)
    assert_redirected_to project_path(project)
    membership = project.project_memberships.find_by!(user: member)

    get project_notes_path(project)
    assert_select "a[href=?]", project_note_path(project, record), text: "Plan"
    assert_select "a[href=?]", new_project_note_path(project), count: 0
    get project_note_path(project, record)
    assert_response :success
    get new_project_note_path(project)
    assert_response :not_found
    get edit_project_note_path(project, record)
    assert_response :not_found
    post project_notes_path(project), params: { note: { title: "Forbidden" } }
    assert_response :not_found
    patch project_note_path(project, record), params: { note: { title: "Forbidden" } }
    assert_response :not_found
    delete project_note_path(project, record)
    assert_response :not_found
    assert_equal "Plan", record.note.reload.title

    sign_in_as owner
    patch project_membership_path(project, membership), params: { role: "contributor" }
    assert_redirected_to project_path(project)

    sign_in_as member
    get edit_project_note_path(project, record)
    assert_response :success
    patch project_note_path(project, record), params: { note: { title: "Shared plan", body: "Updated plan" } }
    assert_redirected_to project_note_path(project, record)
    assert_equal "Shared plan", record.note.reload.title
    assert_equal "Updated plan", record.note.body.to_plain_text
    delete project_note_path(project, record)
    assert_response :not_found

    post project_notes_path(project), params: { note: { title: "My note" } }
    own_record = project.records.notes.find_by!(user: member)
    assert_redirected_to project_note_path(project, own_record)
    delete project_note_path(project, own_record)
    assert_redirected_to project_notes_path(project)
    assert_not Record.exists?(own_record.id)

    sign_in_as owner
    patch project_membership_path(project, membership), params: { role: "viewer" }
    sign_in_as member
    patch project_note_path(project, record), params: { note: { title: "Forbidden" } }
    assert_response :not_found
    delete project_following_path(project)
    get project_note_path(project, record)
    assert_response :not_found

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
    note = project.records.create!(user: owner, recordable: Note.new(title: "Private note"))
    task = project.records.create!(user: owner, recordable: Task.new(body: "Task"))

    sign_in_as owner
    get project_note_path(project, task)
    assert_response :not_found
    get project_task_path(project, note)
    assert_response :not_found
    get project_note_path(other, note)
    assert_response :not_found
    patch project_note_path(other, note), params: { note: { title: "Wrong project" } }
    assert_response :not_found
    delete project_note_path(other, note)
    assert_response :not_found
    assert_equal "Private note", note.note.reload.title
  end
end
