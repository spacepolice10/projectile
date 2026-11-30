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

class PostsTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  test "publishing and favoriting a post on the dashboard updates via turbo without reloading" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")

    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    visit project_path(project)
    assert_selector "#posts-empty", text: "No posts yet."
    page.execute_script("window.__dashboardMarker = 'same-document'")

    editor = find("form.post-composer .lexxy-editor__content")
    editor.click
    editor.send_keys("Weekly progress update")
    click_button "Post"

    assert_selector "#posts li.post-card .post-body", text: "Weekly progress update"
    assert_no_selector "#posts-empty"
    assert_equal "same-document", page.evaluate_script("window.__dashboardMarker")

    within "#posts li.post-card:first-child" do
      find("button.task-favorite").click
      assert_selector "button.task-favorite--active[aria-pressed='true']"
      assert_selector "a.post-discussion-link", text: "Discussion"
    end
    assert_equal "same-document", page.evaluate_script("window.__dashboardMarker")
  end
end
