require "test_helper"
require "action_dispatch/system_test_case"

class ComposerDialogTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  test "preloaded composer templates open without network roundtrips and reset on reopen" do
    user = users(:one)
    personal = user.ensure_personal_project!
    workspace = Project.create!(name: "Workspace", user: user)

    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "reduce" } ])
    sign_in_in_browser(user)

    visit project_path(workspace)
    page.execute_script("performance.clearResourceTimings()")

    within ".project-sidebar" do
      find("button[aria-label='Open']").click
      click_link "New task"
    end

    assert_selector "#composer_dialog[open][data-composer-kind='task']"
    assert_equal personal.id.to_s, find("#composer_task_project_id").value
    assert_empty composer_network_requests

    within "#composer_dialog" do
      editor = find(".task-composer .lexxy-editor__content")
      editor.click
      editor.send_keys("Preloaded task")
      click_button "Create task"
    end

    assert_no_selector "#composer_dialog[open]"
    assert_selector "#toasts", text: "Task added."
    assert_equal "Preloaded task", personal.records.tasks.last.task.body.to_plain_text

    within ".project-sidebar" do
      find("button[aria-label='Open']").click
      click_link "New note"
    end

    assert_selector "#composer_dialog[open][data-composer-kind='note']"
    assert_equal personal.id.to_s, find("#composer_note_project_id").value
    within "#composer_dialog" do
      editor = find(".note-editor .lexxy-editor__content")
      editor.click
      editor.send_keys("Draft to discard")
    end

    page.send_keys :escape
    assert_no_selector "#composer_dialog[open]"

    within ".project-sidebar" do
      find("button[aria-label='Open']").click
      click_link "New note"
    end

    assert_selector "#composer_dialog[open][data-composer-kind='note']"
    assert_equal "", find("#composer_dialog .note-editor .lexxy-editor__content").text.strip
    assert_empty composer_network_requests

    page.send_keys :escape
    assert_no_selector "#composer_dialog[open]"

    visit project_notes_path(workspace)
    page.execute_script("performance.clearResourceTimings()")
    page.execute_script("document.querySelector('.collection-actions [data-composer-open=\"note\"]').click()")

    assert_selector "#composer_dialog[open][data-composer-kind='note']"
    assert_equal workspace.id.to_s, find("#composer_note_project_id").value
    assert_empty composer_network_requests

    within "#composer_dialog" do
      editor = find(".note-editor .lexxy-editor__content")
      editor.click
      editor.send_keys("Project note", :enter, "Details")
      click_button "Create note"
    end

    assert_no_selector "#composer_dialog[open]"
    assert_selector "#toasts", text: "Note created."
    assert_equal 1, workspace.records.notes.count
  end

  private
    def sign_in_in_browser(user)
      visit new_authentication_path
      cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
      cookie_jar.signed[:session_id] = user.sessions.create!.id
      page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])
    end

    def composer_network_requests
      page.evaluate_script(<<~JS)
        performance.getEntriesByType("resource")
          .map(entry => entry.name)
          .filter(name => new URL(name).pathname.startsWith("/composer/"))
      JS
    end
end
