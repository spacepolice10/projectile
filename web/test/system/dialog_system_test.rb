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

class DialogSystemTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  teardown do
    page.current_window.resize_to(1200, 900)
  end

  test "area-scoped dialogs support scroll snap, scroll-driven stacking with --stacking, side sheets, mobile half-open, and independent areas" do
    owner = users(:one)
    member = users(:two)
    project = owner.projects.create!(name: "Workspace")
    project.project_memberships.create!(user: member, role: :contributor)
    task_record = project.records.create!(user: owner, recordable: Task.new(body: "Coordinate launch"))
    task_record.messages.create!(
      user: member,
      body: %(<p>Ping <action-text-attachment sgid="#{owner.attachable_sgid}" content-type="application/vnd.projectile.user"></action-text-attachment></p>)
    )

    sign_in_in_browser(owner)
    visit project_path(project)

    within ".project-sidebar" do
      find("button[aria-label='Open']").click
    end
    assert_selector "#tabbar_dialog[data-open]"

    state = page.evaluate_script(<<~JS)
      (() => {
        const area = document.getElementById("dialog_area")
        const makeContent = (title, lines) => {
          const el = document.createElement("div")
          el.innerHTML = `<h3>${title}</h3>` + Array.from({ length: lines }, (_, i) => `<p>Row ${i + 1}</p>`).join("")
          return el
        }

        const first = window.openDialog(area, makeContent("Sheet 1", 30), [0.45, 0.9], 0.45, {
          id: "sheet_one",
          label: "Sheet 1",
          instant: true,
        })
        const second = window.openDialog(area, makeContent("Sheet 2", 8), [0.5, 0.9], 0.5, {
          id: "sheet_two",
          label: "Sheet 2",
          stacking: 1.25,
          instant: true,
        })
        const third = window.openDialog(area, makeContent("Sheet 3", 4), [0.5, 0.9], 0.9, {
          id: "sheet_three",
          label: "Sheet 3",
          instant: true,
        })
        window.__testSheets = [first, second, third]

        const areaStyle = getComputedStyle(area)
        const firstSection = first.section
        const secondSection = second.section
        const firstBody = first.body
        const firstSectionStyle = getComputedStyle(firstSection)
        return {
          containerType: areaStyle.containerType,
          timelineScope: area.style.timelineScope,
          firstViewTimelineName: firstSectionStyle.viewTimelineName,
          firstViewTimelineAxis: firstSectionStyle.viewTimelineAxis,
          firstStackAnimation: firstSection.style.animationName,
          firstStackTimeline: firstSection.style.animationTimeline,
          firstStackComposition: firstSection.style.animationComposition,
          firstHasDescendants: firstSection.dataset.hasDescendants,
          secondStacking: secondSection.style.getPropertyValue("--stacking").trim(),
          secondStackAnimation: secondSection.style.animationName,
          firstSnapCount: first.tracker.querySelectorAll(".dialog-snap").length,
          firstScrollTop: first.scroller.scrollTop,
          firstHeight: firstSection.getBoundingClientRect().height,
          viewportHeight: window.innerHeight,
          bodyMaskImage: getComputedStyle(firstBody).maskImage,
          bodyScrollable: firstBody.scrollHeight > firstBody.clientHeight,
        }
      })()
    JS

    assert_equal "size", state["containerType"]
    assert_equal 3, state["timelineScope"].split(",").length
    assert_match(/\A--dialog-\d+\z/, state["firstViewTimelineName"])
    assert_equal "block", state["firstViewTimelineAxis"]
    assert_equal "dialog-stack, dialog-stack", state["firstStackAnimation"]
    assert_equal 2, state["firstStackTimeline"].split(",").length
    assert_equal "accumulate", state["firstStackComposition"]
    assert_equal "true", state["firstHasDescendants"]
    assert_equal "1.25", state["secondStacking"]
    assert_equal "dialog-stack", state["secondStackAnimation"]
    assert_equal 3, state["firstSnapCount"]
    assert_in_delta state["viewportHeight"] * 0.45, state["firstScrollTop"], 6
    assert_in_delta state["viewportHeight"] * 0.9, state["firstHeight"], 6
    assert_includes state["bodyMaskImage"], "linear-gradient"
    assert state["bodyScrollable"]

    sidebar_scope = page.evaluate_script("document.querySelector('[data-dialog-area=\"sidebar\"]').style.timelineScope")
    viewport_scope = page.evaluate_script("document.getElementById('dialog_area').style.timelineScope")
    assert_equal 1, sidebar_scope.split(",").length
    assert_equal 3, viewport_scope.split(",").length
    refute_includes viewport_scope, sidebar_scope

    page.execute_script(<<~JS)
      const [,, third] = window.__testSheets
      third.scroller.scrollTo({ top: 0, behavior: "smooth" })
    JS
    assert_no_selector "#sheet_three"
    assert_equal 2, page.evaluate_script("document.getElementById('dialog_area').style.timelineScope.split(',').length")

    page.execute_script("window.__testSheets[1].tracker.click()")
    assert_no_selector "#sheet_two"
    assert_equal 1, page.evaluate_script("document.getElementById('dialog_area').style.timelineScope.split(',').length")
    assert_equal "", page.evaluate_script("document.getElementById('sheet_one').style.animationName")

    page.execute_script("window.__testSheets[0].close()")
    assert_no_selector "#sheet_one"
    assert_equal "", page.evaluate_script("document.getElementById('dialog_area').style.timelineScope")

    page.send_keys(:escape)
    assert_no_selector "#tabbar_dialog"

    within ".project-sidebar" do
      find("a[aria-label='Incoming']").click
    end
    assert_selector "#tray_dialog[data-open] #incoming li", count: 1

    within "#tray_dialog" do
      click_link "Coordinate launch"
    end
    assert_selector "#workspace_dialog.workspace-side-dialog[data-open][data-dialog-position='right'] article.discussion-detail"
    assert_selector "#tray_dialog[data-open][data-has-descendants='true']"

    page.send_keys(:escape)
    assert_no_selector "#workspace_dialog"
    assert_selector "#tray_dialog[data-open]"

    page.send_keys(:escape)
    assert_no_selector "#tray_dialog"

    left_pos = page.evaluate_script(<<~JS)
      (() => {
        const area = document.getElementById("dialog_area")
        const sheet = window.openDialog(area, "<p>Left drawer</p>", null, null, {
          id: "left_sheet",
          position: "left",
          maxSize: "20rem",
          instant: true,
        })
        const rect = sheet.section.getBoundingClientRect()
        return { position: sheet.position, left: rect.left, width: rect.width }
      })()
    JS
    assert_equal "left", left_pos["position"]
    assert_in_delta 0, left_pos["left"], 2
    assert_in_delta 320, left_pos["width"], 4
    page.send_keys(:escape)
    assert_no_selector "#left_sheet"

    page.current_window.resize_to(390, 844)
    mobile_side = page.evaluate_script(<<~JS)
      (() => {
        const area = document.getElementById("dialog_area")
        const sheet = window.openDialog(area, "<p>Mobile converted side sheet</p>", null, null, {
          id: "mobile_sheet",
          position: "right",
          instant: true,
        })
        const rect = sheet.section.getBoundingClientRect()
        return {
          position: sheet.position,
          top: rect.top,
          height: rect.height,
          viewportHeight: window.innerHeight,
        }
      })()
    JS
    assert_equal "bottom", mobile_side["position"]
    assert_in_delta mobile_side["viewportHeight"] * 0.5, mobile_side["top"], 20
    assert_in_delta mobile_side["viewportHeight"] * 0.9, mobile_side["height"], 10
    page.send_keys(:escape)
    assert_no_selector "#mobile_sheet"
  ensure
    page.current_window.resize_to(1200, 900)
  end

  private
    def sign_in_in_browser(user)
      visit new_authentication_path
      cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
      cookie_jar.signed[:session_id] = user.sessions.create!.id
      page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])
    end
end
