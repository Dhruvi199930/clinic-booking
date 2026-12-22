# The sample clinic behind the "Try the demo" buttons. It's safe to call on
# every demo login: it only creates what's missing and tops the schedule back
# up, so the demo keeps working however visitors change things, without a
# scheduled job (the free server is often asleep).
module Demo
  STAFF_EMAIL = "desk@clinic.test"
  PATIENT_EMAIL = "patient@clinic.test"
  PASSWORD = "password"
  CLINIC_NAME = "Harbourview Physio"
  MIN_UPCOMING = 6

  PRACTITIONERS = [
    { name: "Dr. Ana Reyes", specialty: "Physiotherapy" },
    { name: "Ben Okafor", specialty: "Massage therapy" },
    { name: "Mira Chen", specialty: "Chiropractic", day_starts_at_hour: 7, day_ends_at_hour: 15, works_weekends: true }
  ].freeze

  PATIENTS = [
    [ "Sam Lee", "sam@example.com" ],
    [ "Priya Nair", "priya@example.com" ],
    [ "Tom Becker", "tom@example.com" ],
    [ "Lucia Ortiz", "lucia@example.com" ]
  ].freeze

  # [practitioner, hour, minute, length in minutes], in the practitioner's time zone
  SLOTS = [ [ 0, 9, 0, 30 ], [ 0, 10, 30, 45 ], [ 1, 10, 0, 60 ], [ 1, 14, 0, 30 ], [ 2, 8, 30, 30 ], [ 2, 13, 15, 30 ] ].freeze

  module_function

  def ensure_ready!
    practitioners = PRACTITIONERS.map do |attrs|
      Practitioner.find_or_create_by!(name: attrs[:name]) { |p| p.assign_attributes(attrs.except(:name)) }
    end
    patients = PATIENTS.map { |name, email| Patient.find_or_create_by!(email: email) { |p| p.name = name } }
    demo_patient = Patient.find_or_create_by!(email: PATIENT_EMAIL) { |p| p.name = "Alex Morgan" }

    User.find_or_create_by!(email: STAFF_EMAIL) do |u|
      u.name = "Front Desk"
      u.password = PASSWORD
      u.role = "staff"
    end
    User.find_or_create_by!(email: PATIENT_EMAIL) do |u|
      u.name = "Alex Morgan"
      u.password = PASSWORD
      u.role = "patient"
      u.patient = demo_patient
    end

    top_up(practitioners, patients + [ demo_patient ])
  end

  # Books the next two weekdays when the schedule runs low. Slots that are
  # already taken simply fail validation and are skipped.
  def top_up(practitioners, patients)
    return if Appointment.upcoming.count >= MIN_UPCOMING

    first = Time.zone.today.next_weekday
    [ first, first.next_weekday ].each_with_index do |day, d|
      SLOTS.each_with_index do |(index, hour, min, length), i|
        practitioner = practitioners[index]
        Appointment.new(
          practitioner: practitioner,
          patient: patients[(i + d) % patients.size],
          starts_at: day.in_time_zone(practitioner.time_zone).change(hour: hour, min: min),
          duration_minutes: length
        ).save
      end
    end
  end
end
