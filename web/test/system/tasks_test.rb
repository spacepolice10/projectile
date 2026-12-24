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

    within "dialog#workspace_sidebar_dialog.workspace-side-dialog[open]" do
      assert_selector "#task_list_inbox a[aria-current='page']"
      rect = page.evaluate_script("document.querySelector('#workspace_sidebar_dialog').getBoundingClientRect().toJSON()")
      viewport_width = page.evaluate_script("window.innerWidth")
      assert_operator rect["width"], :<, 420
      assert_operator rect["right"], :>, viewport_width - 40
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
    assert_selector "dialog#workspace_dialog.workspace-dialog.workspace-side-dialog[open]"
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")
    desktop_task_rect = page.evaluate_script("document.querySelector('dialog#workspace_dialog').getBoundingClientRect().toJSON()")
    assert_operator desktop_task_rect["right"], :>, page.evaluate_script("window.innerWidth") - 40
    within "dialog#workspace_dialog article.task-detail" do
      assert_selector ".task-detail-title", text: "Call dentist"
      assert_no_selector "a.task-edit"
      find(".task-detail-title-link").click
      find("input.task-detail-inline-input").set("Call Dr. Dentist")
      click_button "Save"
      assert_selector ".task-detail-title", text: "Call Dr. Dentist"
      find(".task-detail-title-link").click
      find("input.task-detail-inline-input").set("Should not save")
      click_link "Cancel"
      assert_selector ".task-detail-title", text: "Call Dr. Dentist"
      find("button.task-checkbox").click
      assert_selector ".task-rail--completed button.task-checkbox--completed"
      find("button.task-favorite").click
      assert_selector "button.task-favorite--active[aria-pressed='true']"
    end
    assert_selector "#{first_task} a.task-link", text: "Call Dr. Dentist"

    page.execute_script(<<~JS)
      document.addEventListener('auto-save:saved', ({ target }) => target.dataset.saved = 'true')
    JS

    within "dialog#workspace_dialog section[aria-label='Task details']" do
      assert_selector ".auto-save-status small", text: "Not saved yet"
      find(".lexxy-editor__content").send_keys("Bring the insurance card")
      assert_selector "form.task-note-form[data-saved='true']", wait: 5
      assert_selector ".auto-save-status small", text: /Saved /
      find(".deadline-picker:not(.repeat-picker) > button.picker-trigger").click
      assert_selector ".deadline-picker:not(.repeat-picker) dialog.picker-dialog:popover-open"
      trigger_rect, dialog_rect = page.evaluate_script(<<~JS)
        [
          document.querySelector(".deadline-picker:not(.repeat-picker) > button.picker-trigger").getBoundingClientRect().toJSON(),
          document.querySelector(".deadline-picker:not(.repeat-picker) dialog.picker-dialog").getBoundingClientRect().toJSON()
        ]
      JS
      assert_operator dialog_rect["top"], :>=, trigger_rect["bottom"] - 2
      assert_operator dialog_rect["top"], :<, trigger_rect["bottom"] + 32
      find("input[aria-label='Deadline']").send_keys("Feb 18 2027", :enter)
      assert_selector ".deadline-picker:not(.repeat-picker) > button.picker-trigger time[datetime='2027-02-18']", text: "Thu, February 18, 2027"
      find(".repeat-picker > button.picker-trigger").click
      assert_selector ".repeat-picker dialog.picker-dialog:popover-open"
      find("input[aria-label='Repeat']").send_keys("every 2 weeks", :enter)
      assert_selector ".repeat-picker > button.picker-trigger", text: "Every 2 weeks on Thu"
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
      assert_no_selector "a.record-discussion"
    end
    page.send_keys(:escape)
    assert_no_selector "dialog#workspace_dialog[open]"

    within first_task do
      find("a.record-discussion[aria-label='Discussion']").click
    end
    within "dialog#workspace_dialog.workspace-side-dialog article.discussion-detail" do
      assert_no_selector ".discussion-detail-header a"
      assert_selector "h2.utility-line-clamped", text: "Call Dr. Dentist"
      assert_selector "#messages-empty", text: "No messages yet."
      find("form.message-composer .lexxy-editor__content").send_keys("Confirmed appointment", :enter)
      assert_selector "#messages .message-body", text: "Confirmed appointment"
    end
    page.send_keys(:escape)
    assert_no_selector "dialog#workspace_dialog[open]"
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")

    dentist = project.records.tasks.order(:id).last
    visit completed_project_tasks_path(project)
    within "#record_#{dentist.id}" do
      assert_selector ".task-pill-wrap .task-pill time[datetime='2027-02-18']", text: "Feb 18, 2027"
      assert_selector ".task-pill-wrap .task-pill", text: "Every 2w · Thu"
      assert_selector ".task-pill-wrap .task-pill", text: "Note"
      assert_selector "a.record-discussion[aria-label='Discussion, 1'] .record-discussion-count", text: "1"
    end

    visit project_task_path(project, dentist)
    assert_no_selector "header.page-header", visible: true
    assert_selector ".task-detail-title", text: "Call Dr. Dentist"
    assert_selector ".task-note-form .lexxy-editor__content", text: "Bring the insurance card"
    assert_selector ".deadline-picker:not(.repeat-picker) > button.picker-trigger time[datetime='2027-02-18']", text: "Thu, February 18, 2027"
    assert_selector ".repeat-picker > button.picker-trigger", text: "Every 2 weeks on Thu"
    assert_selector ".project-picker > button.picker-trigger", text: project.name
    assert_selector "button[aria-label='Reopen Find the office number']"
    assert_no_selector "nav[data-tabs]"
    assert_no_selector "a.record-discussion"

    page.current_window.resize_to(390, 844)
    find(".project-picker > button.picker-trigger").click
    assert_selector ".project-picker dialog.picker-dialog:popover-open"
    project_mobile_rect = page.evaluate_script("document.querySelector('.project-picker dialog.picker-dialog').getBoundingClientRect().toJSON()")
    viewport_height = page.evaluate_script("window.innerHeight")
    assert_operator project_mobile_rect["bottom"], :>, viewport_height - 32
    assert_operator project_mobile_rect["width"], :>, 330
    page.send_keys(:escape)
    assert_no_selector ".project-picker dialog.picker-dialog:popover-open"

    find(".deadline-picker:not(.repeat-picker) > button.picker-trigger").click
    assert_selector ".deadline-picker:not(.repeat-picker) dialog.picker-dialog:popover-open"
    mobile_rect = page.evaluate_script("document.querySelector('.deadline-picker:not(.repeat-picker) dialog.picker-dialog').getBoundingClientRect().toJSON()")
    assert_operator mobile_rect["bottom"], :>, viewport_height - 32
    assert_operator mobile_rect["width"], :>, 330
    page.send_keys(:escape)
    assert_no_selector ".deadline-picker:not(.repeat-picker) dialog.picker-dialog:popover-open"

    short_task = project.records.create!(user: owner, recordable: Task.new(body: "Quick errand"))
    long_task = project.records.create!(user: owner, recordable: Task.new(body: "Big project"))
    9.times { |i| Tasklist.create_subtask(task: long_task.task, attributes: { name: "Subtask #{i + 1}" }) }

    visit inbox_project_tasks_path(project)
    page.execute_script("window.__mobileTasksMarker = 'same-document'")
    find("#record_#{short_task.id} a.task-link").click

    assert_selector "dialog#workspace_dialog.workspace-dialog[open] article.task-detail .task-detail-title", text: "Quick errand"
    assert_equal "same-document", page.evaluate_script("window.__mobileTasksMarker")
    sleep 0.2
    short_metrics = page.evaluate_script(<<~JS)
      (() => {
        const dialog = document.querySelector("dialog#workspace_dialog")
        const rect = dialog.getBoundingClientRect()
        const style = getComputedStyle(dialog)
        return {
          left: rect.left,
          width: rect.width,
          height: rect.height,
          bottom: rect.bottom,
          viewportWidth: window.innerWidth,
          viewportHeight: window.innerHeight,
          overflowY: style.overflowY
        }
      })()
    JS
    assert_in_delta 0, short_metrics["left"], 1
    assert_in_delta short_metrics["viewportWidth"], short_metrics["width"], 1
    assert_in_delta short_metrics["viewportHeight"], short_metrics["bottom"], 1
    assert_equal "auto", short_metrics["overflowY"]
    assert_operator short_metrics["height"], :<, short_metrics["viewportHeight"] * 0.84

    page.send_keys(:escape)
    assert_no_selector "dialog#workspace_dialog[open]"

    find("#record_#{long_task.id} a.task-link").click
    assert_selector "dialog#workspace_dialog.workspace-dialog[open] article.task-detail .task-detail-title", text: "Big project"
    within "dialog#workspace_dialog #subtasks" do
      assert_selector "li", count: 9
      find_field("Add a subtask…").send_keys("Subtask 10", :enter)
      assert_selector "li", count: 10
      assert_no_field "Add a subtask…"
    end
    sleep 0.2
    long_metrics = page.evaluate_script(<<~JS)
      (() => {
        const dialog = document.querySelector("dialog#workspace_dialog")
        const rect = dialog.getBoundingClientRect()
        return {
          height: rect.height,
          scrollHeight: dialog.scrollHeight,
          clientHeight: dialog.clientHeight,
          viewportHeight: window.innerHeight
        }
      })()
    JS
    assert_operator long_metrics["height"], :>, short_metrics["height"]
    assert_operator long_metrics["height"], :<=, long_metrics["viewportHeight"] * 0.86
    assert_operator long_metrics["scrollHeight"], :>, long_metrics["clientHeight"]

    within "dialog#workspace_dialog #subtasks" do
      find("button[aria-label='Remove Subtask 10']").click
      assert_selector "li", count: 9
      assert_field "Add a subtask…"
    end

    page.send_keys(:escape)
    assert_no_selector "dialog#workspace_dialog[open]"
  ensure
    page.current_window.resize_to(1440, 900)
  end
end
