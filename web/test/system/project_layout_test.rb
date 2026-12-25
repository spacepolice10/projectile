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
      assert_selector "#tabbar_dialog[data-open]"
    end
    assert_contained_dialog
    assert_selector ".project-sidebar .dialog-backdrop", style: { "background-color" => "rgba(0, 0, 0, 0)" }
    assert_equal "false", find("#tabbar_dialog")["aria-modal"]
    page.send_keys :escape
    assert_no_selector "#tabbar_dialog[data-open]"
    assert_selector ".tabbar button[aria-expanded='false']:focus"

    within ".project-sidebar" do
      find("button[aria-label='Open']").click
      assert_selector "#tabbar_dialog[data-open]"
    end
    find(".project-sidebar .dialog-tracker").click(x: 8, y: 8)
    assert_no_selector "#tabbar_dialog[data-open]"

    assert_no_selector ".project-content header.page-header"
    within(".project-sidebar") { find("button[aria-label='Open']").click }
    assert_selector "#tabbar_dialog[data-open]"
    within(".project-content") { find(".post-composer .lexxy-editor__content").click }
    visit projects_path
    assert_current_path projects_path
    assert_no_selector "#tabbar_dialog[data-open]"

    page.current_window.resize_to(390, 844)
    visit project_path(project)
    assert_selector ".project-sidebar"
    assert_no_selector ".project-content"
    assert_selector ".project-navigation .project-sidebar-initials", text: "WO"
    within(".project-sidebar") { find("button[aria-label='Open']").click }
    assert_selector "#tabbar_dialog[data-open]"
    assert_contained_dialog
    page.send_keys :escape
    assert_no_selector "#tabbar_dialog[data-open]"
    within(".project-sidebar") { click_link "Notes" }
    assert_selector ".project-content h1", text: "Notes"
    assert_no_selector ".project-sidebar > .project-navigation"
    assert_no_selector ".project-sidebar > nav.tabbar"
    within(".project-content .collection-actions") { click_link "Note" }
    within "#composer-note-form" do
      editor = find(".note-editor .lexxy-editor__content")
      editor.send_keys("Launch notes", :enter, "Workshop details")
      click_button "Create note"
    end

    assert_no_selector "#composer-note-form"
    assert_selector "#toasts", text: "Note created."
    within(".project-content") { find("a[aria-label='Back to #{project.name}']").click }
    assert_selector ".project-sidebar > nav.tabbar"
  ensure
    page.current_window.resize_to(1200, 900)
  end

  test "project rail links stay mounted while sidebar navigation updates the current page" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    other_project = owner.projects.create!(name: "Harbor")
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "reduce" } ])
    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])
    visit project_dashboard_path(project)

    page.execute_script("window.__navMarker = 'same-document'")
    page.execute_script(<<~JS)
      document.querySelector(".project-rail a[aria-label='Workspace']").morphProbe = "workspace"
      document.querySelector(".project-rail a[aria-label='Harbor']").morphProbe = "harbor"
    JS

    within(".project-navigation") { click_link "Tasks" }
    assert_selector ".project-content", text: "No tasks in Inbox."
    assert_selector "nav[aria-label='Project'] a[aria-current='page']", text: "Tasks"
    assert_equal "same-document", page.evaluate_script("window.__navMarker")
    assert_equal "workspace", page.evaluate_script("document.querySelector(\".project-rail a[aria-label='Workspace']\").morphProbe")
    assert_equal "harbor", page.evaluate_script("document.querySelector(\".project-rail a[aria-label='Harbor']\").morphProbe")

    within(".project-rail") { find("a[aria-label='Harbor']").click }
    assert_selector ".project-navigation strong", text: "Harbor"
    assert_selector ".project-rail a[aria-label='Harbor'][aria-current='true']"
    assert_selector ".project-rail a[aria-label='Workspace']:not([aria-current])"
    assert_equal "same-document", page.evaluate_script("window.__navMarker")
    assert_equal "workspace", page.evaluate_script("document.querySelector(\".project-rail a[aria-label='Workspace']\").morphProbe")
    assert_equal "harbor", page.evaluate_script("document.querySelector(\".project-rail a[aria-label='Harbor']\").morphProbe")

    page.go_back
    assert_selector ".project-navigation strong", text: "Workspace"
    assert_selector ".project-content", text: "No tasks in Inbox."
    assert_selector ".project-rail a[aria-label='Workspace'][aria-current='true']"
    assert_equal "same-document", page.evaluate_script("window.__navMarker")
    assert_equal "workspace", page.evaluate_script("document.querySelector(\".project-rail a[aria-label='Workspace']\").morphProbe")
    assert_equal "harbor", page.evaluate_script("document.querySelector(\".project-rail a[aria-label='Harbor']\").morphProbe")
  end

  private
    def assert_contained_dialog
      bounds = page.evaluate_script(<<~JS)
        (() => {
          const aside = document.querySelector(".project-sidebar").getBoundingClientRect()
          const area = document.querySelector(".project-sidebar .dialog-area")
          const areaRect = area.getBoundingClientRect()
          const backdropRect = document.querySelector(".project-sidebar .dialog-backdrop").getBoundingClientRect()
          const dialogRect = document.querySelector("#tabbar_dialog").getBoundingClientRect()
          return {
            aside: aside.toJSON(),
            area: areaRect.toJSON(),
            areaOverflow: getComputedStyle(area).overflow,
            backdrop: backdropRect.toJSON(),
            dialog: dialogRect.toJSON()
          }
        })()
      JS
      aside = bounds["aside"]
      assert_equal "hidden", bounds["areaOverflow"]
      [ bounds["area"], bounds["backdrop"] ].each do |overlay|
        assert_operator overlay["left"], :>=, aside["left"] - 1
        assert_operator overlay["right"], :<=, aside["right"] + 1
        assert_operator overlay["top"], :>=, aside["top"] - 1
        assert_operator overlay["bottom"], :<=, aside["bottom"] + 1
      end
      dialog = bounds["dialog"]
      assert_operator dialog["left"], :>=, aside["left"] - 1
      assert_operator dialog["right"], :<=, aside["right"] + 1
      assert_operator dialog["top"], :>=, aside["top"] - 1
    end
end
