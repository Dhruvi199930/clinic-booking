class Appointment < ApplicationRecord
  LENGTHS = [ 15, 30, 45, 60 ].freeze
  STATUSES = %w[pending_payment confirmed expired].freeze
  REMINDER_LEAD_TIME = 24.hours

  belongs_to :practitioner
  belongs_to :patient

  before_validation :set_ends_at
  before_validation :release_expired_holds, on: :create

  validates :starts_at, presence: true
  validates :duration_minutes, inclusion: { in: LENGTHS }
  validates :reason, length: { maximum: 1000 }
  validates :status, inclusion: { in: STATUSES }
  validate :starts_in_future, on: :create
  validate :within_working_hours, if: :time_or_practitioner_changed?
  validate :practitioner_is_free

  after_create_commit :schedule_reminder

  scope :active, -> { where.not(status: "expired") }
  scope :upcoming, -> { active.where(starts_at: Time.current..).order(:starts_at) }

  # Unpaid holds past their time stop blocking the slot. Runs before every new
  # booking and every few minutes from a recurring job; the free server sleeps
  # when idle, so the job alone can't be relied on.
  def self.release_expired_holds!
    where(status: "pending_payment", hold_expires_at: ..Time.current)
      .update_all(status: "expired", updated_at: Time.current)
  end

  def pending_payment? = status == "pending_payment"
  def confirmed? = status == "confirmed"

  def hold_for_deposit
    self.status = "pending_payment"
    self.hold_expires_at = DepositPayments::HOLD.from_now
  end

  # Safe to call twice. Returns false if the hold had expired and the slot was
  # taken in the meantime, so the caller can refund.
  def confirm_deposit!(payment_intent_id)
    return true if confirmed?

    update(status: "confirmed", paid_at: Time.current, hold_expires_at: nil,
           stripe_payment_intent_id: payment_intent_id)
  end

  # The exclusion constraint in the database is the real guard against double-booking.
  # If two requests race past the validation, the second insert is rejected
  # there, and this turns that into a normal form error.
  #
  # The savepoint keeps that failure from aborting an outer transaction
  # (Postgres refuses every statement after an error until rollback).
  def save(**options)
    transaction(requires_new: true) { super(**options) }
  rescue ActiveRecord::StatementInvalid => e
    # Rails 8.0 wraps Postgres's exclusion violation in StatementInvalid; the
    # original PG error is the cause. Only our constraint becomes a form error.
    raise unless e.cause.is_a?(PG::ExclusionViolation) && e.message.include?("appointments_no_overlap")

    errors.add(:base, already_booked_message)
    false
  end

  private

  # ends_at is stored so the overlap check is one plain SQL comparison
  # instead of date math that differs between databases.
  def set_ends_at
    return if starts_at.blank? || duration_minutes.blank?

    self.ends_at = starts_at + duration_minutes.minutes
  end

  def starts_in_future
    return if starts_at.blank?

    errors.add(:starts_at, "can't be in the past") if starts_at < Time.current
  end

  def time_or_practitioner_changed?
    will_save_change_to_starts_at? || will_save_change_to_ends_at? || will_save_change_to_practitioner_id?
  end

  def within_working_hours
    return if practitioner.nil? || starts_at.blank? || ends_at.blank?
    return if practitioner.available_between?(starts_at, ends_at)

    errors.add(:starts_at, "is outside #{practitioner.name}'s working hours (#{practitioner.hours_label})")
  end

  def practitioner_is_free
    return if practitioner.nil? || starts_at.blank? || ends_at.blank?

    clash = Appointment
      .where(practitioner_id: practitioner_id)
      .active
      .where.not(id: id)
      .where("starts_at < ? AND ends_at > ?", ends_at, starts_at)
      .exists?

    errors.add(:base, already_booked_message) if clash
  end

  def release_expired_holds
    self.class.release_expired_holds!
  end

  def already_booked_message
    "#{practitioner.name} is already booked at that time"
  end

  def schedule_reminder
    send_at = [ starts_at - REMINDER_LEAD_TIME, Time.current ].max
    AppointmentReminderJob.set(wait_until: send_at).perform_later(id)
  end
end
