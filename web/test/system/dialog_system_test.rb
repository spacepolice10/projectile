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
    page.current_window.resize_to(1440, 900)
  end

  test "unified dialogs support half_snap, position side/bottom, and --stacking" do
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
    assert_selector "#tabbar_dialog[data-open][data-dialog-position='bottom'][data-dialog-half-snap='true']"
    page.send_keys(:escape)
    assert_no_selector "#tabbar_dialog"

    state = page.evaluate_script(<<~JS)
      (() => {
        const area = document.getElementById("dialog_area")
        const makeContent = (title, lines) => {
          const el = document.createElement("div")
          el.innerHTML = `<h3>${title}</h3>` + Array.from({ length: lines }, (_, i) => `<p>Row ${i + 1}</p>`).join("")
          return el
        }

        const first = window.openDialog(makeContent("Sheet 1", 30), {
          id: "sheet_one",
          label: "Sheet 1",
          position: "bottom",
          half_snap: "true",
          instant: true,
        })
        const second = window.openDialog(makeContent("Sheet 2", 8), {
          id: "sheet_two",
          label: "Sheet 2",
          position: "bottom",
          half_snap: "false",
          stacking: 1.25,
          instant: true,
        })
        const third = window.openDialog(makeContent("Sheet 3", 4), {
          id: "sheet_three",
          label: "Sheet 3",
          position: "side",
          instant: true,
        })
        const fourth = window.openDialog(makeContent("Center sheet", 4), {
          id: "sheet_four",
          label: "Center sheet",
          position: "center",
          instant: true,
        })
        window.__testSheets = [first, second, third, fourth]

        const areaStyle = getComputedStyle(area)
        const firstSection = first.section
        const secondSection = second.section
        const secondRect = secondSection.getBoundingClientRect()
        const thirdRect = third.section.getBoundingClientRect()
        const fourthRect = fourth.section.getBoundingClientRect()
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
          firstSnapCount: first.tracker.querySelectorAll(".dialog-snap").length,
          firstScrollTop: first.scroller.scrollTop,
          firstHeight: firstSection.getBoundingClientRect().height,
          firstScrollPadding: firstSection.dataset.dialogScrollPadding,
          secondStacking: secondSection.style.getPropertyValue("--stacking").trim(),
          secondStackAnimation: secondSection.style.animationName,
          secondSnapCount: second.tracker.querySelectorAll(".dialog-snap").length,
          secondBottomGap: window.innerHeight - secondRect.bottom,
          thirdPosition: third.position,
          thirdRightGap: window.innerWidth - thirdRect.right,
          thirdTopGap: thirdRect.top,
          thirdBottomGap: window.innerHeight - thirdRect.bottom,
          fourthPosition: fourth.position,
          fourthHasHandle: Boolean(fourth.section.querySelector(".dialog-handle")),
          fourthTopGap: fourthRect.top,
          fourthBottomGap: window.innerHeight - fourthRect.bottom,
          fourthLeftGap: fourthRect.left,
          fourthRightGap: window.innerWidth - fourthRect.right,
          viewportWidth: window.innerWidth,
          viewportHeight: window.innerHeight,
          bodyMaskImage: getComputedStyle(firstBody).maskImage,
          bodyScrollable: firstBody.scrollHeight > firstBody.clientHeight,
        }
      })()
    JS

    assert_equal "size", state["containerType"]
    assert_equal 4, state["timelineScope"].split(",").length
    assert_match(/\A--dialog-\d+\z/, state["firstViewTimelineName"])
    assert_equal "block", state["firstViewTimelineAxis"]
    assert_equal "dialog-stack, dialog-stack, dialog-stack", state["firstStackAnimation"]
    assert_equal 3, state["firstStackTimeline"].split(",").length
    assert_equal "accumulate", state["firstStackComposition"]
    assert_equal "true", state["firstHasDescendants"]
    assert_equal "false", state["firstScrollPadding"]
    assert_equal 3, state["firstSnapCount"]
    assert_in_delta state["viewportHeight"] * 0.5, state["firstScrollTop"], 6
    assert_operator state["firstHeight"], :<=, state["viewportHeight"] * 0.9 + 6
    assert_equal "1.25", state["secondStacking"]
    assert_equal "dialog-stack, dialog-stack", state["secondStackAnimation"]
    assert_equal 2, state["secondSnapCount"]
    assert_operator state["secondBottomGap"], :>, 8
    assert_equal "side", state["thirdPosition"]
    assert_operator state["thirdRightGap"], :>, 8
    assert_operator state["thirdTopGap"], :>, 8
    assert_operator state["thirdBottomGap"], :>, 8
    assert_equal "center", state["fourthPosition"]
    assert_not state["fourthHasHandle"]
    assert_in_delta state["fourthTopGap"], state["fourthBottomGap"], 4
    assert_in_delta state["fourthLeftGap"], state["fourthRightGap"], 4
    assert_operator state["fourthTopGap"], :>, 8
    assert_operator state["fourthLeftGap"], :>, 8
    assert_includes state["bodyMaskImage"], "linear-gradient"
    assert state["bodyScrollable"]

    page.execute_script("window.__testSheets[3].tracker.click()")
    assert_no_selector "#sheet_four"
    assert_equal 3, page.evaluate_script("document.getElementById('dialog_area').style.timelineScope.split(',').length")

    page.execute_script(<<~JS)
      const [,, third] = window.__testSheets
      third.scroller.scrollTo({ left: 0, behavior: "smooth" })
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
    assert_equal "none", page.evaluate_script("getComputedStyle(document.getElementById('dialog_area')).display")

    within ".project-sidebar" do
      find("a[aria-label='Incoming']").click
    end
    assert_selector ".dialog-section[data-open][aria-label='Incoming'] #incoming li", count: 1

    within ".dialog-section[data-open][aria-label='Incoming']" do
      click_link "Coordinate launch"
    end
    assert_selector ".dialog-section[data-open][data-dialog-position='side'][aria-label='Discussion'] article.discussion-detail"
    assert_selector ".dialog-section[data-open][aria-label='Incoming'][data-has-descendants='true']"

    page.send_keys(:escape)
    assert_no_selector ".dialog-section[aria-label='Discussion']"
    assert_selector ".dialog-section[data-open][aria-label='Incoming']"

    page.send_keys(:escape)
    assert_no_selector ".dialog-section[aria-label='Incoming']"

    page.current_window.resize_to(390, 844)
    mobile_sheets = page.evaluate_script(<<~JS)
      (() => {
        const half = window.openDialog("<p>Half snap</p>", {
          id: "mobile_half",
          position: "side",
          half_snap: "true",
          instant: true,
        })
        const halfRect = half.section.getBoundingClientRect()
        half.close({ instant: true })

        const padded = window.openDialog("<p>Padded full</p>", {
          id: "mobile_padded",
          position: "bottom",
          half_snap: "false",
          instant: true,
        })
        const paddedRect = padded.section.getBoundingClientRect()
        padded.close({ instant: true })

        const full = window.openDialog("<p>Full screen</p>", {
          id: "mobile_full",
          position: "bottom",
          half_snap: "false",
          scroll_padding: true,
          instant: true,
        })
        const fullRect = full.section.getBoundingClientRect()
        full.close({ instant: true })

        const centered = window.openDialog("<p>Centered</p>", {
          id: "mobile_center",
          position: "side",
          mobilePosition: "center",
          instant: true,
        })
        const centeredRect = centered.section.getBoundingClientRect()
        centered.close({ instant: true })

        return {
          halfPosition: half.position,
          halfTop: halfRect.top,
          halfLeft: halfRect.left,
          halfHeight: halfRect.height,
          paddedTop: paddedRect.top,
          paddedBottomGap: window.innerHeight - paddedRect.bottom,
          paddedLeft: paddedRect.left,
          paddedRightGap: window.innerWidth - paddedRect.right,
          fullTop: fullRect.top,
          fullLeft: fullRect.left,
          fullHeight: fullRect.height,
          centeredPosition: centered.position,
          centeredTopGap: centeredRect.top,
          centeredBottomGap: window.innerHeight - centeredRect.bottom,
          centeredLeft: centeredRect.left,
          centeredRightGap: window.innerWidth - centeredRect.right,
          viewportHeight: window.innerHeight,
        }
      })()
    JS
    assert_equal "bottom", mobile_sheets["halfPosition"]
    assert_in_delta mobile_sheets["viewportHeight"] * 0.5, mobile_sheets["halfTop"], 20
    assert_operator mobile_sheets["halfLeft"], :>, 4
    assert_operator mobile_sheets["paddedTop"], :>, 4
    assert_operator mobile_sheets["paddedBottomGap"], :>, 4
    assert_operator mobile_sheets["paddedLeft"], :>, 4
    assert_operator mobile_sheets["paddedRightGap"], :>, 4
    assert_in_delta 0, mobile_sheets["fullTop"], 4
    assert_in_delta 0, mobile_sheets["fullLeft"], 4
    assert_in_delta mobile_sheets["viewportHeight"], mobile_sheets["fullHeight"], 4
    assert_equal "center", mobile_sheets["centeredPosition"]
    assert_in_delta mobile_sheets["centeredTopGap"], mobile_sheets["centeredBottomGap"], 4
    assert_in_delta mobile_sheets["centeredLeft"], mobile_sheets["centeredRightGap"], 4
    assert_operator mobile_sheets["centeredLeft"], :>, 4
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
