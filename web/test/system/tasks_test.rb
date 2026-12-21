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
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ]

  test "deleting a task list warns before removing its tasks" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    visit project_tasks_path(project)
    within("#task_list_new_form") { click_button "New list" }
    within("#task_lists") do
      assert_link "New list"
      find("a[aria-label='Edit New list']").click
      find("input[aria-label='List name']").set("Launch")
      find("button[aria-label='Save list']").click
      click_link "Launch"
    end
    assert_selector "#task_lists a[aria-current='page']", text: "Launch"

    editor = find("form.task-composer .lexxy-editor__content")
    editor.click
    editor.send_keys("Ship release", :enter)
    assert_selector "ul[id^='tasks_list_'] .task-link", text: "Ship release"
    assert_selector "#task_lists .task-list-count", text: "1"

    within("#task_lists") { find("a[aria-label='Edit Launch']").click }
    warning = /Delete Launch and its tasks\?/
    dismiss_confirm(warning) { find("button[aria-label='Remove Launch']").click }
    assert_selector "ul[id^='tasks_list_'] .task-link", text: "Ship release"

    accept_confirm(warning) { find("button[aria-label='Remove Launch']").click }
    assert_current_path project_tasks_path(project)
    assert_no_link "Launch"
    assert_no_selector ".task-link", text: "Ship release"
  end

  test "limited width turns the task lists sidebar into a vertical button that lazily loads a dialog" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    launch = project.lists.create!(name: "Launch")
    project.records.create!(user: owner, list: launch, recordable: Task.new(body: "Ship release"))

    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    page.current_window.resize_to(1100, 900)
    visit project_tasks_path(project)

    assert_no_selector ".workspace-sidebar-content", visible: true
    assert_selector "button.workspace-sidebar-trigger", text: "Task lists", visible: true
    assert_operator page.evaluate_script("document.querySelector('#task_list_sidebar').getBoundingClientRect().width"), :<, 80
    assert_no_selector "#workspace_sidebar_dialog[open]"

    click_button "Task lists"

    within "dialog#workspace_sidebar_dialog[open]" do
      assert_selector "#task_list_inbox a[aria-current='page']"
      click_link "Launch"
    end

    assert_current_path project_task_list_path(project, launch)
    assert_selector "ul[id^='tasks_list_'] .task-link", text: "Ship release"

    page.current_window.resize_to(390, 844)
    assert_no_selector ".workspace-sidebar-content", visible: true
    assert_no_selector "button.workspace-sidebar-trigger", visible: true
    header_trigger = find("header.page-header button[aria-label='Task lists']", visible: true)
    assert_operator header_trigger.rect.y, :<, 120

    header_trigger.click
    within "dialog#workspace_sidebar_dialog[open]" do
      assert_selector "##{dom_id(launch)} a[aria-current='page']"
      click_link "Inbox"
    end

    assert_current_path inbox_project_tasks_path(project)
  ensure
    page.current_window.resize_to(1440, 900)
  end

  test "adding tasks with enter updates the list via turbo without reloading" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")

    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    visit project_tasks_path(project)
    tasks = "#inbox_tasks_project_#{project.id}"
    empty_state = "#inbox_tasks_project_#{project.id}-empty"
    assert_selector empty_state, text: "No tasks in Inbox."

    page.execute_script("window.__tasksPageMarker = 'same-document'")

    editor = find("form.task-composer .lexxy-editor__content")
    editor.click
    editor.send_keys("   ", :enter)
    assert_selector empty_state, text: "No tasks in Inbox."
    assert_no_selector "#{tasks} li"

    editor.send_keys("Buy groceries", :enter)
    assert_selector "#{tasks} li[data-list-item] a.task-link", text: "Buy groceries"
    assert_selector "#{tasks} li[data-list-item] button.task-checkbox:not([disabled])"
    assert_selector "#{tasks} li[data-list-item] button.task-favorite[aria-pressed='false']"
    assert_no_selector empty_state
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")

    editor = find("form.task-composer .lexxy-editor__content")
    assert_equal "", editor.text.strip

    editor.send_keys("Call dentist", :enter)
    assert_selector "#{tasks} li[data-list-item]", count: 2
    first_task = "#{tasks} li[data-list-item]:first-child"
    assert_selector "#{first_task} a.task-link", text: "Call dentist"
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")

    within first_task do
      find("button.task-checkbox").click
      assert_selector ".task-rail--completed button.task-checkbox--completed"
      find("button.task-checkbox").click
      assert_no_selector ".task-rail--completed"

      page.execute_script("arguments[0].dataset.sameRail = 'yes'", find(".task-rail"))
      find("button.task-favorite").click
      assert_selector "button.task-favorite--active[aria-pressed='true']"
      assert_selector ".task-rail[data-same-rail='yes']"
      find("button.task-favorite").click
      assert_selector "button.task-favorite[aria-pressed='false']"
      assert_selector ".task-rail[data-same-rail='yes']"

      assert_no_selector "a.task-edit"
    end
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")

    within first_task do
      link = find("a.task-link", text: "Call dentist")
      link.hover
      link.click
    end
    assert_selector "dialog#workspace_dialog.workspace-dialog[open]"
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")
    within "dialog#workspace_dialog article.task-detail" do
      assert_selector ".task-detail-title", text: "Call dentist"
      assert_no_link "Call dentist"
      assert_no_selector "a.task-edit"
      find("button.task-checkbox").click
      assert_selector ".task-rail--completed button.task-checkbox--completed"
      find("button.task-favorite").click
      assert_selector "button.task-favorite--active[aria-pressed='true']"
    end

    page.execute_script(<<~JS)
      document.addEventListener('auto-save:saved', ({ target }) => target.dataset.saved = 'true')
    JS

    within "dialog#workspace_dialog section[aria-label='Task details']" do
      assert_selector ".auto-save-status small", text: "Not saved yet"
      find(".lexxy-editor__content").send_keys("Bring the insurance card")
      assert_selector "form.task-note-form[data-saved='true']", wait: 5
      assert_selector ".auto-save-status small", text: /Saved /
      find("details.deadline-picker:not(.repeat-picker) > summary").click
      find("input[aria-label='Deadline']").send_keys("Feb 18 2027", :enter)
      assert_selector "details.deadline-picker:not(.repeat-picker) > summary time[datetime='2027-02-18']", text: "Thu, February 18, 2027"
      find("details.repeat-picker > summary").click
      find("input[aria-label='Repeat']").send_keys("every 2 weeks", :enter)
      assert_selector "details.repeat-picker > summary", text: "Every 2 weeks on Thu"
    end

    within "dialog#workspace_dialog #subtasks" do
      find_field("Add a subtask…").send_keys("Find the office number", :enter)
      assert_selector "button[aria-label='Complete Find the office number']"
      assert_field "Add a subtask…", with: ""
      assert_selector "input[aria-label='Add a subtask']:focus"
      find_field("Add a subtask…").send_keys("Check opening hours", :enter)
      assert_text "Check opening hours"
      assert_no_link "Check opening hours"
      find("button[aria-label='Complete Find the office number']").click
      assert_selector "button[aria-label='Reopen Find the office number']"
      find("button[aria-label='Remove Check opening hours']").click
      assert_no_text "Check opening hours"
    end
    within "dialog#workspace_dialog article.task-detail" do
      within("nav[data-tabs]") { click_link "Discussion" }
      assert_selector "nav[data-tabs] a[aria-current='page']", text: "Discussion"
      assert_selector "#messages-empty", text: "No messages yet."
      find("form.message-composer .lexxy-editor__content").send_keys("Confirmed appointment", :enter)
      assert_selector "#messages .message-body", text: "Confirmed appointment"
      within("nav[data-tabs]") { click_link "Details" }
      assert_selector "nav[data-tabs] a[aria-current='page']", text: "Details"
      assert_selector "nav[data-tabs] a", text: /Discussion\s*\(1\)/
    end
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")

    dentist = project.records.tasks.order(:id).last
    visit completed_project_tasks_path(project)
    within "#record_#{dentist.id}" do
      assert_selector ".task-pill-wrap .task-pill time[datetime='2027-02-18']", text: "Feb 18, 2027"
      assert_selector ".task-pill-wrap .task-pill", text: "Every 2w · Thu"
      assert_selector ".task-pill-wrap .task-pill", text: "Note"
    end

    visit project_task_path(project, dentist)
    assert_selector "header.page-header h1", text: "Task"
    assert_selector ".task-note-form .lexxy-editor__content", text: "Bring the insurance card"
    assert_selector "details.deadline-picker:not(.repeat-picker) > summary time[datetime='2027-02-18']", text: "Thu, February 18, 2027"
    assert_selector "details.repeat-picker > summary", text: "Every 2 weeks on Thu"
    assert_selector "button[aria-label='Reopen Find the office number']"
    assert_selector "nav[data-tabs] a", text: /Discussion\s*\(1\)/
  end
end
