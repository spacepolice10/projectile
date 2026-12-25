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

class NotesTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ]

  test "clicking a note opens an editable auto-saving dialog with a separate discussion dialog" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")
    note_record = project.records.create!(user: owner, recordable: Note.new(body: "<p>Sprint notes</p><p>Initial draft</p>"))

    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    page.current_window.resize_to(1440, 900)
    visit project_notes_path(project)
    workspace_grid = page.evaluate_script("getComputedStyle(document.querySelector('.workspace')).gridTemplateColumns.split(' ').length")
    assert_equal 2, workspace_grid

    page.execute_script("window.__notesPageMarker = 'same-document'")
    find("a.note-card", text: "Sprint notes").click

    assert_selector "#workspace_dialog.workspace-dialog.workspace-side-dialog[data-open][data-dialog-position='right']"
    assert_equal "same-document", page.evaluate_script("window.__notesPageMarker")
    desktop_note_rect = page.evaluate_script("document.querySelector('#workspace_dialog').getBoundingClientRect().toJSON()")
    assert_operator desktop_note_rect["right"], :>, page.evaluate_script("window.innerWidth") - 40

    page.execute_script(<<~JS)
      document.addEventListener('auto-save:saved', ({ target }) => target.dataset.saved = 'true')
    JS

    within "#workspace_dialog article.note-detail" do
      assert_no_selector "[data-surface='linen']"
      assert_no_link "Edit note"
      assert_no_selector "a.record-detail-link"
      assert_selector "footer.record-detail-footer"
      assert_selector "form#note-form .lexxy-editor__content", text: "Initial draft"
      find("form#note-form .lexxy-editor__content").send_keys(" updated")
      assert_selector "form#note-form[data-saved='true']", wait: 5
    end
    page.send_keys(:escape)
    assert_no_selector "#workspace_dialog[data-open]"
    assert_no_selector "#workspace_dialog"

    within "#record_#{note_record.id}" do
      find("a.record-discussion[aria-label='Discussion']").click
    end

    within "#workspace_dialog.workspace-side-dialog[data-open] article.discussion-detail" do
      assert_no_selector ".discussion-detail-header a"
      assert_selector "h2.utility-line-clamped", text: "Sprint notes"
      find("form.message-composer .lexxy-editor__content").send_keys("Looks good", :enter)
      assert_selector "#messages .message-body", text: "Looks good"
    end
    page.send_keys(:escape)
    assert_no_selector "#workspace_dialog[data-open]"
    assert_no_selector "#workspace_dialog"
    assert_equal "same-document", page.evaluate_script("window.__notesPageMarker")
    assert_includes note_record.note.reload.body.to_plain_text, "updated"

    visit project_notes_path(project)
    within "#record_#{note_record.id}" do
      assert_selector "a.record-discussion[aria-label='Discussion, 1'] .record-discussion-count", text: "1"
    end

    page.current_window.resize_to(390, 844)
    assert_no_selector "form.note-composer.inline-composer", visible: true
    page.execute_script("window.__mobileNotesMarker = 'same-document'")
    find("a.note-card", text: "Sprint notes").click

    assert_selector "#workspace_dialog.workspace-dialog[data-open][data-dialog-position='bottom'] article.note-detail form#note-form"
    assert_equal "same-document", page.evaluate_script("window.__mobileNotesMarker")
    sleep 0.35
    mobile_metrics = page.evaluate_script(<<~JS)
      (() => {
        const area = document.getElementById("dialog_area")
        const dialog = document.querySelector("#workspace_dialog")
        const body = dialog.querySelector(".dialog-body")
        const rect = dialog.getBoundingClientRect()
        const bodyStyle = getComputedStyle(body)
        return {
          left: rect.left,
          top: rect.top,
          width: rect.width,
          height: rect.height,
          areaWidth: area.clientWidth,
          viewportHeight: area.clientHeight,
          overflowY: bodyStyle.overflowY
        }
      })()
    JS
    assert_in_delta 0, mobile_metrics["left"], 1
    assert_in_delta mobile_metrics["areaWidth"], mobile_metrics["width"], 1
    assert_in_delta mobile_metrics["viewportHeight"] * 0.5, mobile_metrics["top"], 40
    assert_equal "auto", mobile_metrics["overflowY"]
    assert_in_delta mobile_metrics["viewportHeight"] * 0.9, mobile_metrics["height"], 10

    page.send_keys(:escape)
    assert_no_selector "#workspace_dialog[data-open]"
    assert_no_selector "#workspace_dialog"
  ensure
    page.current_window.resize_to(1440, 900)
  end
end
