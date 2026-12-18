require "test_helper"
require "action_dispatch/system_test_case"

# Chrome 158 rejects Storage.clearDataForOrigin with origin "*", which Capybara 3.40
# sends while resetting the browser. The session is already on about:blank by then.
module CapybaraChromeStorageReset
  def reset!
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError => error
    raise unless error.message.include?("not a valid URL")
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeStorageReset)

class ProjectLayoutTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  teardown do
    page.current_window.resize_to(1200, 900)
  end

  test "the aside owns its dialog while project pages remain independent" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "reduce" } ])
    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])
    visit project_path(project)

    within ".project-sidebar" do
      assert_selector ".project-rail .project-sidebar-initials", text: "WO", style: { "width" => "48px", "height" => "48px" }
      find("button[aria-label='Open']").click
      assert_selector "dialog[open]"
    end
    assert_contained_dialog
    assert_selector ".contained-dialog-backdrop", style: { "background-color" => "rgba(0, 0, 0, 0)" }
    assert_not page.evaluate_script("document.querySelector('#tabbar_dialog').matches(':modal')")
    page.send_keys :escape
    assert_no_selector "dialog[open]"
    assert_selector ".tabbar button[aria-expanded='false']:focus"

    within ".project-sidebar" do
      find("button[aria-label='Open']").click
      assert_selector "dialog[open]"
    end
    find(".contained-dialog-backdrop").click(x: 8, y: 8)
    assert_no_selector "dialog[open]"

    within(".project-sidebar") { find("button[aria-label='Open']").click }
    assert_selector "dialog[open]"
    within(".project-content") { find("a[aria-label='All projects']").click }
    assert_current_path projects_path
    assert_no_selector "dialog[open]"

    page.current_window.resize_to(390, 844)
    visit project_path(project)
    assert_selector ".project-sidebar"
    assert_no_selector ".project-content"
    assert_selector ".project-navigation .project-sidebar-initials", text: "WO"
    within(".project-sidebar") { find("button[aria-label='Open']").click }
    assert_selector "dialog[open]"
    assert_contained_dialog
    page.send_keys :escape
    assert_no_selector "dialog[open]"
    within(".project-sidebar") { click_link "Notes" }
    assert_selector ".project-content h1", text: "Notes"
    assert_no_selector ".project-sidebar > .project-navigation"
    assert_selector ".project-sidebar > nav.tabbar"
    within(".project-content") { click_link "New" }
    assert_selector ".project-content header.page-header h1", text: "New note"
    within ".project-content" do
      editor = find(".note-editor .lexxy-editor__content")
      editor.send_keys("Launch notes", :enter, "Workshop details")
      click_button "Create note"
    end

    assert_selector ".project-content header.page-header h1", text: "Launch notes"
    within(".project-content") { find("a[aria-label='Back to notes']").click }
    within(".project-content") { find("a[aria-label='Back to #{project.name}']").click }
    assert_selector ".project-sidebar > nav.tabbar"
  ensure
    page.current_window.resize_to(1200, 900)
  end

  private
    def assert_contained_dialog
      bounds = page.evaluate_script(<<~JS)
        ['.project-sidebar', '#tabbar_dialog', '.contained-dialog-backdrop'].map(selector => {
          const rect = document.querySelector(selector).getBoundingClientRect();
          return { left: rect.left, right: rect.right, top: rect.top, bottom: rect.bottom };
        })
      JS
      aside, *overlays = bounds
      overlays.each do |overlay|
        assert_operator overlay["left"], :>=, aside["left"]
        assert_operator overlay["right"], :<=, aside["right"]
        assert_operator overlay["top"], :>=, aside["top"]
        assert_operator overlay["bottom"], :<=, aside["bottom"]
      end
    end
end
