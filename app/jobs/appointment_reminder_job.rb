class AppointmentReminderJob < ApplicationJob
  queue_as :default

  # Takes an id instead of the record so a cancelled (deleted) appointment
  # just gets skipped instead of failing to deserialize. Unpaid holds get no
  # reminder; if the deposit is paid later, the check here sees it.
  def perform(appointment_id)
    appointment = Appointment.find_by(id: appointment_id)
    return if appointment.nil? || !appointment.confirmed? || appointment.starts_at.past?

    ReminderMailer.with(appointment: appointment).appointment_reminder.deliver_now
  end
end
