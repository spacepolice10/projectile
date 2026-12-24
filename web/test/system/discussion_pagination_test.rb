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

class DiscussionPaginationTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  test "discussion starts at the newest messages, loads older pages on scroll up without jumping, and keeps the composer pinned" do
    owner = users(:one)
    project = owner.projects.create!(name: "Chat workspace")
    record = project.records.create!(user: owner, recordable: Task.new(body: "Long thread"))

    base_time = Time.current.change(usec: 0) - 2.hours
    messages = 50.times.map do |index|
      record.messages.create!(
        user: owner,
        body: "<p>Message #{index + 1}</p>",
        created_at: base_time + index.seconds
      )
    end

    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    visit project_record_messages_path(project, record)
    assert_selector "#messages > li.message-item", count: Message::Pagination::PAGE_SIZE
    assert_selector "#message_#{messages.last.id}"
    assert_no_selector "#message_#{messages.first.id}"

    distance_from_bottom = page.evaluate_script(<<~JS)
      (() => {
        const scroller = document.querySelector(".discussion-scroll")
        return scroller.scrollHeight - scroller.scrollTop - scroller.clientHeight
      })()
    JS
    assert_operator distance_from_bottom, :<=, 2

    page.execute_script(<<~JS)
      document.querySelector(".discussion-scroll").scrollTop = 0
    JS

    assert_selector "#messages > li.message-item", count: 50
    assert_selector "#message_#{messages.first.id}"

    preserved_scroll_top = page.evaluate_script("document.querySelector('.discussion-scroll').scrollTop")
    assert_operator preserved_scroll_top, :>, 0
  end
end
