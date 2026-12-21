class Task::RepeatRule
  WEEKDAYS = %w[ sun mon tue wed thu fri sat ].freeze
  WEEKDAY_LABELS = %w[ Sun Mon Tue Wed Thu Fri Sat ].freeze
  MONTH_ABBRS = %w[ Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec ].freeze

  attr_reader :frequency, :interval, :weekday, :day, :month

  def self.parse(value)
    raw = value.to_s.strip.downcase
    return nil if raw.empty?

    case raw
    when "daily"
      new(frequency: :daily, interval: 1)
    when "weekdays"
      new(frequency: :weekdays, interval: 1)
    when /\Aevery:(\d+):days\z/
      interval = $1.to_i
      return nil if interval < 1 || interval > 365
      new(frequency: :daily, interval: interval)
    when /\Aweekly(?::([a-z]{3}))?\z/
      weekday = $1 ? WEEKDAYS.index($1) : nil
      return nil if $1 && weekday.nil?
      new(frequency: :weekly, interval: 1, weekday: weekday)
    when /\Aevery:(\d+):weeks(?::([a-z]{3}))?\z/
      interval = $1.to_i
      weekday = $2 ? WEEKDAYS.index($2) : nil
      return nil if interval < 1 || interval > 52 || ($2 && weekday.nil?)
      new(frequency: :weekly, interval: interval, weekday: weekday)
    when /\Amonthly(?::(last|\d{1,2}))?\z/
      day = parse_day($1)
      return nil if $1 && day.nil?
      new(frequency: :monthly, interval: 1, day: day)
    when /\Aevery:(\d+):months(?::(last|\d{1,2}))?\z/
      interval = $1.to_i
      day = parse_day($2)
      return nil if interval < 1 || interval > 24 || ($2 && day.nil?)
      new(frequency: :monthly, interval: interval, day: day)
    when /\Ayearly(?::(\d{2})-(\d{2}))?\z/
      if $1 && $2
        month = $1.to_i
        day = $2.to_i
        return nil unless month.between?(1, 12) && day.between?(1, 31)
        new(frequency: :yearly, interval: 1, month: month, day: day)
      else
        new(frequency: :yearly, interval: 1)
      end
    end
  end

  def self.parse_day(token)
    return nil if token.nil?
    return :last if token == "last"
    value = token.to_i
    value.between?(1, 31) ? value : nil
  end
  private_class_method :parse_day

  def initialize(frequency:, interval: 1, weekday: nil, day: nil, month: nil)
    @frequency = frequency
    @interval = interval
    @weekday = weekday
    @day = day
    @month = month
  end

  def to_s
    case frequency
    when :daily
      interval == 1 ? "daily" : "every:#{interval}:days"
    when :weekdays
      "weekdays"
    when :weekly
      base = interval == 1 ? "weekly" : "every:#{interval}:weeks"
      weekday ? "#{base}:#{WEEKDAYS[weekday]}" : base
    when :monthly
      base = interval == 1 ? "monthly" : "every:#{interval}:months"
      day ? "#{base}:#{day}" : base
    when :yearly
      month && day ? format("yearly:%02d-%02d", month, day) : "yearly"
    end
  end

  def label
    case frequency
    when :daily
      interval == 1 ? "Daily" : "Every #{interval} days"
    when :weekdays
      "Weekdays"
    when :weekly
      base = interval == 1 ? "Weekly" : "Every #{interval} weeks"
      weekday ? "#{base} on #{WEEKDAY_LABELS[weekday]}" : base
    when :monthly
      base = interval == 1 ? "Monthly" : "Every #{interval} months"
      if day == :last
        "#{base} on the last day"
      elsif day
        "#{base} on the #{day.ordinalize}"
      else
        base
      end
    when :yearly
      month && day ? "Yearly on #{MONTH_ABBRS[month - 1]} #{day}" : "Yearly"
    end
  end

  def short_label
    case frequency
    when :daily
      interval == 1 ? "Daily" : "Every #{interval}d"
    when :weekdays
      "Weekdays"
    when :weekly
      base = interval == 1 ? "Weekly" : "Every #{interval}w"
      weekday ? "#{base} · #{WEEKDAY_LABELS[weekday]}" : base
    when :monthly
      base = interval == 1 ? "Monthly" : "Every #{interval}mo"
      if day == :last
        "#{base} · Last"
      elsif day
        "#{base} · #{day.ordinalize}"
      else
        base
      end
    when :yearly
      month && day ? "Yearly · #{MONTH_ABBRS[month - 1]} #{day}" : "Yearly"
    end
  end

  def initial_date(from: Date.current)
    case frequency
    when :weekdays
      from.saturday? ? from + 2 : (from.sunday? ? from + 1 : from)
    when :weekly
      return from unless weekday
      delta = (weekday - from.wday) % 7
      from + delta
    when :monthly
      return from unless day
      candidate = clamp_month_day(from.year, from.month, day)
      candidate >= from ? candidate : next_date(from: from)
    when :yearly
      return from unless month && day
      candidate = clamp_month_day(from.year, month, day)
      candidate >= from ? candidate : clamp_month_day(from.year + 1, month, day)
    else
      from
    end
  end

  def next_date(from:)
    case frequency
    when :daily
      from + interval
    when :weekdays
      candidate = from + 1
      candidate.saturday? ? candidate + 2 : (candidate.sunday? ? candidate + 1 : candidate)
    when :weekly
      if weekday
        delta = (weekday - from.wday) % 7
        delta = 7 if delta.zero?
        from + delta + ((interval - 1) * 7)
      else
        from + (interval * 7)
      end
    when :monthly
      target = from.advance(months: interval)
      day ? clamp_month_day(target.year, target.month, day) : target
    when :yearly
      target = from.advance(years: interval)
      month && day ? clamp_month_day(target.year, month, day) : target
    end
  end

  private
    def clamp_month_day(year, target_month, target_day)
      last_day = Date.civil(year, target_month, -1).day
      resolved_day = target_day == :last ? last_day : [ target_day, last_day ].min
      Date.civil(year, target_month, resolved_day)
    end
end
