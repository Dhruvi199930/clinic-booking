module My
  # A patient's own bookings. Everything is scoped to the logged-in patient,
  # so another patient's appointment is simply not found.
  class AppointmentsController < ApplicationController
    before_action :require_patient

    def index
      settle_returning_checkout
      Appointment.release_expired_holds!
      @upcoming = appointments.upcoming.includes(:practitioner)
    end

    def new
      @appointment = appointments.new(starts_at: Time.zone.now.tomorrow.change(hour: 10), duration_minutes: 30)
    end

    def create
      @appointment = appointments.new(appointment_params)
      @appointment.hold_for_deposit if DepositPayments.enabled?

      if !@appointment.save
        render :new, status: :unprocessable_entity
      elsif @appointment.pending_payment?
        checkout_url = DepositPayments.start_checkout(@appointment, return_url: my_appointments_url)
        redirect_to checkout_url, allow_other_host: true, status: :see_other
      else
        redirect_to my_appointments_path, notice: "Booked with #{@appointment.practitioner.name}."
      end
    rescue Stripe::StripeError => e
      Rails.logger.error("Stripe checkout failed: #{e.class}: #{e.message}")
      @appointment.destroy
      redirect_to my_appointments_path, alert: "We couldn't open the payment page, so nothing was booked. Please try again."
    end

    def destroy
      appointment = appointments.find(params[:id])
      DepositPayments.cancel_checkout(appointment)
      appointment.destroy
      redirect_to my_appointments_path, notice: "Appointment cancelled."
    end

    private

    def appointments
      current_user.patient.appointments
    end

    def appointment_params
      params.expect(appointment: [ :practitioner_id, :starts_at, :duration_minutes, :reason ])
    end

    # Stripe sends the patient back here after paying. Ask Stripe directly
    # (the URL alone proves nothing) so the booking shows as confirmed right
    # away, even if the webhook hasn't arrived yet. The webhook still covers
    # patients who close the tab instead of coming back.
    def settle_returning_checkout
      session_id = params[:checkout_session_id].to_s
      return if session_id.blank? || !DepositPayments.enabled?
      appointment = appointments.find_by(stripe_checkout_session_id: session_id)
      return if appointment.nil?

      DepositPayments.settle(Stripe::Checkout::Session.retrieve(session_id))
      case appointment.reload.status
      when "confirmed"
        flash.now[:notice] = "Thanks, your deposit is paid and the booking is confirmed."
      when "expired"
        flash.now[:alert] = "Your hold ran out before the payment reached us and the time was taken, so the deposit is being refunded."
      end
    rescue Stripe::StripeError => e
      Rails.logger.warn("Couldn't check checkout on return: #{e.class}")
    end
  end
end
