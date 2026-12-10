require "test_helper"
require "action_dispatch/system_test_case"

module CapybaraChromeStorageReset
  def reset!
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError => error
    raise unless error.message.include?("not a valid URL")
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeStorageReset)

class TasksTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  test "deleting a task list warns before removing its tasks" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    visit project_tasks_path(project)
    click_link "New list"
    fill_in "Name", with: "Launch"
    click_button "Create list"
    assert_selector "h1", text: "Launch"

    editor = find("form.task-composer .lexxy-editor__content")
    editor.click
    editor.send_keys("Ship release", :enter)
    assert_selector "ul[id^='tasks_list_'] .task-link", text: "Ship release"
    click_link "Edit list"

    warning = /Permanently delete this list and all of its tasks/
    dismiss_confirm(warning) { click_button "Delete list and tasks" }
    find("a[aria-label='Back to list']").click
    assert_selector "ul[id^='tasks_list_'] .task-link", text: "Ship release"

    click_link "Edit list"
    accept_confirm(warning) { click_button "Delete list and tasks" }
    assert_current_path project_tasks_path(project)
    assert_no_link "Launch"
    assert_no_selector ".task-link", text: "Ship release"
  end

  test "adding tasks with enter updates the list via turbo without reloading" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")

    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    visit project_tasks_path(project)
    assert_selector "#tasks-empty", text: "No tasks yet."

    page.execute_script("window.__tasksPageMarker = 'same-document'")

    editor = find("form.task-composer .lexxy-editor__content")
    editor.click
    editor.send_keys("   ", :enter)
    assert_selector "#tasks-empty", text: "No tasks yet."
    assert_no_selector "#tasks li"

    editor.send_keys("Buy groceries", :enter)
    assert_selector "#tasks li[data-list-item] a.task-link", text: "Buy groceries"
    assert_selector "#tasks li[data-list-item] button.task-checkbox:not([disabled])"
    assert_selector "#tasks li[data-list-item] button.task-favorite[aria-pressed='false']"
    assert_no_selector "#tasks-empty"
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")

    editor = find("form.task-composer .lexxy-editor__content")
    assert_equal "", editor.text.strip

    editor.send_keys("Call dentist", :enter)
    assert_selector "#tasks li[data-list-item]", count: 2
    assert_selector "#tasks li[data-list-item]:first-child a.task-link", text: "Call dentist"
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")

    within "#tasks li[data-list-item]:first-child" do
      find("button.task-checkbox").click
      assert_selector ".task-rail--completed button.task-checkbox--completed"
      find("button.task-checkbox").click
      assert_no_selector ".task-rail--completed"

      page.execute_script("document.querySelector('#tasks li[data-list-item]:first-child .task-rail').dataset.sameRail = 'yes'")
      find("button.task-favorite").click
      assert_selector "button.task-favorite--active[aria-pressed='true']"
      assert_equal "yes", page.evaluate_script("document.querySelector('#tasks li[data-list-item]:first-child .task-rail').dataset.sameRail")
      find("button.task-favorite").click
      assert_selector "button.task-favorite[aria-pressed='false']"
      assert_equal "yes", page.evaluate_script("document.querySelector('#tasks li[data-list-item]:first-child .task-rail').dataset.sameRail")

      height_before = page.evaluate_script("document.querySelector('#tasks li[data-list-item]:first-child').getBoundingClientRect().height")
      find("a.task-edit").click
      inline_editor = find("form.task-inline-edit .lexxy-editor__content")
      height_editing = page.evaluate_script("document.querySelector('#tasks li[data-list-item]:first-child').getBoundingClientRect().height")
      assert_in_delta height_before, height_editing, 1
      inline_editor.click
      page.execute_script(<<~JS, inline_editor)
        const range = document.createRange();
        range.selectNodeContents(arguments[0]);
        range.collapse(false);
        const selection = window.getSelection();
        selection.removeAllRanges();
        selection.addRange(range);
      JS
      inline_editor.send_keys(" tomorrow")
      click_button "Save"
      assert_selector "a.task-link", text: "Call dentist tomorrow"
    end
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")

    within "#tasks li[data-list-item]:first-child" do
      find("a.task-link", text: "Call dentist tomorrow").click
    end
    assert_selector "header[data-page-header] h1", text: "Task"
    within "article.task-detail" do
      assert_selector "a.task-link", text: "Call dentist tomorrow"
      assert_selector "a.task-edit", visible: true
      find("button.task-checkbox").click
      assert_selector ".task-rail--completed button.task-checkbox--completed"
      find("button.task-favorite").click
      assert_selector "button.task-favorite--active[aria-pressed='true']"
    end

    page.execute_script(<<~JS)
      window.__taskDetailMarker = 'same-document'
      document.addEventListener('auto-save:saved', ({ target }) => target.dataset.saved = 'true')
    JS

    within "section[aria-label='Task details']" do
      find(".lexxy-editor__content").send_keys("Bring the insurance card")
      assert_selector "form.task-note-form[data-saved='true']", wait: 5
      find("input[aria-label='Deadline']").set(Date.new(2027, 2, 18))
      assert_selector "form[data-saved='true'] input[type=date]"
    end

    within "#subtasks" do
      find_field("Add a subtask…").send_keys("Find the office number", :enter)
      assert_selector "button[aria-label='Complete Find the office number']"
      assert_field "Add a subtask…", with: ""
      assert_selector "input[aria-label='Add a subtask']:focus"
      find_field("Add a subtask…").send_keys("Check opening hours", :enter)
      assert_text "Check opening hours"
      within find("li", text: "Check opening hours") do
        click_link "Check opening hours"
        find("input[aria-label='Subtask name']")
        click_link "Cancel"
        click_link "Check opening hours"
        input = find("input[aria-label='Subtask name']")
        input.set("Confirm opening hours")
        input.send_keys(:enter)
      end
      assert_text "Confirm opening hours"
      find("button[aria-label='Complete Find the office number']").click
      assert_selector "button[aria-label='Reopen Find the office number']"
      find("button[aria-label='Remove Confirm opening hours']").click
      assert_no_text "Confirm opening hours"
    end
    assert_equal "same-document", page.evaluate_script("window.__taskDetailMarker")

    refresh
    assert_selector ".task-note-form .lexxy-editor__content", text: "Bring the insurance card"
    assert_selector "input[aria-label='Deadline'][value='2027-02-18']"
    assert_selector "button[aria-label='Reopen Find the office number']"
  end
end
