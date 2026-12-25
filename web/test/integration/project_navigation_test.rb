require "test_helper"

class ProjectNavigationTest < ActionDispatch::IntegrationTest
  test "navigation follows project work and respects membership when switching projects" do
    owner = users(:one)
    visitor = users(:two)
    project = owner.projects.create!(name: "Shared workspace", visibility: :public)
    private_project = owner.projects.create!(name: "Private workspace")
    task = project.records.create!(user: owner, recordable: Task.new(body: "Plan launch"))
    note = project.records.create!(user: owner, recordable: Note.new(body: "<p>Launch notes</p>"))

    sign_in_as owner
    get root_path
    assert_response :success
    assert_select ".project-layout[data-mobile-view='navigation']"
    assert_select ".project-sidebar > header.project-sidebar-heading" do
      assert_select "a[href=?]", edit_profile_path, count: 0
      assert_select "a[href=?]", projects_path, count: 0
      assert_select "a[href=?][aria-label='Search']", search_path, count: 1
    end
    assert_select ".project-sidebar > nav.tabbar", count: 1 do
      assert_select "a[href=?]", search_path, count: 0
    end
    assert_select "body > nav.tabbar", count: 0
    assert_select "nav[aria-label='Your projects'] a[href=?]", edit_profile_path, count: 0
    assert_select "nav[aria-label='Your projects'] a[href=?][aria-label=?]", project_path(project), project.name do
      assert_select ".project-sidebar-initials[aria-hidden='true']", text: "SH"
      assert_select "img", count: 0
    end
    assert_select "nav[aria-label='Your projects'] a[href=?] .project-sidebar-initials", project_path(private_project), text: "PR"
    get new_project_path
    assert_response :success
    assert_select ".project-layout[data-mobile-view='content']"
    assert_select ".project-sidebar > nav.tabbar[data-mobile-hidden]", count: 1
    assert_select "nav[aria-label='Your projects'] a[href=?]", project_path(private_project)

    [
      [ project_path(project), project_dashboard_path(project) ],
      [ project_dashboard_path(project), project_dashboard_path(project) ],
      [ project_tasks_path(project), project_tasks_path(project) ],
      [ project_notes_path(project), project_notes_path(project) ],
      [ project_task_path(project, task), project_tasks_path(project) ],
      [ edit_project_task_path(project, task), project_tasks_path(project) ],
      [ project_record_messages_path(project, task), project_tasks_path(project) ],
      [ project_note_path(project, note), project_notes_path(project) ],
      [ project_record_messages_path(project, note), project_notes_path(project) ]
    ].each do |path, selected_path|
      get path
      assert_response :success
      assert_select ".project-layout[data-mobile-view=?]", path == project_path(project) ? "navigation" : "content"
      assert_select "nav[aria-label='Project'] a[aria-current='page'][href=?]", selected_path
      assert_select "nav[aria-label='Your projects'] a[href=?]", project_path(private_project)
      assert_select ".project-navigation-actions a[href=?]", edit_project_path(project)
      assert_select ".project-navigation-actions a[href=?]", project_people_path(project), text: "People"
      assert_select ".project-navigation-actions a[href=?]", edit_profile_path, count: 0
      assert_select ".project-navigation-actions a[href=?]", new_project_invitation_path(project), count: 0
      assert_select "nav[aria-label='Project'] a[href=?]", project_people_path(project), count: 0
      assert_select ".project-sidebar > nav.tabbar", count: 1 do
        assert_select "a[href=?][aria-label='Favorites']", favorites_path, count: 1
        assert_select "a[href=?][aria-label='Activity']", activities_path, count: 1
        assert_select "button[data-dialog='true'][aria-controls='tabbar_dialog']", count: (path == project_path(project) ? 1 : 0)
      end
      if path == project_path(project)
        assert_select ".project-sidebar > nav.tabbar[data-mobile-hidden]", count: 0
        assert_select ".project-sidebar > template#tabbar_dialog_template", count: 1 do
          assert_select "a[href=?]", new_project_path, text: "New project"
          assert_select "a[href=?]", composer_task_path, text: "New task"
          assert_select "a[href=?]", composer_note_path, text: "New note"
        end
      else
        assert_select ".project-sidebar > nav.tabbar[data-mobile-hidden]", count: 1
        assert_select "template#tabbar_dialog_template", count: 0
      end
      if path == project_tasks_path(project)
        assert_select ".project-content nav.collection-actions", count: 1 do
          assert_select "a[href=?][data-intent='accent']", composer_task_path(project_id: project.id), text: "Task"
        end
        assert_select ".project-content turbo-frame#task_list_sidebar #task_list_inbox"
        assert_select ".project-content turbo-frame#task_list_sidebar #task_list_favorites"
        assert_select ".project-content turbo-frame#task_list_sidebar #task_list_completed"
        assert_select ".project-content turbo-frame#task_list_sidebar #task_list_all"
        assert_select ".project-content header.page-header.page-header--mobile-only", count: 1
      elsif path == project_notes_path(project)
        assert_select ".project-content nav.collection-actions", count: 1 do
          assert_select "a[href=?][data-intent='accent']", composer_note_path(project_id: project.id), text: "Note"
        end
        assert_select ".project-content form.note-composer[action=?]", notes_path
        assert_select ".project-content header.page-header.page-header--mobile-only", count: 1
        assert_select ".project-content header.page-header a[href=?]", new_project_note_path(project), count: 0
      end
      assert_select "body > nav.tabbar, .project-content nav.tabbar", count: 0
    end

    [
      edit_project_path(project)
    ].each do |path|
      get path
      assert_response :success
      assert_select ".project-sidebar > nav.tabbar[data-mobile-hidden]", count: 1
    end

    get edit_profile_path
    assert_response :success
    assert_select "nav.tabbar", count: 0

    [ project_people_path(project), project_invitations_path(project), new_project_invitation_path(project) ].each do |path|
      get path
      assert_response :success
      assert_select ".project-navigation-actions a[href=?][aria-current='page']", project_people_path(project), text: "People"
    end

    personal_project = owner.ensure_personal_project!
    get project_path(personal_project)
    assert_response :success
    assert_select ".project-navigation-actions a[href=?]", edit_project_path(personal_project), text: "Settings"
    assert_select ".project-navigation-actions a[href=?]", edit_profile_path, text: "Profile"
    assert_select ".project-navigation-actions a[href=?]", project_people_path(personal_project), count: 0

    get project_notes_path(project)
    assert_select ".project-content a[href=?]", project_path(project)
    get project_path(project)
    assert_select ".project-layout[data-mobile-view='navigation']"

    get project_path(private_project)
    assert_select "nav[aria-label='Your projects'] a[aria-current='true'][href=?]", project_path(private_project)
    assert_select ".project-navigation > header .project-sidebar-initials", text: "PR"

    sign_in_as visitor
    get root_path
    assert_select "nav[aria-label='Your projects'] a[href=?] .project-sidebar-initials", project_path(project), text: "SH"
    assert_select "nav[aria-label='Your projects'] a[href=?]", project_path(private_project), count: 0
    get project_path(project)
    assert_select "nav[aria-label='Your projects'] a[href=?]", project_path(private_project), count: 0
    assert_select "nav[aria-label='Project'] a", count: 1
    assert_select ".project-sidebar a[href=?]", edit_project_path(project), count: 0

    post project_following_path(project)
    follow_redirect!
    assert_select "nav[aria-label='Project'] a[href=?]", project_tasks_path(project)
    get project_tasks_path(project)
    assert_response :success
    assert_select "nav[aria-label='Project'] a[aria-current='page'][href=?]", project_tasks_path(project)

    delete project_following_path(project)
    follow_redirect!
    assert_select "nav[aria-label='Your projects'] a[href=?] .project-sidebar-initials", project_path(project), text: "SH"
    assert_select "nav[aria-label='Project'] a[href=?]", project_tasks_path(project), count: 0
    get project_tasks_path(project)
    assert_response :forbidden
    get project_people_path(project)
    assert_response :forbidden
  end
end
