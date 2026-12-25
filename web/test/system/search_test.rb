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

class SearchTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  test "sidebar search opens in a dialog without leaving the page, records recent selections, and clears on escape or clear button" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    task_record = project.records.create!(user: owner, recordable: Task.new(body: "Build orbital telescope"))
    project.records.create!(user: owner, recordable: Note.new(body: "Grocery list\nMilk and bread"))

    sign_in_in_browser(owner)
    visit project_path(project)

    within(".project-sidebar > header.project-sidebar-heading") { find("a[aria-label='Search']").click }
    assert_current_path project_path(project)
    assert_selector "#search_dialog[data-open]"
    assert_selector "#search_dialog .search-dialog-empty", text: "Type to search tasks, notes, and posts."

    input = find("#search_dialog input[name='search_term']")
    input.fill_in with: "orbital"

    assert_selector "#search_dialog .search-dialog-item", count: 1
    assert_selector "#search_dialog mark", text: "orbital"
    assert_equal "orbital", input.value

    within("#search_dialog") { click_link "Build orbital telescope" }
    assert_current_path project_path(project)
    assert_selector "#search_dialog[data-open][data-has-descendants='true']"
    assert_selector "#workspace_dialog[data-open] .task-detail-title", text: "Build orbital telescope"
    assert_equal 2, page.evaluate_script("document.getElementById('dialog_area').style.timelineScope.split(',').length")

    page.send_keys(:escape)
    assert_no_selector "#workspace_dialog[data-open]"
    assert_no_selector "#workspace_dialog"
    assert_selector "#search_dialog[data-open]"
    assert_equal 1, page.evaluate_script("document.getElementById('dialog_area').style.timelineScope.split(',').length")

    page.send_keys(:escape)
    assert_no_selector "#search_dialog[data-open]"
    assert_no_selector "#search_dialog"

    within(".project-sidebar > header.project-sidebar-heading") { find("a[aria-label='Search']").click }
    assert_selector "#search_dialog .search-dialog-heading", text: "Recent"
    assert_selector "#search_dialog a.search-dialog-item[href='#{project_task_path(project, task_record)}']"

    input = find("#search_dialog input[name='search_term']")
    input.fill_in with: "nomatchwhatsoever"
    assert_selector "#search_dialog .search-dialog-empty", text: /No results/

    input.send_keys(:escape)
    assert_equal "", input.value
    assert_selector "#search_dialog[data-open]"
    assert_selector "#search_dialog .search-dialog-heading", text: "Recent"

    input.send_keys(:escape)
    assert_no_selector "#search_dialog[data-open]"

    within(".project-sidebar > header.project-sidebar-heading") { find("a[aria-label='Search']").click }
    input = find("#search_dialog input[name='search_term']")
    input.fill_in with: "nomatchwhatsoever"
    assert_selector "#search_dialog .search-dialog-empty", text: /No results/

    within("#search_dialog") { find("button[aria-label='Clear search']").click }
    assert_equal "", input.value
    assert_selector "#search_dialog .search-dialog-heading", text: "Recent"
    assert_selector "#search_dialog a.search-dialog-item[href='#{project_task_path(project, task_record)}']"
  end

  test "typing a letter starts search in the dialog, supports keyboard navigation, and respects editors, shortcuts, and open dialogs" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    first_task = project.records.create!(user: owner, recordable: Task.new(body: "Launch kite alpha"))
    second_task = project.records.create!(user: owner, recordable: Task.new(body: "Launch kite beta"))

    sign_in_in_browser(owner)
    visit project_path(project)

    find("body").send_keys("4", ".", "/", :space, :arrow_down)
    assert_no_selector "#search_dialog[data-open]"

    page.execute_script(<<~JS)
      for (const options of [{ctrlKey: true}, {metaKey: true}, {altKey: true}, {isComposing: true}, {keyCode: 229}, {repeat: true}]) {
        document.body.dispatchEvent(new KeyboardEvent("keydown", { key: "a", bubbles: true, cancelable: true, ...options }))
      }
    JS
    assert_no_selector "#search_dialog[data-open]"

    editor = find(".post-composer .lexxy-editor__content")
    editor.click
    editor.send_keys("Draft post")
    assert_equal "Draft post", editor.text
    assert_no_selector "#search_dialog[data-open]"
    page.execute_script("document.activeElement.blur()")

    find("body").send_keys([ :shift, "t" ])
    assert_selector "#composer_dialog[data-open][data-composer-kind='task']"
    assert_no_selector "#search_dialog[data-open]"
    page.send_keys(:escape)
    assert_no_selector "#composer_dialog[data-open]"
    assert_no_selector "#composer_dialog"

    find("body").send_keys("k")
    input = find("#search_dialog[data-open] input[name='search_term']:focus")
    assert_equal "k", input.value

    input.send_keys("ite")
    assert_equal "kite", input.value
    assert_selector "#search_dialog a.search-dialog-item", count: 2
    assert_selector "#search_dialog mark", text: "kite"

    items = all("#search_dialog a.search-dialog-item")
    assert_equal "true", items[0]["aria-selected"]
    assert_equal "false", items[1]["aria-selected"]

    input.send_keys(:arrow_down)
    assert_equal "false", items[0]["aria-selected"]
    assert_equal "true", items[1]["aria-selected"]

    selected_path = URI.parse(items[1][:href]).path
    assert_includes [ project_task_path(project, first_task), project_task_path(project, second_task) ], selected_path

    input.send_keys(:enter)
    assert_current_path project_path(project)
    assert_selector "#search_dialog[data-open]"
    assert_selector "#workspace_dialog[data-open] article.task-detail"

    page.send_keys(:escape)
    assert_no_selector "#workspace_dialog[data-open]"
    assert_no_selector "#workspace_dialog"
    assert_selector "#search_dialog[data-open]"
    assert_equal "kite", find("#search_dialog input[name='search_term']").value

    page.send_keys(:escape)
    assert_equal "", find("#search_dialog input[name='search_term']").value
    assert_selector "#search_dialog[data-open]"

    page.send_keys(:escape)
    assert_no_selector "#search_dialog[data-open]"
    assert_no_selector "#search_dialog"

    find("body").send_keys([ :control, "k" ])
    assert_selector "#search_dialog[data-open] input[name='search_term']:focus"
    assert_equal "", find("#search_dialog input[name='search_term']").value
  end

  test "typing prioritizes quick jumps to projects, sections, and global views while isolating private projects" do
    owner = users(:one)
    other = users(:two)
    workspace = owner.projects.create!(name: "Workspace")
    harbor = owner.projects.create!(name: "Harbor")
    other.projects.create!(name: "Secretvault", visibility: :private)
    workspace.records.create!(user: owner, recordable: Task.new(body: "Harbor notes follow-up"))

    sign_in_in_browser(owner)
    visit project_path(workspace)

    find("body").send_keys([ :control, "k" ])
    assert_selector "#search_dialog[data-open]"
    assert_no_selector "#search_dialog a.search-dialog-item[href='#{favorites_path}']"

    input = find("#search_dialog input[name='search_term']")
    input.fill_in with: "harbor notes"

    assert_no_selector "#search_dialog .search-dialog-heading", text: "Jump to"
    assert_selector "#search_dialog .search-dialog-heading", text: "Results"
    items = all("#search_dialog a.search-dialog-item")
    assert_equal project_notes_path(harbor), URI.parse(items.first[:href]).path
    assert_equal "true", items.first["aria-selected"]

    input.send_keys(:enter)
    assert_current_path project_notes_path(harbor)
    assert_no_selector "#search_dialog[data-open]"

    find("body").send_keys("f")
    input = find("#search_dialog[data-open] input[name='search_term']:focus")
    input.send_keys("avorites")
    assert_selector "#search_dialog a.search-dialog-item[href='#{favorites_path}'][aria-selected='true']"
    input.send_keys(:enter)
    assert_current_path favorites_path

    find("body").send_keys("s")
    input = find("#search_dialog[data-open] input[name='search_term']:focus")
    input.send_keys("ecretvault")
    assert_selector "#search_dialog .search-dialog-empty", text: /No results/
    assert_no_selector "#search_dialog a.search-dialog-item"
  end

  private
    def sign_in_in_browser(user)
      visit new_authentication_path
      cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
      cookie_jar.signed[:session_id] = user.sessions.create!.id
      page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])
    end
end
