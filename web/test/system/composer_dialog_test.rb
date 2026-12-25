require "test_helper"
require "action_dispatch/system_test_case"

unless defined?(CapybaraChromeStorageReset)
  module CapybaraChromeStorageReset
    def reset!
      super
    rescue Selenium::WebDriver::Error::InvalidArgumentError => error
      raise unless error.message.include?("not a valid URL")
    end
  end
  Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeStorageReset)
end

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

    within(".project-sidebar") { find("button[aria-label='Open']").click }
    within("#tabbar_dialog") { click_link "New task" }

    assert_selector "#composer_dialog[data-open][data-composer-kind='task']"
    assert_equal personal.id.to_s, find("#composer_task_project_id", visible: :all).value
    assert_empty composer_network_requests

    within "#composer_dialog" do
      editor = find(".task-composer .lexxy-editor__content")
      editor.click
      editor.send_keys("Preloaded task")
      find(".deadline-picker > button.picker-trigger").click
    end

    assert_selector "#dialog_area .deadline-picker-dialog[data-open]"
    assert_selector "#composer_dialog[data-has-descendants='true']"
    within "#dialog_area .deadline-picker-dialog" do
      find("input[aria-label='Deadline']").send_keys("2027-02-18", :enter)
    end
    assert_no_selector "#dialog_area .deadline-picker-dialog[data-open]"

    within "#composer_dialog" do
      assert_selector ".deadline-picker > button.picker-trigger", text: "Feb 18, 2027"
      find(".project-picker > button.picker-trigger").click
    end

    assert_selector "#dialog_area .project-picker-dialog[data-open]"
    within "#dialog_area .project-picker-dialog" do
      click_button workspace.name
    end
    assert_no_selector "#dialog_area .project-picker-dialog[data-open]"

    within "#composer_dialog" do
      assert_selector ".project-picker > button.picker-trigger", text: workspace.name
      find("button[aria-label='Create task']").click
    end

    assert_no_selector "#composer_dialog[data-open]"
    assert_selector "#toasts", text: "Task added."
    created_task = workspace.records.tasks.last.task
    assert_equal "Preloaded task", created_task.body.to_plain_text
    assert_equal Date.new(2027, 2, 18), created_task.deadline

    within(".project-sidebar") { find("button[aria-label='Open']").click }
    within("#tabbar_dialog") { click_link "New note" }

    assert_selector "#composer_dialog[data-open][data-composer-kind='note']"
    assert_equal personal.id.to_s, find("#composer_note_project_id", visible: :all).value
    within "#composer_dialog" do
      editor = find(".note-editor .lexxy-editor__content")
      editor.click
      editor.send_keys("Draft to discard")
    end

    page.send_keys :escape
    assert_no_selector "#composer_dialog[data-open]"

    within(".project-sidebar") { find("button[aria-label='Open']").click }
    within("#tabbar_dialog") { click_link "New note" }

    assert_selector "#composer_dialog[data-open][data-composer-kind='note']"
    assert_equal "", find("#composer_dialog .note-editor .lexxy-editor__content").text.strip
    assert_empty composer_network_requests

    page.send_keys :escape
    assert_no_selector "#composer_dialog[data-open]"

    visit project_notes_path(workspace)
    page.execute_script("performance.clearResourceTimings()")
    page.execute_script("document.querySelector('.collection-actions [data-composer-open=\"note\"]').click()")

    assert_selector "#composer_dialog[data-open][data-composer-kind='note']"
    assert_equal workspace.id.to_s, find("#composer_note_project_id", visible: :all).value
    assert_empty composer_network_requests

    within "#composer_dialog" do
      editor = find(".note-editor .lexxy-editor__content")
      editor.click
      editor.send_keys("Project note", :enter, "Details")
      find("button[aria-label='Create note']").click
    end

    assert_no_selector "#composer_dialog[data-open]"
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
