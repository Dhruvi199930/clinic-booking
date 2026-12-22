module My
  # A patient's own bookings. Everything is scoped to the logged-in patient,
  # so another patient's appointment is simply not found.
  class AppointmentsController < ApplicationController
    before_action :require_patient

    def index
      @upcoming = appointments.upcoming.includes(:practitioner)
    end

    def new
      @appointment = appointments.new(starts_at: Time.zone.now.tomorrow.change(hour: 10), duration_minutes: 30)
    end

    def create
      @appointment = appointments.new(appointment_params)

      if @appointment.save
        redirect_to my_appointments_path, notice: "Booked with #{@appointment.practitioner.name}."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def destroy
      appointments.find(params[:id]).destroy
      redirect_to my_appointments_path, notice: "Appointment cancelled."
    end

    private

    def appointments
      current_user.patient.appointments
    end

    def appointment_params
      params.expect(appointment: [ :practitioner_id, :starts_at, :duration_minutes, :reason ])
    end
  end
end
