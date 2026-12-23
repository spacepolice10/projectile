ReActionView.configure do |config|
  config.intercept_erb = true
  config.debug_mode = ENV["REACTIONVIEW_DEBUG"].present?
end
