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

class SearchTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  test "searches live via Stimulus, records recent selections on click, and clears the input" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    task_record = project.records.create!(user: owner, recordable: Task.new(body: "Build orbital telescope"))
    project.records.create!(user: owner, recordable: Note.new(body: "Grocery list\nMilk and bread"))

    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])
    visit project_path(project)

    within(".project-sidebar > header.project-sidebar-heading") { find("a[aria-label='Search']").click }
    assert_selector "header.page-header h1", text: "Search"
    assert_selector "#search-empty", text: "Type to search tasks, notes, and posts."

    input = find("input[name='search_term']")
    input.fill_in with: "orbital"

    assert_selector "#search-results li", count: 1
    assert_selector "#search-results mark", text: "orbital"
    assert_equal "orbital", input.value

    click_link "Build orbital telescope"
    assert_current_path project_task_path(project, task_record)

    within(".project-sidebar > header.project-sidebar-heading") { find("a[aria-label='Search']").click }
    assert_selector "small", text: "Recent"
    assert_selector "#search-results a[href='#{project_task_path(project, task_record)}']"

    input = find("input[name='search_term']")
    input.fill_in with: "nomatchwhatsoever"
    assert_selector "#search-empty", text: /No results/

    find("button[aria-label='Clear search']").click
    assert_equal "", input.value
    assert_selector "small", text: "Recent"
    assert_selector "#search-results a[href='#{project_task_path(project, task_record)}']"
  end
end
