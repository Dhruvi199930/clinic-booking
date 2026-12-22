require "test_helper"

class PractitionerTest < ActiveSupport::TestCase
  PACIFIC = ActiveSupport::TimeZone["Pacific Time (US & Canada)"]

  def sunday_worker(**attrs)
    Practitioner.new(name: "Sunday Shift", day_starts_at_hour: 9, day_ends_at_hour: 17,
                     works_weekends: true, time_zone: PACIFIC.name, **attrs)
  end

  def at(*args) = PACIFIC.local(*args)

  test "hours follow the wall clock on the day the clocks go forward" do
    # 14 March 2027: Pacific clocks jump from 2am to 3am, so the day is 23 hours long.
    assert_not_equal at(2027, 3, 14).utc_offset, at(2027, 3, 14, 12).utc_offset

    p = sunday_worker
    assert p.available_between?(at(2027, 3, 14, 9), at(2027, 3, 14, 9, 30))
    assert p.available_between?(at(2027, 3, 14, 16, 30), at(2027, 3, 14, 17))
    assert_not p.available_between?(at(2027, 3, 14, 8, 30), at(2027, 3, 14, 9))
    assert_not p.available_between?(at(2027, 3, 14, 17), at(2027, 3, 14, 17, 30))
  end

  test "hours follow the wall clock on the day the clocks go back" do
    # 7 November 2027: 1am to 2am happens twice, so the day is 25 hours long.
    assert_not_equal at(2027, 11, 7).utc_offset, at(2027, 11, 7, 12).utc_offset

    p = sunday_worker
    assert p.available_between?(at(2027, 11, 7, 9), at(2027, 11, 7, 9, 30))
    assert p.available_between?(at(2027, 11, 7, 16, 30), at(2027, 11, 7, 17))
    assert_not p.available_between?(at(2027, 11, 7, 8, 30), at(2027, 11, 7, 9))
  end

  test "a day that ends at midnight allows a booking up to midnight" do
    p = sunday_worker(day_starts_at_hour: 18, day_ends_at_hour: 24)
    assert p.available_between?(at(2027, 6, 6, 23, 30), at(2027, 6, 7, 0))
    assert_not p.available_between?(at(2027, 6, 6, 23, 45), at(2027, 6, 7, 0, 15))
  end

  test "the day has to end after it starts" do
    practitioner = Practitioner.new(name: "Backwards", day_starts_at_hour: 17, day_ends_at_hour: 9)

    assert_not practitioner.valid?
    assert_includes practitioner.errors[:day_ends_at_hour], "must be after the start of the day"
  end

  test "rejects a made-up time zone" do
    practitioner = Practitioner.new(name: "Nowhere", time_zone: "Mars/Olympus")

    assert_not practitioner.valid?
  end

  test "hours label" do
    assert_equal "9am–5pm Mon–Fri, Pacific Time (US & Canada)", practitioners(:ana).hours_label
  end
end
